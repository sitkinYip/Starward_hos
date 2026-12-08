import { GameRepository } from '../../business/GameRepository';
import { GameplayPresentation, GameplaySnapshot } from '../../business/GameplayModels';
import { AssignmentDetail, AssignmentSummary, GameFailure, Player, errorMessage,
  isPlayerSessionFailure } from '../../business/Models';
import { ReadCancellation } from '../../business/ReadCancellation';
import { GameplayViewModel } from '../GameplayViewModel';
import { LobbyUnread } from '../LobbyUnread';
import { SESSION_REQUEST_FAILURE_MESSAGE } from '../session/SessionFailures';
import { widgetResourceUnavailable } from '../WidgetSync';
import { ASSIGNMENT_SYNC_INTERVAL_MS } from './LobbySyncCoordinator';

export interface AssignmentBriefState {
  readonly gate: string;
  readonly player: Player;
  readonly play: GameplayViewModel;
  readonly lobbyUnread: LobbyUnread;
  readonly securityBusy: boolean;
  readonly securityUnconfirmed: boolean;
  items: AssignmentSummary[];
  detail: AssignmentDetail;
  briefingPresentation: GameplayPresentation | null;
  detailBusy: boolean;
  detailError: string;
  now: number;
}

export interface AssignmentBriefActions {
  generation: () => number;
  updatePlayerPolling: () => void;
  interruptPlayerPoll: () => void;
  schedulePlayerPoll: () => void;
  rejectPlayerSession: (error: Object) => void;
  acceptAssignment: (detail: AssignmentDetail, serverOffset: number) => void;
  removeAssignment: (id: string) => void;
}

export class AssignmentBriefCoordinator {
  private readonly repository: GameRepository;
  private readonly state: AssignmentBriefState;
  private readonly actions: AssignmentBriefActions;
  private detailRead: ReadCancellation | null = null;
  private openingId: string = '';
  private briefingAssignmentId: string = '';
  private briefingPollTimer: number = -1;
  private serverOffset: number = 0;

  constructor(repository: GameRepository, state: AssignmentBriefState, actions: AssignmentBriefActions) {
    this.repository = repository;
    this.state = state;
    this.actions = actions;
  }

  timeOffset(): number { return this.serverOffset; }

  reset(): void {
    this.clearDetail();
    this.state.detailError = '';
    this.serverOffset = 0;
    this.state.now = Date.now();
  }

  publishDetail(detail: AssignmentDetail): void {
    if (detail.status !== 'assigned') { this.state.briefingPresentation = null; }
    this.state.detail = detail;
    this.state.items = this.state.items.map((item: AssignmentSummary) => item.id === detail.id ? detail : item);
    const serverTime: number = Date.parse(detail.serverTime);
    if (Number.isFinite(serverTime)) {
      this.serverOffset = serverTime - Date.now();
    }
    this.tick();
    this.actions.acceptAssignment(detail, this.serverOffset);
  }

  clearDetail(): void {
    this.state.briefingPresentation = null;
    this.state.detail = new AssignmentDetail();
  }

  setBriefingPolling(id: string): void {
    if (id === this.briefingAssignmentId) { return; }
    this.briefingAssignmentId = id;
    if (id !== this.openingId) { this.cancelAssignmentRead(); }
    this.scheduleBriefingPoll();
    this.actions.updatePlayerPolling();
  }

  stopBriefingSync(): void {
    this.briefingAssignmentId = '';
    this.cancelAssignmentRead();
    this.actions.updatePlayerPolling();
  }

  canPollBriefing(): boolean {
    return this.state.gate === 'home' && !this.state.securityBusy && !this.state.securityUnconfirmed &&
      this.briefingAssignmentId.length > 0 && this.state.detail.id === this.briefingAssignmentId &&
      this.state.detail.player === this.state.player.id && this.state.detail.status === 'assigned' &&
      !this.state.play.visible && !this.state.play.starting && !this.state.play.retryEntry;
  }

  cancelAssignmentRead(): void {
    clearTimeout(this.briefingPollTimer);
    this.briefingPollTimer = -1;
    const read: ReadCancellation | null = this.detailRead;
    this.detailRead = null;
    this.openingId = '';
    this.state.detailBusy = false;
    read?.cancel();
  }

  scheduleBriefingPoll(): void {
    if (this.briefingPollTimer !== -1 || this.detailRead !== null || !this.canPollBriefing()) { return; }
    this.briefingPollTimer = setTimeout(() => {
      this.briefingPollTimer = -1;
      if (this.canPollBriefing()) { void this.readAssignment(this.briefingAssignmentId, true); }
    }, ASSIGNMENT_SYNC_INTERVAL_MS);
  }

  async enterAssignment(id: string): Promise<void> {
    if (this.state.detail.id !== id || this.state.detail.player !== this.state.player.id || this.state.detail.status !== 'assigned' ||
      this.state.gate !== 'home' || this.state.securityBusy || this.state.securityUnconfirmed || this.state.detailBusy ||
      this.state.play.visible || this.state.play.starting) {
      return;
    }
    this.cancelAssignmentRead();
    this.actions.interruptPlayerPoll();
    await this.state.play.enter(id, this.state.detail.clueIds);
    this.scheduleBriefingPoll();
    this.actions.schedulePlayerPoll();
  }

  async openAssignment(id: string): Promise<void> {
    if (this.state.gate !== 'home' || this.state.securityBusy || this.state.securityUnconfirmed || id.length === 0 ||
      this.state.play.starting || this.state.play.retryEntry || this.state.play.visible || (this.state.detailBusy && id === this.openingId)) {
      return;
    }
    this.cancelAssignmentRead();
    await this.readAssignment(id, false);
  }

  private async readAssignment(id: string, quiet: boolean): Promise<void> {
    const generation: number = this.actions.generation();
    const playerId: string = this.state.player.id;
    const read: ReadCancellation = new ReadCancellation();
    this.detailRead = read;
    this.openingId = id;
    this.state.detailBusy = !quiet;
    this.state.detailError = '';
    if (this.state.detail.id !== id) { this.clearDetail(); }
    try {
      const snapshot: GameplaySnapshot = await this.repository.gameplay(id, read);
      if (!this.isAssignmentReadCurrent(generation, read)) { return; }
      if (snapshot.detail.id !== id || snapshot.detail.player !== playerId) {
        throw new GameFailure('CONTRACT_ERROR', '服务返回的场次身份不一致。');
      }
      if (!quiet && snapshot.detail.status === 'assigned') { this.state.lobbyUnread.acknowledgeAssignments([id]); }
      this.state.play.setAssignmentSyncFailed(false);
      if (!this.state.play.restoreFromBriefing(snapshot)) {
        if (snapshot.detail.status === 'assigned') { this.state.briefingPresentation = snapshot.presentation; }
        this.publishDetail(snapshot.detail);
      }
    } catch (error) {
      if (this.isAssignmentReadCurrent(generation, read)) { this.acceptAssignmentError(id, error as Object); }
    } finally {
      if (this.isAssignmentReadCurrent(generation, read)) {
        this.detailRead = null;
        this.openingId = '';
        this.state.detailBusy = false;
        this.scheduleBriefingPoll();
        this.actions.updatePlayerPolling();
      }
    }
  }

  private isAssignmentReadCurrent(generation: number, read: ReadCancellation): boolean {
    return this.detailRead === read && generation === this.actions.generation() && this.state.gate === 'home';
  }

  private acceptAssignmentError(id: string, error: Object): void {
    if (error instanceof GameFailure && error.code === 'CANCELLED') { return; }
    if (isPlayerSessionFailure(error)) {
      this.actions.rejectPlayerSession(error);
      return;
    }
    if (this.state.detail.id === id && this.briefingAssignmentId === id && this.state.play.transientRefreshFailure(error)) {
      this.state.play.setAssignmentSyncFailed(true);
      return;
    }
    this.state.play.setAssignmentSyncFailed(false);
    if (widgetResourceUnavailable(error) || (error instanceof GameFailure && error.code === 'SESSION_OFFLINE')) {
      this.actions.removeAssignment(id);
    }
    this.clearDetail();
    this.state.detailError = errorMessage(error, SESSION_REQUEST_FAILURE_MESSAGE);
  }

  tick(): void {
    this.state.now = Date.now() + this.serverOffset;
    this.state.play.tick();
  }
}
