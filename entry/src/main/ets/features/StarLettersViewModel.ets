import { GameRepository } from '../business/GameRepository';
import { GameplayClue } from '../business/GameplayModels';
import { ReadCancellation } from '../business/ReadCancellation';
import { MailboxArchiveCategory, MailboxArchivePage, MailboxClueDetail, SessionClueEntry, StarLetterEntry }
  from '../business/StarLetters';
import { GameFailure, isPlayerSessionFailure } from '../business/models';

@ObservedV2
export class MailboxCategoryState<T> {
  @Trace entries: T[] = [];
  @Trace ready: boolean = false;
  @Trace loading: boolean = false;
  @Trace loadingMore: boolean = false;
  @Trace reachedEnd: boolean = false;
  @Trace error: string = '';
  @Trace pageError: string = '';
  @Trace nextCursor: string | null = null;
  pending: ReadCancellation | null = null;
  private readonly loadedCursors: Set<string> = new Set<string>();
  private readonly key: (entry: T) => string;

  constructor(key: (entry: T) => string) { this.key = key; }

  suspend(): void {
    this.pending?.cancel();
    this.finish();
  }

  finish(): void {
    this.pending = null;
    this.loading = false;
    this.loadingMore = false;
  }

  clear(): void {
    this.entries = [];
    this.ready = false;
    this.reachedEnd = false;
    this.error = '';
    this.pageError = '';
    this.nextCursor = null;
    this.loadedCursors.clear();
  }

  accept(items: T[], nextCursor: string | null, requested: string | null): void {
    if (requested === null) {
      this.loadedCursors.clear();
      this.entries = items;
    } else {
      if (nextCursor === requested || (nextCursor !== null && this.loadedCursors.has(nextCursor))) {
        throw new GameFailure('CONTRACT_ERROR', '归档分页出现重复，请重新加载。');
      }
      this.loadedCursors.add(requested);
      const existing: Set<string> = new Set<string>(this.entries.map(this.key));
      this.entries = this.entries.concat(items.filter((item: T) => !existing.has(this.key(item))));
    }
    this.nextCursor = nextCursor;
    this.reachedEnd = requested !== null && nextCursor === null;
    this.ready = true;
  }
}

@ObservedV2
export class StarLettersViewModel {
  readonly letters: MailboxCategoryState<StarLetterEntry> =
    new MailboxCategoryState<StarLetterEntry>((entry: StarLetterEntry) => entry.id);
  readonly clues: MailboxCategoryState<SessionClueEntry> =
    new MailboxCategoryState<SessionClueEntry>((entry: SessionClueEntry) => entry.assignmentId);
  @Trace openingClueId: string = '';
  @Trace combinationOpenError: string = '';
  private owner: string = '';
  private combinationOpening: ReadCancellation | null = null;
  private readonly repository: GameRepository;
  private readonly expireSession: (message: string) => void;

  constructor(repository: GameRepository, expireSession: (message: string) => void) {
    this.repository = repository;
    this.expireSession = expireSession;
  }

  bindOwner(owner: string): void {
    if (owner === this.owner) { return; }
    this.owner = owner;
    this.suspend();
    this.letters.clear();
    this.clues.clear();
  }

  suspend(): void {
    this.letters.suspend();
    this.clues.suspend();
    this.cancelOpenCombination();
  }

  canOpen(assignmentId: string, contentId: string): boolean {
    return this.owner.length > 0 && this.letters.entries.some((entry: StarLetterEntry) =>
      entry.assignmentId === assignmentId && entry.contentId === contentId);
  }

  hideEntry(assignmentId: string, contentId: string): void {
    this.letters.entries = this.letters.entries.filter((entry: StarLetterEntry) =>
      entry.assignmentId !== assignmentId || entry.contentId !== contentId);
  }

  cancelOpenCombination(): void {
    this.combinationOpening?.cancel();
    this.combinationOpening = null;
    this.openingClueId = '';
    this.combinationOpenError = '';
  }

  async openCombination(entry: SessionClueEntry): Promise<GameplayClue | null> {
    if (this.clues.loading || this.combinationOpening !== null || this.owner.length === 0 ||
      !this.clues.entries.some((item: SessionClueEntry) => item.id === entry.id)) { return null; }
    const attempt: ReadCancellation = new ReadCancellation();
    this.combinationOpening = attempt;
    this.openingClueId = entry.id;
    this.combinationOpenError = '';
    try {
      const detail: MailboxClueDetail = await this.repository.mailboxClue(entry.assignmentId, attempt);
      if (this.combinationOpening !== attempt) { return null; }
      if (detail.item.id === entry.id && detail.item.assignmentId === entry.assignmentId &&
        detail.item.clueId === entry.clueId && detail.clue.id === entry.clueId) { return detail.clue; }
      this.removeClue(entry);
      this.combinationOpenError = '这条线索已更新，请刷新后查看。';
      return null;
    } catch (error) {
      if (this.combinationOpening !== attempt || this.endExpiredSession(error as Object)) { return null; }
      if (!this.transientReadFailure(error as Object)) { this.removeClue(entry); }
      this.combinationOpenError = this.message(error as Object, '场次线索暂时无法读取，请稍后重试。');
      return null;
    } finally {
      if (this.combinationOpening === attempt) {
        this.combinationOpening = null;
        this.openingClueId = '';
      }
    }
  }

  refresh(category: MailboxArchiveCategory): Promise<void> { return this.readCategory(category, false); }

  loadMore(category: MailboxArchiveCategory): Promise<void> { return this.readCategory(category, true); }

  private readCategory(category: MailboxArchiveCategory, append: boolean): Promise<void> {
    if (category === 'star_letters') {
      return this.readArchive(this.letters, category, append, (page: MailboxArchivePage) => page.letters);
    }
    if (this.combinationOpening !== null) { return Promise.resolve(); }
    this.combinationOpenError = '';
    return this.readArchive(this.clues, category, append, (page: MailboxArchivePage) => page.clues);
  }

  private async readArchive<T>(state: MailboxCategoryState<T>, category: MailboxArchiveCategory, append: boolean,
    items: (page: MailboxArchivePage) => T[]): Promise<void> {
    if (this.owner.length === 0 || state.pending !== null ||
      (append && (state.nextCursor === null || state.error.length > 0))) { return; }
    const attempt: ReadCancellation = new ReadCancellation();
    const cursor: string | null = append ? state.nextCursor : null;
    state.pending = attempt;
    state.loading = true;
    state.loadingMore = append;
    state.error = '';
    state.pageError = '';
    try {
      const page: MailboxArchivePage = await this.repository.mailboxArchive(category, cursor, attempt);
      if (state.pending !== attempt) { return; }
      if (page.category !== category) {
        throw new GameFailure('CONTRACT_ERROR', '服务返回的归档分类不一致。');
      }
      state.accept(items(page), page.nextCursor, cursor);
    } catch (error) {
      if (state.pending !== attempt || this.endExpiredSession(error as Object)) { return; }
      const fallback: string = category === 'star_letters' ? '信笺暂时无法读取，请稍后重试。' :
        '场次线索暂时无法读取，请稍后重试。';
      const message: string = this.message(error as Object, fallback);
      if (this.transientReadFailure(error as Object)) {
        if (append) { state.pageError = message; }
        else { state.error = message; }
      } else {
        state.clear();
        state.error = message;
      }
    } finally {
      if (state.pending === attempt) { state.finish(); }
    }
  }

  private removeClue(entry: SessionClueEntry): void {
    this.clues.entries = this.clues.entries.filter((item: SessionClueEntry) => item.id !== entry.id);
  }

  private endExpiredSession(error: Object): boolean {
    if (!isPlayerSessionFailure(error)) { return false; }
    this.bindOwner('');
    this.expireSession(this.message(error, '请重新登录。'));
    return true;
  }

  private transientReadFailure(error: Object): boolean {
    return error instanceof GameFailure && (error.code === 'NETWORK_ERROR' || error.code === 'TIMEOUT' ||
      error.code === 'TLS_ERROR' || error.status === 408 || error.status === 429 || error.status >= 500);
  }

  private message(error: Object, fallback: string): string {
    return error instanceof Error && error.message.length > 0 ? error.message : fallback;
  }
}
