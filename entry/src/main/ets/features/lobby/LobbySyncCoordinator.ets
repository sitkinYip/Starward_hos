import { GameRepository } from '../../business/GameRepository';
import { LobbyFeed } from '../../business/LobbyFeed';
import { AssignmentSummary, GameFailure, Player, errorMessage } from '../../business/Models';
import { ReadCancellation } from '../../business/ReadCancellation';
import { GameplayViewModel } from '../GameplayViewModel';
import { HomeLettersViewModel } from '../HomeLettersViewModel';
import { JourneyNotificationsViewModel } from '../JourneyNotificationsViewModel';
import { RewardsViewModel } from '../RewardsViewModel';
import { isFatalPlayerReadFailure, SESSION_REQUEST_FAILURE_MESSAGE } from '../session/SessionFailures';

export const ASSIGNMENT_SYNC_INTERVAL_MS: number = 5000;

class LobbyRead {
  readonly player: ReadCancellation = new ReadCancellation();
  readonly assignments: ReadCancellation = new ReadCancellation();
  readonly generation: number;
  readonly profileRevision: number;

  constructor(generation: number, profileRevision: number) {
    this.generation = generation;
    this.profileRevision = profileRevision;
  }
}

export interface LobbySyncState {
  readonly gate: string;
  readonly player: Player;
  readonly play: GameplayViewModel;
  readonly rewards: RewardsViewModel;
  readonly journey: JourneyNotificationsViewModel;
  readonly homeLetters: HomeLettersViewModel;
  readonly profileBusy: boolean;
  readonly securityBusy: boolean;
  readonly securityUnconfirmed: boolean;
  items: AssignmentSummary[];
  listBusy: boolean;
  listError: string;
  lobbyHasList: boolean;
  showLobbySyncNotice: boolean;
  tick(): void;
}

export interface LobbySyncActions {
  generation: () => number;
  profileRevision: () => number;
  canPollBriefing: () => boolean;
  acceptPlayer: (player: Player) => void;
  rejectPlayerSession: (error: Object) => void;
  publishAssignments: (items: AssignmentSummary[]) => void;
}

export class LobbySyncCoordinator {
  private readonly repository: GameRepository;
  private readonly state: LobbySyncState;
  private readonly actions: LobbySyncActions;
  private readonly lobbySyncIntervalMs: number;
  private gameplayPlayerPolling: boolean = false;
  private playerPollTimer: number = -1;
  private playerPollRead: ReadCancellation | null = null;
  private lobbyPolling: boolean = false;
  private homeFeedActive: boolean = false;
  private homeFeedUnavailable: boolean = false;
  private lobbyPollTimer: number = -1;
  private lobbyRead: LobbyRead | null = null;
  private lobbyPlayerReadFailed: boolean = false;
  private lobbyListReadFailed: boolean = false;

  constructor(repository: GameRepository, state: LobbySyncState, actions: LobbySyncActions, lobbySyncIntervalMs: number) {
    this.repository = repository;
    this.state = state;
    this.actions = actions;
    this.lobbySyncIntervalMs = lobbySyncIntervalMs;
  }

  interruptReads(): void {
    this.interruptPlayerPoll();
    this.interruptLobbyPoll();
  }

  scheduleReads(): void {
    this.schedulePlayerPoll();
    this.scheduleLobbyPoll();
  }

  clearAssignments(): void {
    this.state.lobbyHasList = false;
    this.state.items = [];
    this.state.listError = '';
  }

  async refreshHome(recheckPlayer: boolean, includeAssignments: boolean = true): Promise<void> {
    if (this.state.gate !== 'home' || this.state.listBusy || this.state.profileBusy || this.state.securityBusy || this.state.securityUnconfirmed) {
      return;
    }
    const generation: number = this.actions.generation();
    const profileRevision: number = this.actions.profileRevision();
    this.interruptReads();
    this.state.listBusy = true;
    if (includeAssignments) { this.state.listError = ''; }
    this.state.tick();
    let readingPlayer: boolean = recheckPlayer;
    try {
      if (recheckPlayer) {
        const player: Player = await this.repository.me();
        readingPlayer = false;
        if (generation !== this.actions.generation() || profileRevision !== this.actions.profileRevision()) { return; }
        this.actions.acceptPlayer(player);
        // A stacked page rechecks the account, then resumes its own light reads.
        if (this.state.gate !== 'home' || !includeAssignments) { return; }
        this.setLobbyReadFailed(true, false);
      }
      const items: AssignmentSummary[] = await this.fetchLobbyAssignments(() =>
        generation === this.actions.generation() && this.state.gate === 'home' && profileRevision === this.actions.profileRevision());
      if (generation !== this.actions.generation() || this.state.gate !== 'home' || profileRevision !== this.actions.profileRevision()) {
        return;
      }
      this.publishLobbyAssignments(items);
      this.setLobbyReadFailed(false, false);
    } catch (error) {
      if (generation === this.actions.generation() && profileRevision === this.actions.profileRevision()) {
        if (isFatalPlayerReadFailure(error as Object)) {
          this.actions.rejectPlayerSession(error as Object);
        } else if (!(error instanceof GameFailure && error.code === 'CANCELLED')) {
          if (this.state.lobbyHasList) {
            this.setLobbyReadFailed(readingPlayer, true);
          } else {
            this.state.listError = errorMessage(error as Object, SESSION_REQUEST_FAILURE_MESSAGE);
          }
          if (readingPlayer && (this.state.play.visible || this.actions.canPollBriefing())) { this.state.play.setPlayerSyncFailed(true); }
        }
      }
    } finally {
      if (generation === this.actions.generation()) {
        this.state.listBusy = false;
        this.scheduleReads();
      }
    }
  }

  setLobbyPolling(active: boolean): void {
    this.lobbyPolling = active;
    if (active) {
      this.scheduleLobbyPoll();
    } else {
      this.interruptLobbyPoll();
      this.lobbyPlayerReadFailed = false;
      this.lobbyListReadFailed = false;
      this.dismissLobbySyncNotice();
    }
  }

  setHomeFeedActive(active: boolean): void {
    const enabled: boolean = active && !this.homeFeedUnavailable && this.repository.home !== undefined;
    if (this.homeFeedActive === enabled) { return; }
    this.homeFeedActive = enabled;
    this.state.rewards.setHomeFeedActive(enabled);
    this.state.journey.setHomeFeedActive(enabled);
  }

  usesHomeFeed(): boolean { return this.homeFeedActive; }

  private async fetchLobbyAssignments(current: () => boolean, cancellation?: ReadCancellation): Promise<AssignmentSummary[]> {
    if (this.homeFeedActive && this.repository.home !== undefined) {
      const rewardRevision: number = this.state.rewards.feedRevision();
      const journeyRevision: number = this.state.journey.feedRevision();
      try {
        const feed: LobbyFeed = await this.repository.home(cancellation);
        if (current()) {
          this.state.rewards.acceptHomeEntries(feed.rewards, rewardRevision);
          this.state.journey.acceptHomeEntries(feed.notifications, journeyRevision);
          this.state.homeLetters.acceptHomeEntries(feed.homeLetters);
        }
        return feed.assignments;
      } catch (error) {
        if (!current()) { return []; }
        if (!(error instanceof GameFailure && error.status === 404 && error.code === 'NOT_FOUND')) {
          const failure: Error = error instanceof Error ? error : new Error('暂时无法同步旅途更新。');
          this.state.rewards.acceptHomeFailure(failure, rewardRevision);
          this.state.journey.acceptHomeFailure(failure, journeyRevision);
          throw failure;
        }
        this.homeFeedUnavailable = true;
        this.setHomeFeedActive(false);
        void this.state.journey.refresh();
      }
    }
    return await this.repository.assignments(cancellation);
  }

  dismissLobbySyncNotice(): void {
    this.state.showLobbySyncNotice = false;
  }

  private canPollLobby(): boolean {
    return this.lobbyPolling && this.state.gate === 'home' && this.state.player.id.length > 0 &&
      !this.state.listBusy && !this.state.profileBusy && !this.state.securityBusy && !this.state.securityUnconfirmed;
  }

  private interruptLobbyPoll(): void {
    if (this.lobbyPollTimer !== -1) { clearTimeout(this.lobbyPollTimer); this.lobbyPollTimer = -1; }
    const read: LobbyRead | null = this.lobbyRead;
    this.lobbyRead = null;
    read?.player.cancel();
    read?.assignments.cancel();
  }

  private scheduleLobbyPoll(): void {
    if (this.lobbyPollTimer !== -1 || this.lobbyRead !== null || !this.canPollLobby()) { return; }
    this.lobbyPollTimer = setTimeout(() => {
      this.lobbyPollTimer = -1;
      void this.pollLobby();
    }, this.lobbySyncIntervalMs);
  }

  private async pollLobby(): Promise<void> {
    if (!this.canPollLobby()) { return; }
    const read: LobbyRead = new LobbyRead(this.actions.generation(), this.actions.profileRevision());
    this.lobbyRead = read;
    try {
      await Promise.all([this.pollLobbyPlayer(read), this.pollLobbyAssignments(read)]);
    } finally {
      if (this.lobbyRead === read) {
        this.lobbyRead = null;
        this.scheduleLobbyPoll();
      }
    }
  }

  private currentLobbyRead(read: LobbyRead): boolean {
    return this.lobbyRead === read && read.generation === this.actions.generation() &&
      read.profileRevision === this.actions.profileRevision() && this.canPollLobby();
  }

  private async pollLobbyPlayer(read: LobbyRead): Promise<void> {
    try {
      const player: Player = await this.repository.me(read.player);
      if (!this.currentLobbyRead(read)) { return; }
      this.actions.acceptPlayer(player);
      this.setLobbyReadFailed(true, false);
    } catch (error) {
      this.failLobbyRead(read, true, error as Object);
    }
  }

  private async pollLobbyAssignments(read: LobbyRead): Promise<void> {
    try {
      const items: AssignmentSummary[] = await this.fetchLobbyAssignments(() => this.currentLobbyRead(read),
        read.assignments);
      if (!this.currentLobbyRead(read)) { return; }
      this.publishLobbyAssignments(items);
      this.setLobbyReadFailed(false, false);
    } catch (error) {
      this.failLobbyRead(read, false, error as Object);
    }
  }

  private publishLobbyAssignments(items: AssignmentSummary[]): void {
    this.state.lobbyHasList = true;
    this.state.listError = '';
    if (JSON.stringify(items) !== JSON.stringify(this.state.items)) { this.state.items = items; }
    this.actions.publishAssignments(items);
  }

  private failLobbyRead(read: LobbyRead, player: boolean, error: Object): void {
    if (!this.currentLobbyRead(read) || (error instanceof GameFailure && error.code === 'CANCELLED')) { return; }
    if (isFatalPlayerReadFailure(error)) {
      this.actions.rejectPlayerSession(error);
    } else if (!player && !this.state.lobbyHasList) {
      this.state.listError = errorMessage(error, SESSION_REQUEST_FAILURE_MESSAGE);
    } else {
      this.setLobbyReadFailed(player, true);
    }
  }

  private setLobbyReadFailed(player: boolean, failed: boolean): void {
    const wasFailed: boolean = this.lobbyPlayerReadFailed || this.lobbyListReadFailed;
    if (player) { this.lobbyPlayerReadFailed = failed; } else { this.lobbyListReadFailed = failed; }
    if (!this.lobbyPlayerReadFailed && !this.lobbyListReadFailed) {
      this.dismissLobbySyncNotice();
    } else if (!wasFailed) {
      this.state.showLobbySyncNotice = true;
    }
  }

  setGameplayPlayerPolling(active: boolean): void {
    this.gameplayPlayerPolling = active;
    this.updatePlayerPolling();
  }

  updatePlayerPolling(): void {
    if (this.canPollPlayer()) { this.schedulePlayerPoll(); } else { this.interruptPlayerPoll(); }
  }

  private canPollPlayer(): boolean {
    const gameplay: boolean = this.gameplayPlayerPolling && this.state.play.visible && this.state.play.error.length === 0;
    return (gameplay || this.actions.canPollBriefing()) && this.state.gate === 'home' &&
      !this.state.listBusy && !this.state.profileBusy && !this.state.securityBusy && !this.state.securityUnconfirmed &&
      !this.state.play.refreshing && !this.state.play.loading && !this.state.play.starting;
  }

  interruptPlayerPoll(): void {
    if (this.playerPollTimer !== -1) { clearTimeout(this.playerPollTimer); this.playerPollTimer = -1; }
    const read: ReadCancellation | null = this.playerPollRead;
    this.playerPollRead = null;
    read?.cancel();
  }

  schedulePlayerPoll(): void {
    if (this.playerPollTimer !== -1 || this.playerPollRead !== null || !this.canPollPlayer()) { return; }
    this.playerPollTimer = setTimeout(() => {
      this.playerPollTimer = -1;
      void this.pollPlayer();
    }, ASSIGNMENT_SYNC_INTERVAL_MS);
  }

  private async pollPlayer(): Promise<void> {
    if (!this.canPollPlayer()) { return; }
    const read: ReadCancellation = new ReadCancellation();
    this.playerPollRead = read;
    const generation: number = this.actions.generation();
    const revision: number = this.actions.profileRevision();
    try {
      const player: Player = await this.repository.me(read);
      if (this.playerPollRead === read && generation === this.actions.generation() && revision === this.actions.profileRevision() &&
        this.canPollPlayer()) {
        this.actions.acceptPlayer(player);
      }
    } catch (error) {
      if (this.playerPollRead === read && generation === this.actions.generation() && revision === this.actions.profileRevision() &&
        this.canPollPlayer()) {
        if (isFatalPlayerReadFailure(error as Object)) {
          this.actions.rejectPlayerSession(error as Object);
        } else if (!(error instanceof GameFailure && error.code === 'CANCELLED')) {
          this.state.play.setPlayerSyncFailed(true);
        }
      }
    } finally {
      if (this.playerPollRead === read) {
        this.playerPollRead = null;
        this.schedulePlayerPoll();
      }
    }
  }
}
