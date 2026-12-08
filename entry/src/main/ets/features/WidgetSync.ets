import { GameRepository } from '../business/GameRepository';
import { GameReward } from '../business/GameReward';
import { AssignmentSummary, GameFailure, Player, isPlayerSessionFailure } from '../business/Models';
import { ProgressWatch, ProgressWatchDetail, ProgressWatchList } from '../business/ProgressWatch';
import { ReadCancellation } from '../business/ReadCancellation';
import {
  deriveWidgetCompanion, deriveWidgetJourney, deriveWidgetPassport, eligibleWidgetWatch, validWidgetAvatarData,
  widgetAvatarKey, WidgetCompanion, WidgetSnapshot
} from '../business/WidgetSnapshot';
import { createRequestIdentity } from '../platform/network/RequestIdentity';

export function widgetResourceUnavailable(error: Object): boolean {
  return error instanceof GameFailure && (error.status === 403 || error.status === 404 || error.status === 410);
}

/** Accepts only results that have passed the application's account and request checks. */
export class WidgetSync {
  private player: Player | null = null;
  private accountKey: string = '';
  private assignments: AssignmentSummary[] = [];
  private completeList: boolean = false;
  private collected: number | null = null;
  private pendingRewards: number = 0;
  private unread: number = 0;
  private avatarKey: string = '';
  private avatarData: ArrayBuffer | null = null;
  private serverOffset: number = 0;
  private companion: WidgetCompanion | null = null;
  private watchRevision: number = 0;
  private lastWatchRevision: number = 0;
  private companionRead: ReadCancellation | null = null;
  private rewardRead: ReadCancellation | null = null;
  private expiryTimer: number = -1;
  private scheduled: boolean = false;
  private readonly repository: GameRepository;
  private readonly keyForOwner: (id: string) => string;
  private readonly publish: (snapshot: WidgetSnapshot | null, avatarData?: ArrayBuffer | null) => Promise<void>;
  private readonly rejectSession: (error: Object) => void;
  private readonly avatarVersion: () => string;

  constructor(repository: GameRepository, keyForOwner: (id: string) => string,
    publish: (snapshot: WidgetSnapshot | null, avatarData?: ArrayBuffer | null) => Promise<void>,
    rejectSession: (error: Object) => void, avatarVersion: () => string = createRequestIdentity) {
    this.repository = repository;
    this.keyForOwner = keyForOwner;
    this.publish = publish;
    this.rejectSession = rejectSession;
    this.avatarVersion = avatarVersion;
  }

  acceptPlayer(player: Player, avatarReplaced: boolean = false): void {
    if (player.id.length === 0 || player.mustChangePassword) {
      void this.clear().catch(() => {});
      return;
    }
    if (this.player?.id !== player.id) {
      if (this.player === null) { this.resetInputs(); }
      else { void this.clear().catch(() => {}); }
      this.accountKey = this.keyForOwner(player.id);
    }
    if (this.accountKey.length === 0) {
      void this.clear().catch(() => {});
      return;
    }
    if (avatarReplaced || this.player?.avatar !== player.avatar) {
      this.avatarKey = '';
      this.avatarData = null;
    }
    this.player = player;
    this.schedule();
  }

  acceptAvatar(player: Player, data: ArrayBuffer | null): void {
    if (this.player?.id !== player.id || this.player.avatar !== player.avatar || player.avatar.length === 0) { return; }
    let key: string = '';
    if (data !== null && validWidgetAvatarData(data)) {
      try { key = 'av_' + this.avatarVersion().replace(/-/g, ''); } catch { /* The badge remains available. */ }
    }
    this.avatarKey = widgetAvatarKey(key) ? key : '';
    this.avatarData = this.avatarKey.length > 0 ? data : null;
    this.schedule();
  }

  refreshAssignments(assignments: AssignmentSummary[]): void {
    if (this.player === null) { return; }
    const id: string = this.player.id;
    this.assignments = assignments.filter((item: AssignmentSummary) => item.player === id);
    this.completeList = true;
    this.schedule();
  }

  acceptAssignment(item: AssignmentSummary, serverOffset: number): void {
    if (this.player === null || item.player !== this.player.id) { return; }
    this.serverOffset = serverOffset;
    const index: number = this.assignments.findIndex((existing: AssignmentSummary) => existing.id === item.id);
    if (index < 0) { this.assignments.push(item); }
    else { this.assignments[index] = item; }
    this.schedule();
  }

  removeAssignment(id: string): void {
    this.assignments = this.assignments.filter((item: AssignmentSummary) => item.id !== id);
    this.schedule();
  }

  acceptRewards(rewards: GameReward[] | null): void {
    if (this.player === null) { return; }
    this.rewardRead?.cancel();
    this.rewardRead = null;
    this.collected = rewards?.length ?? null;
    this.pendingRewards = rewards?.filter((reward: GameReward) => reward.status === 'available').length ?? 0;
    this.schedule();
  }

  acceptUnread(unread: number): void {
    if (this.player === null) { return; }
    this.unread = unread;
    this.schedule();
  }

  async refreshRewards(): Promise<void> {
    if (this.player === null || this.rewardRead !== null) { return; }
    const read: ReadCancellation = new ReadCancellation();
    this.rewardRead = read;
    try {
      const rewards: GameReward[] = await this.repository.rewards(read);
      if (this.rewardRead === read) {
        if (rewards.some((reward: GameReward) => reward.player !== this.player?.id)) { this.acceptRewards(null); }
        else { this.acceptRewards(rewards); }
      }
    } catch (error) {
      if (this.rewardRead === read) {
        if (isPlayerSessionFailure(error as Object)) { this.rejectSession(error as Object); }
        else if (widgetResourceUnavailable(error as Object)) { this.acceptRewards(null); }
      }
    } finally {
      if (this.rewardRead === read) { this.rewardRead = null; }
    }
  }

  beginWatchRead(): number { return ++this.watchRevision; }

  observeWatchList(revision: number, list: ProgressWatchList): ProgressWatch | undefined {
    if (!this.acceptWatchRevision(revision)) { return undefined; }
    const now: number = Date.now();
    const current: WidgetCompanion | null = this.companion;
    const retained: ProgressWatch | undefined = list.items.find((watch: ProgressWatch) =>
      watch.id === current?.watchId && eligibleWidgetWatch(watch, now));
    if (current !== null && (retained === undefined || Date.parse(retained.expiresAt) !== current.expiresAt)) {
      this.setCompanion(null);
    }
    return retained ?? list.items.find((watch: ProgressWatch) => eligibleWidgetWatch(watch, now));
  }

  observeWatchDetail(revision: number, detail: ProgressWatchDetail): void {
    if (!this.acceptWatchRevision(revision) || (this.companion !== null &&
      this.companion.watchId !== detail.watch.id)) { return; }
    this.setCompanion(deriveWidgetCompanion(detail, Date.now()));
  }

  observeWatchLoss(revision: number, id: string = ''): void {
    if (this.acceptWatchRevision(revision) && (id.length === 0 || this.companion?.watchId === id)) {
      this.setCompanion(null);
    }
  }

  async refreshCompanion(): Promise<void> {
    if (this.player === null || this.companionRead !== null ||
      this.repository.progressWatches === undefined || this.repository.progressWatch === undefined) { return; }
    const revision: number = this.beginWatchRead();
    const read: ReadCancellation = new ReadCancellation();
    this.companionRead = read;
    let id: string = '';
    try {
      const list: ProgressWatchList = await this.repository.progressWatches(read);
      if (this.companionRead !== read) { return; }
      const target: ProgressWatch | undefined = this.observeWatchList(revision, list);
      if (target === undefined) { return; }
      id = target.id;
      const detail: ProgressWatchDetail = await this.repository.progressWatch(id, read);
      if (this.companionRead === read) { this.observeWatchDetail(revision, detail); }
    } catch (error) {
      if (this.companionRead === read) {
        if (isPlayerSessionFailure(error as Object)) { this.rejectSession(error as Object); }
        else if (widgetResourceUnavailable(error as Object)) { this.observeWatchLoss(revision, id); }
      }
    } finally {
      if (this.companionRead === read) { this.companionRead = null; }
    }
  }

  clear(): Promise<void> {
    this.suspend();
    return this.publish(null);
  }

  suspend(): void {
    this.player = null;
    this.accountKey = '';
    this.resetInputs();
  }

  private resetInputs(): void {
    this.assignments = [];
    this.completeList = false;
    this.collected = null;
    this.pendingRewards = 0;
    this.unread = 0;
    this.avatarKey = '';
    this.avatarData = null;
    this.serverOffset = 0;
    this.companion = null;
    clearTimeout(this.expiryTimer);
    this.lastWatchRevision = this.beginWatchRead();
    this.companionRead?.cancel();
    this.companionRead = null;
    this.rewardRead?.cancel();
    this.rewardRead = null;
  }

  private acceptWatchRevision(revision: number): boolean {
    if (this.player === null || revision < this.lastWatchRevision) { return false; }
    this.lastWatchRevision = revision;
    return true;
  }

  private setCompanion(companion: WidgetCompanion | null): void {
    if (companion === null && this.companion === null) { return; }
    this.companion = companion;
    this.schedule();
    this.scheduleExpiry();
  }

  private scheduleExpiry(): void {
    clearTimeout(this.expiryTimer);
    const now: number = Date.now();
    const expiry: number = this.companion?.expiresAt ?? 0;
    if (expiry > now && Number.isFinite(expiry)) {
      this.expiryTimer = setTimeout(() => {
        if (this.companion !== null && this.companion.expiresAt <= Date.now()) {
          this.observeWatchLoss(this.beginWatchRead(), this.companion.watchId);
        } else {
          this.scheduleExpiry();
        }
      }, Math.min(expiry - now, 2147483647));
    }
  }

  private schedule(): void {
    if (this.scheduled) { return; }
    this.scheduled = true;
    void Promise.resolve().then(() => {
      this.scheduled = false;
      if (this.player === null || this.accountKey.length === 0) { return; }
      const journey = deriveWidgetJourney(this.assignments, this.player.level.order, this.pendingRewards, this.unread,
        Date.now() + this.serverOffset, this.completeList);
      const passport = deriveWidgetPassport(this.player, this.completeList ? this.assignments : null, this.collected,
        this.avatarKey);
      return this.publish(new WidgetSnapshot(this.accountKey, this.repository.mode === 'mock', journey,
        passport, this.companion), this.avatarData);
    }).catch(() => {});
  }
}
