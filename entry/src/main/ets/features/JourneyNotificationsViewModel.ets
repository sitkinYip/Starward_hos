import { GameNotification } from '../business/GameNotification';
import { AccountScoped } from './session/AccountScoped';
import { GameRepository } from '../business/GameRepository';
import { ReadCancellation } from '../business/ReadCancellation';
import { GameFailure, errorMessage, isPlayerSessionFailure, isTransientReadFailure } from '../business/Models';

const POLL_MS: number = 5000;
const READ_BATCH_LIMIT: number = 200;

class RouteArchiveNote {
  readonly assignmentId: string;
  readonly noteId: string;

  constructor(assignmentId: string, noteId: string) {
    this.assignmentId = assignmentId;
    this.noteId = noteId;
  }
}

@ObservedV2
export class JourneyNotificationsViewModel implements AccountScoped {
  @Trace entries: GameNotification[] = [];
  @Trace loading: boolean = false;
  @Trace error: string = '';
  @Trace activeNotificationId: string = '';
  @Trace readingId: string = '';
  @Trace clearingUnread: boolean = false;
  @Trace readErrorId: string = '';
  @Trace readErrorMessage: string = '';
  @Trace gameplayReady: boolean = false;
  @Trace routeArchive: RouteArchiveNote | null = null;
  @Trace newUnreadRevision: number = 0;
  @Trace newUnreadCount: number = 0;
  @Trace unreadClearedRevision: number = 0;
  @Trace automaticDismissedRevision: number = 0;
  @Trace private automaticDismissals: RouteArchiveNote[] = [];
  private owner: string = '';
  private generation: number = 0;
  private pending: ReadCancellation | null = null;
  private timer: number = -1;
  private questDelayTimer: number = -1;
  private questPolling: boolean = false;
  private questPollingPaused: boolean = false;
  private questDelayReady: boolean = false;
  private questReadReady: boolean = false;
  private inboxPolling: boolean = false;
  private homeFeedActive: boolean = false;
  private readRevision: number = 0;
  @Trace private hasBaseline: boolean = false;
  private readonly seenIds: Set<string> = new Set<string>();
  private readonly pendingUnreadIds: Set<string> = new Set<string>();
  private readonly repository: GameRepository;
  private readonly expireSession: (message: string) => void;
  private readonly questDelayMs: number;
  private readonly widgetUnreadChanged: (count: number) => void;

  constructor(repository: GameRepository, expireSession: (message: string) => void, questDelayMs: number = POLL_MS,
    widgetUnreadChanged: (count: number) => void = () => {}) {
    this.repository = repository;
    this.expireSession = expireSession;
    this.questDelayMs = Math.max(0, questDelayMs);
    this.widgetUnreadChanged = widgetUnreadChanged;
  }

  get unreadCount(): number {
    return this.unreadEntries.length;
  }

  get ready(): boolean { return this.hasBaseline; }

  get unreadEntries(): GameNotification[] {
    return this.entries.filter((note: GameNotification) => note.readAt.length === 0);
  }

  get current(): GameNotification | null {
    return this.entries.find((note: GameNotification) => note.id === this.activeNotificationId) ?? null;
  }

  get oldestUnread(): GameNotification | null {
    // The service orders receipts newest-first, including ties.
    for (let index: number = this.entries.length - 1; index >= 0; index--) {
      if (this.entries[index].readAt.length === 0) { return this.entries[index]; }
    }
    return null;
  }

  automaticUnreadOnRoute(assignmentId: string): GameNotification | null {
    if (assignmentId.length === 0) { return null; }
    for (let index: number = this.entries.length - 1; index >= 0; index--) {
      const note: GameNotification = this.entries[index];
      if (note.readAt.length === 0 && !this.automaticDismissals.some((selection: RouteArchiveNote) =>
        selection.assignmentId === assignmentId && selection.noteId === note.id)) { return note; }
    }
    return null;
  }

  bindOwner(owner: string): void {
    if (owner === this.owner) { return; }
    this.owner = owner;
    this.generation++;
    this.questPollingPaused = false;
    this.suspend();
    this.entries = [];
    this.error = '';
    this.readingId = '';
    this.clearingUnread = false;
    this.readErrorId = '';
    this.readErrorMessage = '';
    this.hasBaseline = false;
    this.seenIds.clear();
    this.dismissNewUnread();
    this.newUnreadRevision = 0;
    this.unreadClearedRevision = 0;
  }

  setPolling(active: boolean): void {
    const next: boolean = active && this.owner.length > 0;
    if (next !== this.questPolling) {
      this.questPolling = next;
      this.resetQuestReadiness();
      if (next) {
        this.questDelayTimer = setTimeout(() => {
          this.questDelayTimer = -1;
          if (!this.questPolling) { return; }
          this.questDelayReady = true;
          this.publishQuestReadiness();
        }, this.questDelayMs);
      }
    }
    this.updatePolling();
  }

  private resetQuestReadiness(): void {
    clearTimeout(this.questDelayTimer);
    this.questDelayTimer = -1;
    this.questDelayReady = false;
    this.questReadReady = false;
    this.gameplayReady = false;
  }

  private publishQuestReadiness(): void {
    this.gameplayReady = this.questPolling && this.questDelayReady && this.questReadReady;
  }

  setInboxPolling(active: boolean): void {
    const starting: boolean = active && !this.inboxPolling && this.owner.length > 0;
    this.inboxPolling = active && this.owner.length > 0;
    this.updatePolling();
    if (starting && !this.homeFeedActive) { void this.load(false); }
  }

  setHomeFeedActive(active: boolean): void {
    if (this.homeFeedActive === active) { return; }
    this.homeFeedActive = active;
    this.updatePolling();
  }

  feedRevision(): number { return this.readRevision; }

  acceptHomeEntries(entries: GameNotification[], revision: number): void {
    if (!this.currentHomeFeed(revision)) { return; }
    this.acceptEntries(entries);
    this.error = '';
    if (this.activeNotificationId.length > 0 && this.current === null) { this.close(); }
  }

  acceptHomeFailure(error: Object, revision: number): void {
    if (this.currentHomeFeed(revision) && !this.hasBaseline &&
      !(error instanceof GameFailure && error.code === 'CANCELLED')) {
      this.error = errorMessage(error, '来信暂时无法读取，请重试。');
    }
  }

  private currentHomeFeed(revision: number): boolean {
    return this.homeFeedActive && this.owner.length > 0 && this.pending === null && !this.clearingUnread &&
      this.readingId.length === 0 && revision === this.readRevision;
  }

  dismissNewUnread(): void {
    this.pendingUnreadIds.clear();
    this.newUnreadCount = 0;
  }

  // 图片短暂覆盖不代表已离开场次。打断读取，保留已就绪的浮标和未读基线。
  setQuestPollingPaused(paused: boolean): void {
    if (this.questPollingPaused === paused) { return; }
    this.questPollingPaused = paused;
    this.updatePolling();
  }

  private updatePolling(): void {
    if (((this.questPolling && !this.questPollingPaused) || (this.inboxPolling && !this.homeFeedActive)) &&
      this.owner.length > 0) {
      if (this.timer === -1) {
        this.timer = setInterval(() => { void this.load(false); }, POLL_MS);
      }
    } else if (this.timer !== -1) {
      clearInterval(this.timer);
      this.timer = -1;
      this.cancelRead();
    }
  }

  suspend(): void {
    this.pauseReads();
    this.close();
    this.clearRouteArchive();
    this.clearAutomaticDismissals();
  }

  pauseReads(): void {
    this.inboxPolling = false;
    this.setPolling(false);
    this.cancelRead();
  }

  open(id: string): void {
    if (this.owner.length > 0 && this.entries.some((note: GameNotification) => note.id === id)) {
      this.activeNotificationId = id;
    }
  }

  close(): void {
    this.activeNotificationId = '';
  }

  archivedOnRoute(assignmentId: string): GameNotification | null {
    const selection: RouteArchiveNote | null = this.routeArchive;
    if (selection === null || selection.assignmentId !== assignmentId) { return null; }
    return this.entries.find((note: GameNotification) => note.id === selection.noteId) ?? null;
  }

  openRouteArchive(assignmentId: string, id: string): void {
    if (this.owner.length === 0 || assignmentId.length === 0 ||
      !this.unreadEntries.some((note: GameNotification) => note.id === id)) { return; }
    this.routeArchive = new RouteArchiveNote(assignmentId, id);
  }

  clearRouteArchive(): void {
    this.routeArchive = null;
  }

  leaveRoute(assignmentId: string): void {
    const remaining: RouteArchiveNote[] = this.automaticDismissals.filter((selection: RouteArchiveNote) =>
      selection.assignmentId !== assignmentId);
    if (remaining.length !== this.automaticDismissals.length) {
      this.automaticDismissals = remaining;
      this.automaticDismissedRevision++;
    }
    if (this.routeArchive?.assignmentId === assignmentId) { this.clearRouteArchive(); }
  }

  async closeRouteNote(assignmentId: string, id: string, acknowledge: boolean): Promise<void> {
    const selection: RouteArchiveNote | null = this.routeArchive;
    if (selection === null || selection.assignmentId !== assignmentId || selection.noteId !== id) {
      if (this.automaticUnreadOnRoute(assignmentId)?.id === id) {
        if (acknowledge) { await this.markRead(id); } else { this.deferAutomatic(assignmentId, id); }
      }
      return;
    }
    if (acknowledge && !await this.markRead(id)) { return; }
    if (!acknowledge) { this.deferAutomatic(assignmentId, id); }
    if (this.routeArchive === selection) { this.clearRouteArchive(); }
  }

  private deferAutomatic(assignmentId: string, id: string): void {
    if (this.automaticDismissals.some((selection: RouteArchiveNote) =>
      selection.assignmentId === assignmentId && selection.noteId === id)) { return; }
    this.automaticDismissals = [...this.automaticDismissals, new RouteArchiveNote(assignmentId, id)];
    this.automaticDismissedRevision++;
  }

  private clearAutomaticDismissals(): void {
    if (this.automaticDismissals.length === 0) { return; }
    this.automaticDismissals = [];
    this.automaticDismissedRevision++;
  }

  refresh(): Promise<string> { return this.load(true); }

  async markRead(id: string): Promise<boolean> {
    if (this.clearingUnread) { return false; }
    return await this.markOneRead(id);
  }

  private async markOneRead(id: string): Promise<boolean> {
    if (this.owner.length === 0 || this.readingId.length > 0) { return false; }
    const note: GameNotification | undefined = this.entries.find((item: GameNotification) => item.id === id);
    if (note === undefined) { return false; }
    if (note.readAt.length > 0) { return true; }

    // Supersede a GET started before the receipt write, so it cannot restore an old unread state.
    this.cancelRead();
    this.readRevision++;
    const generation: number = this.generation;
    this.readingId = id;
    this.readErrorId = '';
    this.readErrorMessage = '';
    try {
      const readAt: string = await this.repository.readNotification(id);
      if (generation !== this.generation) { return false; }
      const receipts: Map<string, string> = new Map();
      receipts.set(id, readAt);
      this.applyReadReceipts(receipts);
      return true;
    } catch (error) {
      if (generation === this.generation && !this.endExpiredSession(error as Object)) {
        this.readErrorId = id;
        this.readErrorMessage = errorMessage(error as Object, '已读状态暂时无法保存，请重试。');
      }
      return false;
    } finally {
      if (generation === this.generation) { this.readingId = ''; }
    }
  }

  async markAllRead(): Promise<boolean> {
    if (this.owner.length === 0 || this.clearingUnread || this.readingId.length > 0) { return false; }
    const ids: string[] = this.unreadEntries.map((note: GameNotification) => note.id);
    if (ids.length === 0) { return true; }
    const generation: number = this.generation;
    this.cancelRead();
    this.readRevision++;
    this.clearingUnread = true;
    this.readErrorId = '';
    this.readErrorMessage = '';
    try {
      return await this.writeUnreadSnapshot(ids, generation);
    } finally {
      if (generation === this.generation) { this.clearingUnread = false; }
    }
  }

  private async writeUnreadSnapshot(ids: string[], generation: number): Promise<boolean> {
    let allRead: boolean = true;
    for (let offset: number = 0; offset < ids.length; offset += READ_BATCH_LIMIT) {
      if (generation !== this.generation) { return false; }
      const batch: string[] = ids.slice(offset, offset + READ_BATCH_LIMIT);
      if (this.repository.readNotifications !== undefined) {
        try {
          const receipts: Map<string, string> = await this.repository.readNotifications(batch);
          if (generation !== this.generation) { return false; }
          this.applyReadReceipts(receipts);
          allRead = receipts.size === batch.length && allRead;
          continue;
        } catch (error) {
          if (generation !== this.generation) { return false; }
          if (!(error instanceof GameFailure && error.status === 404 && error.code === 'NOT_FOUND')) {
            this.endExpiredSession(error as Object);
            return false;
          }
        }
      }
      for (const id of batch) {
        if (generation !== this.generation) { return false; }
        if (!await this.markOneRead(id)) { allRead = false; }
      }
    }
    return allRead && generation === this.generation;
  }

  private applyReadReceipts(receipts: Map<string, string>): void {
    if (receipts.size === 0) { return; }
    this.readRevision++;
    this.entries = this.entries.map((note: GameNotification) => {
      const readAt: string | undefined = receipts.get(note.id);
      return readAt === undefined ? note : note.withReadAt(readAt);
    });
    receipts.forEach((_readAt: string, id: string) => this.pendingUnreadIds.delete(id));
    this.newUnreadCount = this.pendingUnreadIds.size;
    this.widgetUnreadChanged(this.unreadCount);
    if (this.unreadCount === 0) { this.unreadClearedRevision++; }
  }

  private async load(manual: boolean): Promise<string> {
    if (this.owner.length === 0 || this.pending !== null || this.readingId.length > 0 || this.clearingUnread) { return ''; }
    const attempt: ReadCancellation = new ReadCancellation();
    this.pending = attempt;
    this.readRevision++;
    if (manual || (!this.hasBaseline && this.error.length === 0)) { this.loading = true; }
    if (manual) { this.error = ''; }
    try {
      const entries: GameNotification[] = await this.repository.notifications(attempt);
      if (this.pending !== attempt) { return ''; }
      this.acceptEntries(entries);
      this.error = '';
      if (!manual && this.questPolling && this.timer !== -1) {
        this.questReadReady = true;
        this.publishQuestReadiness();
      }
      if (this.activeNotificationId.length > 0 &&
        !entries.some((note: GameNotification) => note.id === this.activeNotificationId)) { this.close(); }
    } catch (error) {
      if (this.pending !== attempt || this.endExpiredSession(error as Object) ||
        (error instanceof GameFailure && error.code === 'CANCELLED')) { return ''; }
      const message: string = errorMessage(error as Object, '来信暂时无法读取，请重试。');
      if (isTransientReadFailure(error as Object)) {
        if (this.hasBaseline) { return manual ? message : ''; }
      } else {
        this.entries = [];
        this.hasBaseline = false;
        this.seenIds.clear();
        this.readErrorId = '';
        this.readErrorMessage = '';
        this.dismissNewUnread();
        this.close();
        this.clearRouteArchive();
        this.questReadReady = false;
        this.publishQuestReadiness();
        this.widgetUnreadChanged(0);
      }
      this.error = message;
    } finally {
      if (this.pending === attempt) {
        this.pending = null;
        this.loading = false;
      }
    }
    return '';
  }

  private acceptEntries(entries: GameNotification[]): void {
    let newUnread: boolean = false;
    if (this.hasBaseline) {
      for (const note of entries) {
        if (note.readAt.length === 0 && !this.seenIds.has(note.id)) {
          this.pendingUnreadIds.add(note.id);
          newUnread = true;
        }
      }
    }
    for (const note of entries) { this.seenIds.add(note.id); }
    for (const id of this.pendingUnreadIds) {
      if (!entries.some((note: GameNotification) => note.id === id && note.readAt.length === 0)) {
        this.pendingUnreadIds.delete(id);
      }
    }
    this.hasBaseline = true;
    this.entries = entries;
    this.newUnreadCount = this.pendingUnreadIds.size;
    this.widgetUnreadChanged(this.unreadCount);
    if (newUnread) { this.newUnreadRevision++; }
  }

  private cancelRead(): void {
    const pending: ReadCancellation | null = this.pending;
    this.pending = null;
    pending?.cancel();
    this.loading = false;
  }

  private endExpiredSession(error: Object): boolean {
    if (!isPlayerSessionFailure(error)) { return false; }
    this.bindOwner('');
    this.expireSession(errorMessage(error, '请重新登录。'));
    return true;
  }
}
