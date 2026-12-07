import { GameRepository } from '../business/GameRepository';
import { answerAutomaticClues, completionCombinations, entryAutomaticClues,
  isNarrativeClue } from '../business/GameplayClues';
import { GameplayAnswerResult, GameplayClue, GameplayCompletionTarget, GameplayLevel, GameplayMinigameMode,
  GameplayMinigameSubmitInput,
  GameplaySnapshot } from '../business/GameplayModels';
import { isAllowedMinigameUrl } from '../business/MinigameProtocol';
import { GameFailure, isPlayerSessionFailure, isTransientReadFailure, Player } from '../business/models';
import { ReadCancellation } from '../business/ReadCancellation';
import { createRequestIdentity } from '../platform/RequestIdentity';
import { widgetResourceUnavailable } from './WidgetSync';
import { GameplayMinigameLaunch } from './GameplayMinigameLaunch';
import { MinigameSettlement } from './GameplayMinigameSession';

const GAMEPLAY_POLL_INTERVAL_MS: number = 5000;
const MANUAL_BURST_IDLE_MS: number = 3000;

export type FinaleStage = 'idle' | 'notice' | 'clues' | 'combination' | 'destination';

class EntryIntent {
  readonly assignmentId: string;
  readonly requestId: string;
  readonly previousClueIds: string[];

  constructor(assignmentId: string, requestId: string, previousClueIds: string[]) {
    this.assignmentId = assignmentId;
    this.requestId = requestId;
    this.previousClueIds = previousClueIds.slice();
  }
}

class AnswerIntent {
  assignmentId: string;
  sessionLevelId: string;
  answer: string;
  requestId: string;
  readonly rankOrder: number;
  readonly rankGeneration: number;

  constructor(assignmentId: string, sessionLevelId: string, answer: string, requestId: string, rankOrder: number,
    rankGeneration: number) {
    this.assignmentId = assignmentId;
    this.sessionLevelId = sessionLevelId;
    this.answer = answer;
    this.requestId = requestId;
    this.rankOrder = rankOrder;
    this.rankGeneration = rankGeneration;
  }
}

class AnswerDraft {
  levelId: string;
  answer: string;

  constructor(levelId: string, answer: string) {
    this.levelId = levelId;
    this.answer = answer;
  }
}

export class GameplayRankUp {
  readonly order: number;
  readonly name: string;

  constructor(order: number, name: string) {
    this.order = order;
    this.name = name;
  }
}

export class GameplayAnswerBurst {
  readonly id: number;
  readonly owner: string;
  readonly levelId: string;
  readonly completed: boolean;
  readonly xpDelta: number;
  readonly nextIndex: number;
  readonly autoAdvance: boolean;

  constructor(id: number, owner: string, levelId: string, completed: boolean, xpDelta: number, nextIndex: number,
    autoAdvance: boolean) {
    this.id = id;
    this.owner = owner;
    this.levelId = levelId;
    this.completed = completed;
    this.xpDelta = xpDelta;
    this.nextIndex = nextIndex;
    this.autoAdvance = autoAdvance;
  }
}

export interface GameplayAnswerJudgment {
  readonly levelId: string;
  readonly correct: boolean;
  readonly message: string;
}

export type GameplayMinigameDockAction = 'launch' | 'replay' | 'next' | 'retry' | 'none';

export interface GameplayMinigameDockView {
  action: GameplayMinigameDockAction;
  actionLabel: string;
  launchEnabled: boolean;
  replayInField: boolean;
  nextEnabled: boolean;
}

/** Server-owned gameplay facts; page lifetime and account lifetime are separate. */
@ObservedV2
export class GameplayViewModel {
  @Trace minigame: GameplayMinigameLaunch = new GameplayMinigameLaunch();
  @Trace snapshot: GameplaySnapshot | null = null;
  @Trace visible: boolean = false;
  @Trace loading: boolean = false;
  @Trace refreshing: boolean = false;
  @Trace refreshError: string = '';
  @Trace syncEpisode: number = 0;
  @Trace dismissedSyncEpisode: number = 0;
  @Trace starting: boolean = false;
  @Trace error: string = '';
  @Trace errorCode: string = '';
  @Trace retryEntry: boolean = false;
  @Trace activeIndex: number = 0;
  @Trace draftAnswer: string = '';
  @Trace submitting: boolean = false;
  @Trace retryAnswer: boolean = false;
  @Trace answerError: string = '';
  @Trace feedback: string = '';
  @Trace feedbackDanger: boolean = false;
  @Trace feedbackVersion: number = 0;
  @Trace feedbackTransient: boolean = false;
  @Trace completionRevision: number = 0;
  @Trace finaleStage: FinaleStage = 'idle';
  completionClues: GameplayClue[] = [];
  @Trace automaticClue: GameplayClue | null = null;
  @Trace answerBurst: GameplayAnswerBurst | null = null;
  @Trace answerJudgment: GameplayAnswerJudgment | null = null;
  @Trace rankUp: GameplayRankUp | null = null;
  @Trace advancing: boolean = false;
  @Trace now: number = Date.now();
  private readonly repository: GameRepository;
  private readonly accepted: (snapshot: GameplaySnapshot) => void;
  private readonly authenticationFailed: (message: string) => void;
  private readonly requestIdentity: () => string;
  private readonly playerAccepted: (player: Player, rewardGranted: boolean) => void;
  private readonly assignmentLost: (id: string) => void;
  private readonly currentPlayer: () => Player | null;
  private owner: string = '';
  private epoch: number = 0;
  private revision: number = 0;
  private assignmentId: string = '';
  private contentGeneration: number = 0;
  private intents: EntryIntent[] = [];
  private answers: AnswerIntent[] = [];
  private drafts: AnswerDraft[] = [];
  private readonly clearedAnswerHistory: Map<string, string> = new Map();
  private serverOffset: number = 0;
  private advanceTimer: number = -1;
  private burstDismissTimer: number = -1;
  private automaticClueQueue: GameplayClue[] = [];
  private finaleTarget: GameplayCompletionTarget | null = null;
  private entryClueSequence: boolean = false;
  private pendingCompletionClues: GameplayClue[] | null = null;
  private completionSequence: number = 0;
  private clueAdvanceIndex: number = -1;
  private clueGeneration: number = 0;
  private rankGeneration: number = 0;
  private pendingRankUp: GameplayRankUp | null = null;
  private answerBurstSequence: number = 0;
  private rankCompletionRevision: number = 0;
  private syncEpisodeSequence: number = 0;
  private assignmentSyncFailed: boolean = false;
  private playerSyncFailed: boolean = false;
  private pollingActive: boolean = false;
  private pollTimer: number = -1;
  private pollRead: ReadCancellation | null = null;

  constructor(repository: GameRepository, accepted: (snapshot: GameplaySnapshot) => void = () => {},
    authenticationFailed: (message: string) => void = () => {}, requestIdentity: () => string = createRequestIdentity,
    playerAccepted: (player: Player, rewardGranted: boolean) => void = () => {},
    currentPlayer: () => Player | null = () => null, assignmentLost: (id: string) => void = () => {}) {
    this.repository = repository;
    this.accepted = accepted;
    this.authenticationFailed = authenticationFailed;
    this.requestIdentity = requestIdentity;
    this.playerAccepted = playerAccepted;
    this.currentPlayer = currentPlayer;
    this.assignmentLost = assignmentLost;
  }

  bindOwner(playerId: string): void {
    if (playerId !== this.owner) {
      this.reset();
      this.owner = playerId;
    }
  }

  reset(): void {
    this.epoch++;
    this.owner = '';
    this.intents = [];
    this.answers = [];
    this.clearedAnswerHistory.clear();
    this.leave();
  }

  leave(): void {
    this.minigame.reset();
    this.setPollingActive(false);
    this.cancelAutomaticClues();
    this.cancelAutoAdvance();
    this.contentGeneration++;
    this.revision++;
    this.assignmentId = '';
    this.visible = false;
    this.snapshot = null;
    this.loading = false;
    this.refreshing = false;
    this.refreshError = '';
    this.assignmentSyncFailed = false;
    this.setPlayerSyncFailed(false);
    this.starting = false;
    this.error = '';
    this.errorCode = '';
    this.retryEntry = false;
    this.activeIndex = 0;
    this.draftAnswer = '';
    this.submitting = false;
    this.retryAnswer = false;
    this.answerError = '';
    this.feedback = '';
    this.feedbackDanger = false;
    this.answerJudgment = null;
    this.completionRevision = 0;
    this.completionClues = [];
    this.drafts = [];
    this.serverOffset = 0;
  }

  private current(epoch: number, revision: number, assignmentId: string): boolean {
    return epoch === this.epoch && revision === this.revision && this.owner.length > 0 &&
      assignmentId === this.assignmentId;
  }

  /** A UI resource owner survives GET refresh but cannot survive page or account exit. */
  imageOwnerKey(): string {
    return `${this.epoch}:${this.contentGeneration}:${this.assignmentId}`;
  }

  private retryable(error: Object): boolean {
    return error instanceof GameFailure && (error.code === 'NETWORK_ERROR' || error.code === 'TIMEOUT' ||
      error.code === 'CONTRACT_ERROR' || error.status === 408 || error.status === 429 || error.status >= 500);
  }

  private fail(error: Object): void {
    this.error = error instanceof Error && error.message.length > 0 ? error.message : '请求失败，请稍后重试。';
    this.errorCode = error instanceof GameFailure ? error.code : 'UNKNOWN_ERROR';
    if (error instanceof GameFailure && (error.status === 401 || error.code === 'ACCOUNT_DISABLED' ||
      error.code === 'PASSWORD_CHANGE_REQUIRED')) {
      this.authenticationFailed(this.error);
    } else if (widgetResourceUnavailable(error) || (error instanceof GameFailure && error.code === 'SESSION_OFFLINE')) {
      this.assignmentLost(this.assignmentId);
    }
  }

  transientRefreshFailure(error: Object): boolean {
    return error instanceof GameFailure && !isPlayerSessionFailure(error) && error.code !== 'SESSION_OFFLINE' &&
      error.status !== 403 && error.status !== 404 && error.status !== 410 && isTransientReadFailure(error);
  }

  setPlayerSyncFailed(failed: boolean): void {
    this.playerSyncFailed = failed;
    this.updateSyncEpisode();
  }

  dismissSyncNotice(): void {
    this.dismissedSyncEpisode = this.syncEpisode;
  }

  setAssignmentSyncFailed(failed: boolean): void {
    this.assignmentSyncFailed = failed;
    this.updateSyncEpisode();
  }

  private updateSyncEpisode(): void {
    if (!this.assignmentSyncFailed && !this.playerSyncFailed) {
      this.syncEpisode = 0;
    } else if (this.syncEpisode === 0) {
      this.syncEpisode = ++this.syncEpisodeSequence;
    }
  }

  private clearRefreshFacts(): void {
    this.minigame.reset();
    this.cancelAutomaticClues();
    this.cancelAutoAdvance();
    this.contentGeneration++;
    this.snapshot = null;
    this.activeIndex = 0;
    this.draftAnswer = '';
    this.drafts = [];
    this.answers = this.answers.filter((item: AnswerIntent) => item.assignmentId !== this.assignmentId);
    this.retryAnswer = false;
    this.refreshError = '';
    this.assignmentSyncFailed = false;
    this.setPlayerSyncFailed(false);
    this.answerError = '';
    this.feedback = '';
    this.feedbackDanger = false;
    this.answerJudgment = null;
    this.completionRevision = 0;
    this.completionClues = [];
  }

  private accept(snapshot: GameplaySnapshot): void {
    if (snapshot.detail.id !== this.assignmentId || snapshot.detail.player !== this.owner) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回的场次身份不一致。');
    }
    this.snapshot = snapshot;
    this.visible = snapshot.detail.startedAt.length > 0;
    this.error = '';
    this.errorCode = '';
    this.refreshError = '';
    this.setAssignmentSyncFailed(false);
    this.serverOffset = Date.parse(snapshot.detail.serverTime) - Date.now();
    this.tick();
    this.accepted(snapshot);
  }

  tick(): void {
    this.now = Date.now() + this.serverOffset;
  }

  cancelAutoAdvance(): void {
    if (this.advanceTimer !== -1) {
      clearTimeout(this.advanceTimer);
      this.advanceTimer = -1;
      if (this.answerBurst?.autoAdvance === true) { this.clearAnswerBurst(); }
      this.presentPendingRankUp();
    }
    this.clueAdvanceIndex = -1;
    this.advancing = false;
  }

  cancelAutomaticClues(keepDestination: boolean = false): void {
    const hadBurst: boolean = this.answerBurst !== null;
    this.clearAnswerBurst();
    this.clueGeneration++;
    this.automaticClueQueue = [];
    this.entryClueSequence = false;
    this.pendingCompletionClues = null;
    this.clueAdvanceIndex = -1;
    this.automaticClue = null;
    if (!keepDestination || this.finaleStage !== 'destination') {
      this.clearFinale();
      this.cancelRankUpPresentation();
    }
    if (hadBurst) { this.cancelAutoAdvance(); }
  }

  private clearFinale(): void {
    this.finaleStage = 'idle';
    this.finaleTarget = null;
  }

  cancelRankUpPresentation(): void {
    this.rankGeneration++;
    this.pendingRankUp = null;
    this.rankCompletionRevision = 0;
    this.rankUp = null;
  }

  private presentPendingRankUp(): void {
    if (this.pendingRankUp !== null && this.answerBurst === null) {
      this.rankUp = this.pendingRankUp;
      this.pendingRankUp = null;
    }
  }

  dismissRankUp(rank: GameplayRankUp): void {
    if (this.rankUp === rank) { this.rankUp = null; }
  }

  answerBurstCurrent(burst: GameplayAnswerBurst): boolean {
    const level: GameplayLevel | null = this.currentLevel();
    const detail = this.snapshot?.detail;
    return this.answerBurst === burst && this.visible && this.error.length === 0 &&
      burst.owner === this.imageOwnerKey() && detail !== undefined && detail.player === this.owner &&
      (detail.status === 'active' || detail.status === 'completed') && level !== null &&
      burst.completed === (detail.status === 'completed') &&
      level.id === burst.levelId && level.completedAt.length > 0;
  }

  /** Continue the settled answer presentation. Navigation remains a local, authorized intent. */
  finishAnswerBurst(burst: GameplayAnswerBurst, advance: boolean): void {
    if (!this.answerBurstCurrent(burst) || (advance && burst.autoAdvance)) { return; }
    const nextIndex: number = this.activeIndex + 1;
    if (advance && burst.nextIndex >= 0 && !this.refreshing && this.canMoveTo(nextIndex)) {
      this.moveTo(nextIndex);
      return;
    }
    this.clearAnswerBurst();
    this.cancelAutoAdvance();
    this.presentPendingRankUp();
  }

  discardAnswerBurst(): void {
    if (this.answerBurst === null) { return; }
    this.clearAnswerBurst();
    this.cancelRankUpPresentation();
    this.cancelAutoAdvance();
  }

  private clearAnswerBurst(): void {
    if (this.burstDismissTimer !== -1) {
      clearTimeout(this.burstDismissTimer);
      this.burstDismissTimer = -1;
    }
    this.answerBurst = null;
  }

  /** The page calls this after the completion notice and the last automatic combination disappear. */
  finishCompletionPresentation(revision: number): void {
    if (revision > 0 && revision === this.completionRevision && this.finaleStage === 'combination') {
      if (this.currentFinaleTarget() !== null) {
        this.finaleStage = 'destination';
        return;
      }
      this.clearFinale();
    }
    if (revision <= 0 || revision !== this.rankCompletionRevision) { return; }
    this.rankCompletionRevision = 0;
    this.presentPendingRankUp();
  }

  finishAutomaticClue(clue: GameplayClue, allowAdvance: boolean): void {
    if (this.automaticClue !== clue) { return; }
    if (!allowAdvance) { this.clueAdvanceIndex = -1; }
    this.automaticClue = this.automaticClueQueue.shift() ?? null;
    if (this.automaticClue !== null) { return; }
    if (this.finaleStage === 'clues') {
      this.finaleStage = 'combination';
      return;
    }
    this.entryClueSequence = false;
    const index: number = this.clueAdvanceIndex;
    const completion: GameplayClue[] | null = this.pendingCompletionClues;
    this.clueAdvanceIndex = -1;
    this.pendingCompletionClues = null;
    if (completion !== null && this.snapshot?.detail.status === 'completed') {
      this.presentCompletion(completion);
      return;
    }
    if (this.snapshot?.detail.status === 'active' && index === this.snapshot.detail.currentIndex &&
      index > this.activeIndex && !this.refreshing && this.canMoveTo(index)) {
      this.selectQuestion(index);
    }
    this.presentPendingRankUp();
  }

  isEntryClue(clue: GameplayClue): boolean {
    return this.entryClueSequence && this.automaticClue === clue;
  }

  private presentingEntryClues(): boolean {
    return this.automaticClue !== null && this.entryClueSequence;
  }

  private presentCompletion(clues: GameplayClue[]): void {
    this.completionClues = clues;
    const revision: number = ++this.completionSequence;
    this.rankCompletionRevision = this.pendingRankUp === null ? 0 : revision;
    this.completionRevision = revision;
  }

  private presentFinale(clues: GameplayClue[], combinations: GameplayClue[], target: GameplayCompletionTarget | null): void {
    this.finaleTarget = target;
    this.automaticClueQueue = clues;
    this.finaleStage = 'notice';
    this.presentCompletion(combinations);
  }

  acknowledgeFinale(revision: number): void {
    if (this.finaleStage !== 'notice' || revision !== this.completionRevision ||
      this.snapshot?.detail.status !== 'completed') { return; }
    this.automaticClue = this.automaticClueQueue.shift() ?? null;
    this.finaleStage = this.automaticClue === null ? 'combination' : 'clues';
  }

  currentFinaleTarget(): GameplayCompletionTarget | null {
    const current: GameplayCompletionTarget | null = this.snapshot?.completionTarget ?? null;
    const accepted: GameplayCompletionTarget | null = this.finaleTarget;
    if (this.snapshot?.detail.status !== 'completed' || accepted === null || current?.kind !== accepted.kind) {
      return null;
    }
    if (current.kind === 'narrative' && current.id.length > 0 && current.id === accepted.id) { return current; }
    return current.kind === 'link' && current.url.trim().length > 0 && current.url === accepted.url ? current : null;
  }

  canOpenFinaleNarrative(assignmentId: string, contentId: string): boolean {
    const target: GameplayCompletionTarget | null = this.currentFinaleTarget();
    return this.visible && this.error.length === 0 && this.finaleStage === 'destination' &&
      this.snapshot?.detail.id === assignmentId && target?.kind === 'narrative' && target.id === contentId;
  }

  canOpenNarrativeClue(assignmentId: string, clueId: string, contentId: string): boolean {
    const snapshot: GameplaySnapshot | null = this.snapshot;
    if (!this.visible || this.owner.length === 0 || snapshot === null || this.error.length > 0 ||
      this.loading || this.starting || this.submitting || this.refreshing || this.retryAnswer ||
      this.automaticClue !== null || this.rankUp !== null ||
      snapshot.detail.id !== assignmentId || snapshot.detail.player !== this.owner ||
      (snapshot.detail.status !== 'active' && snapshot.detail.status !== 'completed')) { return false; }
    return snapshot.clues.some((clue: GameplayClue) =>
      isNarrativeClue(clue) && clue.id === clueId && clue.narrative === contentId);
  }

  dismissFinaleDestination(revision: number): void {
    if (revision !== this.completionRevision || this.finaleStage !== 'destination') { return; }
    this.clearFinale();
    this.finishCompletionPresentation(revision);
  }

  currentLevel(): GameplayLevel | null {
    return this.snapshot !== null && this.activeIndex >= 0 && this.activeIndex < this.snapshot.levels.length ?
      this.snapshot.levels[this.activeIndex] : null;
  }

  private restoreForm(index: number): void {
    const snapshot: GameplaySnapshot | null = this.snapshot;
    if (snapshot === null) {
      return;
    }
    this.answers = this.answers.filter((item: AnswerIntent) => item.assignmentId !== this.assignmentId ||
      (snapshot.detail.status !== 'cancelled' && snapshot.levels.some((level: GameplayLevel) =>
        level.id === item.sessionLevelId && level.completedAt.length === 0)));
    const unresolved: AnswerIntent | undefined = this.answers.find((item: AnswerIntent) =>
      item.assignmentId === this.assignmentId);
    const pendingIndex: number = unresolved === undefined ? -1 :
      snapshot.levels.findIndex((level: GameplayLevel) => level.id === unresolved.sessionLevelId);
    this.activeIndex = pendingIndex >= 0 ? pendingIndex : index >= 0 && index < snapshot.levels.length &&
      snapshot.levels[index].question !== null ? index : snapshot.detail.currentIndex;
    this.retryAnswer = unresolved !== undefined;
    const level: GameplayLevel | null = this.currentLevel();
    const draft: AnswerDraft | undefined = this.drafts.find((item: AnswerDraft) => item.levelId === level?.id);
    this.draftAnswer = unresolved !== undefined ? unresolved.answer : level !== null && level.completedAt.length > 0 ?
      level.lastAnswer : draft?.answer ?? this.answerHistorySuggestion(level);
  }

  private answerHistoryKey(levelId: string): string {
    return `${this.assignmentId}:${levelId}`;
  }

  private answerHistorySuggestion(level: GameplayLevel | null): string {
    if (level === null || this.clearedAnswerHistory.get(this.answerHistoryKey(level.id)) === level.lastAnswer) {
      return '';
    }
    return level.lastAnswer;
  }

  blockedReason(): string {
    const level: GameplayLevel | null = this.currentLevel();
    const snapshot: GameplaySnapshot | null = this.snapshot;
    if (snapshot === null || level === null || level.question === null) {
      return '题目尚未解锁。';
    }
    if (snapshot.detail.status === 'cancelled') {
      return '本场冒险已取消。';
    }
    if (level.completedAt.length > 0) {
      return '当前题目已完成。';
    }
    if (snapshot.detail.endsAt.length > 0 && Date.parse(snapshot.detail.endsAt) <= this.now) {
      return '本次冒险已经结束。';
    }
    if (snapshot.detail.startsAt.length > 0 && Date.parse(snapshot.detail.startsAt) > this.now) {
      return '冒险尚未开始，请耐心等待。';
    }
    if (snapshot.detail.status !== 'active') {
      return '当前场次不能提交答案。';
    }
    if (this.activeIndex !== snapshot.detail.currentIndex) {
      return '请先完成前面的题目。';
    }
    if (level.locked) {
      return '此题已永久锁定';
    }
    const remaining: number = Math.ceil((Date.parse(level.cooldownUntil) - this.now) / 1000);
    if (Number.isFinite(remaining) && remaining > 0) {
      const minutes: string = Math.floor(remaining / 60).toString().padStart(2, '0');
      const seconds: string = (remaining % 60).toString().padStart(2, '0');
      return `距离再次尝试还有 ${minutes}:${seconds}`;
    }
    return '';
  }

  answerEditable(): boolean {
    return !this.presentingEntryClues() && this.owner.length > 0 && !this.loading && !this.starting && !this.submitting &&
      !this.advancing && !this.retryAnswer && this.rankUp === null && this.blockedReason().length === 0;
  }

  answerAllowed(): boolean {
    // Empty input remains actionable so validation can explain what is missing.
    return !this.refreshing && this.answerEditable();
  }

  editAnswer(value: string): void {
    const level: GameplayLevel | null = this.currentLevel();
    if (value === this.draftAnswer || level === null || !this.answerEditable()) {
      return;
    }
    this.draftAnswer = value;
    if (value.length === 0 && level.lastAnswer.length > 0) {
      this.clearedAnswerHistory.set(this.answerHistoryKey(level.id), level.lastAnswer);
    }
    const existing: AnswerDraft | undefined = this.drafts.find((item: AnswerDraft) => item.levelId === level.id);
    if (existing !== undefined) {
      existing.answer = value;
    } else {
      this.drafts.push(new AnswerDraft(level.id, value));
    }
    this.answerError = '';
    this.feedback = '';
  }

  private hasReadableQuestion(index: number): boolean {
    return this.snapshot !== null && index >= 0 && index < this.snapshot.levels.length &&
      this.snapshot.levels[index].question !== null;
  }

  canMoveTo(index: number): boolean {
    return !this.minigameLaunching && this.minigame.session === null &&
      !this.presentingEntryClues() && !this.loading && !this.submitting && !this.retryAnswer &&
      (this.finaleStage === 'idle' || this.finaleStage === 'destination') &&
      this.rankUp === null && this.hasReadableQuestion(index);
  }

  moveTo(index: number): void {
    if (this.refreshing || !this.canMoveTo(index)) {
      return;
    }
    if (this.answerBurst !== null && this.answerBurstCurrent(this.answerBurst)) {
      this.clearAnswerBurst();
      this.cancelAutoAdvance();
      this.advanceSettledAnswer(index);
      return;
    }
    this.cancelAutomaticClues(this.finaleStage === 'destination');
    this.cancelAutoAdvance();
    this.selectQuestion(index);
  }

  private selectQuestion(index: number): void {
    this.minigame.reset();
    this.restoreForm(index);
    this.answerError = '';
    this.feedback = '';
    this.answerJudgment = null;
  }

  nextQuestion(): void {
    const level: GameplayLevel | null = this.currentLevel();
    if (level !== null && level.completedAt.length > 0) {
      this.moveTo(this.activeIndex + 1);
    }
  }

  async enter(id: string, previousClueIds: string[] = []): Promise<void> {
    if (this.owner.length === 0 || id.length === 0 || this.starting || this.loading || this.refreshing) {
      return;
    }
    this.minigame.reset();
    this.interruptPolling();
    const epoch: number = this.epoch;
    const revision: number = ++this.revision;
    const clueGeneration: number = this.clueGeneration;
    this.assignmentId = id;
    this.starting = true;
    this.error = '';
    this.errorCode = '';
    this.refreshError = '';
    let intent: EntryIntent | undefined = this.intents.find((item: EntryIntent) => item.assignmentId === id);
    if (intent === undefined) {
      intent = new EntryIntent(id, this.requestIdentity(), previousClueIds);
      this.intents.push(intent);
    }
    this.retryEntry = true;
    try {
      const snapshot: GameplaySnapshot = await this.repository.startAssignment(id, intent.requestId);
      if (epoch !== this.epoch) {
        return;
      }
      if (snapshot.detail.id !== id || snapshot.detail.player !== this.owner ||
        snapshot.detail.startedAt.length === 0 || (snapshot.detail.status !== 'active' &&
        snapshot.detail.status !== 'completed' && snapshot.detail.status !== 'cancelled')) {
        throw new GameFailure('CONTRACT_ERROR', '服务尚未确认入场，请重试原请求。');
      }
      if (this.current(epoch, revision, id)) {
        this.accept(snapshot);
        this.intents = this.intents.filter((item: EntryIntent) => item !== intent);
        this.retryEntry = false;
        this.restoreForm(snapshot.detail.currentIndex);
        if (this.current(epoch, revision, id) && clueGeneration === this.clueGeneration) {
          this.automaticClueQueue = entryAutomaticClues(intent.previousClueIds, snapshot);
          this.entryClueSequence = this.automaticClueQueue.length > 0;
          this.automaticClue = this.automaticClueQueue.shift() ?? null;
        }
      }
    } catch (error) {
      if (this.current(epoch, revision, id)) {
        if (!this.retryable(error as Object)) {
          this.intents = this.intents.filter((item: EntryIntent) => item !== intent);
        }
        this.retryEntry = this.retryable(error as Object);
        this.fail(error as Object);
      }
    } finally {
      if (this.current(epoch, revision, id)) {
        this.starting = false;
        this.schedulePoll();
      }
    }
  }

  /** Restore an already-started scene from an authorized GET. */
  restoreFromBriefing(snapshot: GameplaySnapshot): boolean {
    const detail = snapshot.detail;
    if (this.owner.length === 0 || detail.player !== this.owner || detail.id.length === 0 ||
      this.visible || this.starting || this.retryEntry || detail.startedAt.length === 0 ||
      (detail.status !== 'active' && detail.status !== 'completed')) { return false; }
    this.assignmentId = detail.id;
    this.accept(snapshot);
    this.restoreForm(detail.currentIndex);
    this.intents = this.intents.filter((item: EntryIntent) => item.assignmentId !== detail.id);
    this.schedulePoll();
    return true;
  }

  async open(id: string, keepPosition: boolean = false): Promise<void> {
    if (this.owner.length === 0 || id.length === 0 || this.starting || this.loading || this.submitting || this.refreshing) {
      return;
    }
    this.minigame.reset();
    this.interruptPolling();
    const epoch: number = this.epoch;
    const revision: number = ++this.revision;
    const index: number = keepPosition ? this.activeIndex : -1;
    this.cancelAutomaticClues();
    this.cancelAutoAdvance();
    this.assignmentId = id;
    this.visible = true;
    this.loading = true;
    this.snapshot = null;
    this.error = '';
    this.errorCode = '';
    this.refreshError = '';
    this.setAssignmentSyncFailed(false);
    this.answerError = '';
    this.feedback = '';
    this.answerJudgment = null;
    this.completionRevision = 0;
    this.completionClues = [];
    try {
      const snapshot: GameplaySnapshot = await this.repository.gameplay(id);
      if (this.current(epoch, revision, id)) {
        this.accept(snapshot);
        this.restoreForm(index >= 0 ? index : snapshot.detail.currentIndex);
        if (snapshot.detail.startedAt.length > 0) {
          this.intents = this.intents.filter((item: EntryIntent) => item.assignmentId !== id);
        }
      }
    } catch (error) {
      if (this.current(epoch, revision, id)) {
        this.fail(error as Object);
      }
    } finally {
      if (this.current(epoch, revision, id)) {
        this.loading = false;
        this.schedulePoll();
      }
    }
  }

  async reload(): Promise<void> {
    await this.open(this.assignmentId, true);
  }

  canRefresh(handoffClue?: GameplayClue): boolean {
    return this.owner.length > 0 && this.assignmentId.length > 0 && this.visible && this.snapshot !== null &&
      !this.minigameLaunching && this.minigame.session === null &&
      this.error.length === 0 && this.snapshot.detail.status !== 'cancelled' &&
      !this.loading && !this.starting && !this.submitting && !this.retryEntry && !this.retryAnswer &&
      !this.advancing && !this.refreshing && this.rankUp === null &&
      (this.automaticClue === null || (handoffClue?.kind === 'text' && this.automaticClue === handoffClue));
  }

  /** A user GET refresh keeps the current level mounted and never resolves an unknown write. */
  async refresh(handoffClue?: GameplayClue): Promise<void> {
    if (!this.canRefresh(handoffClue)) {
      return;
    }
    this.interruptPolling();
    const epoch: number = this.epoch;
    const revision: number = ++this.revision;
    const id: string = this.assignmentId;
    this.refreshing = true;
    this.refreshError = '';
    try {
      const snapshot: GameplaySnapshot = await this.repository.gameplay(id);
      if (this.current(epoch, revision, id)) {
        this.applyRefresh(snapshot);
      }
    } catch (error) {
      if (this.current(epoch, revision, id)) {
        this.reportRefreshFailure(error as Object, true);
      }
    } finally {
      if (this.current(epoch, revision, id)) {
        this.refreshing = false;
        this.schedulePoll();
      }
    }
  }

  private applyRefresh(snapshot: GameplaySnapshot): void {
    const levelId: string = this.currentLevel()?.id || '';
    this.accept(snapshot);
    if (snapshot.detail.status === 'cancelled' || snapshot.detail.startedAt.length === 0) {
      this.clearRefreshFacts();
      this.snapshot = snapshot;
      return;
    }
    this.drafts = this.drafts.filter((draft: AnswerDraft) => snapshot.levels.some((level: GameplayLevel) =>
      level.id === draft.levelId && level.question !== null && level.completedAt.length === 0));
    const index: number = snapshot.levels.findIndex((level: GameplayLevel) => level.id === levelId);
    this.restoreForm(index >= 0 ? index : snapshot.detail.currentIndex);
    const game = this.minigame.session;
    const level = this.currentLevel();
    if (game !== null) {
      if (level === null || level.id !== game.levelId || level.question?.minigame?.entryUrl !== game.config.entryUrl ||
        (game.mode === 'play' && (level.completedAt.length > 0 || Date.parse(snapshot.detail.endsAt) <= this.now))) {
        game.close();
      } else {
        game.synchronize(level, snapshot.detail.serverTime);
      }
    }
    if (this.answerBurst !== null && !this.answerBurstCurrent(this.answerBurst)) { this.discardAnswerBurst(); }
  }

  private reportRefreshFailure(error: Object, manual: boolean): void {
    if (this.transientRefreshFailure(error)) {
      this.setAssignmentSyncFailed(true);
      if (manual && error instanceof GameFailure) {
        this.refreshError = error.code === 'TLS_ERROR' ? '安全连接失败，请稍后重试。' :
          error.message || '同步失败，请稍后重试。';
      }
      return;
    }
    this.clearRefreshFacts();
    this.fail(error);
  }

  setPollingActive(active: boolean): void {
    this.pollingActive = active;
    if (active) { this.schedulePoll(); } else { this.interruptPolling(); }
  }

  private canPoll(): boolean {
    return this.pollingActive && this.owner.length > 0 && this.visible && this.error.length === 0 &&
      this.snapshot !== null && (this.snapshot.detail.status === 'active' || this.snapshot.detail.status === 'completed') &&
      !this.loading && !this.starting && !this.minigameLaunching && !this.submitting && !this.retryEntry &&
      !this.retryAnswer && !this.refreshing;
  }

  private interruptPolling(): void {
    if (this.pollTimer !== -1) { clearTimeout(this.pollTimer); this.pollTimer = -1; }
    const read: ReadCancellation | null = this.pollRead;
    this.pollRead = null;
    read?.cancel();
  }

  private schedulePoll(): void {
    if (this.pollTimer !== -1 || this.pollRead !== null || !this.canPoll()) { return; }
    this.pollTimer = setTimeout(() => {
      this.pollTimer = -1;
      this.poll();
    }, GAMEPLAY_POLL_INTERVAL_MS);
  }

  private async poll(): Promise<void> {
    if (!this.canPoll()) { return; }
    const read: ReadCancellation = new ReadCancellation();
    this.pollRead = read;
    const epoch: number = this.epoch;
    const revision: number = this.revision;
    const id: string = this.assignmentId;
    try {
      const snapshot: GameplaySnapshot = await this.repository.gameplay(id, read);
      if (this.pollRead === read && this.current(epoch, revision, id)) { this.applyRefresh(snapshot); }
    } catch (error) {
      if (this.pollRead === read && this.current(epoch, revision, id)) { this.reportRefreshFailure(error as Object, false); }
    } finally {
      if (this.pollRead === read) {
        this.pollRead = null;
        this.schedulePoll();
      }
    }
  }

  async submitAnswer(autoNextDelay: number = 0): Promise<void> {
    const level: GameplayLevel | null = this.currentLevel();
    if (level === null || level.question?.kind === 'minigame' || !this.answerAllowed()) {
      return;
    }
    if (this.draftAnswer.trim().length === 0) {
      this.answerError = '请先输入或选择答案。';
      this.announceFeedback(true);
      return;
    }
    if (this.draftAnswer.trim().length > 4000) {
      this.answerError = '答案不能超过4000字。';
      this.announceFeedback(true);
      return;
    }
    const intent = this.answerIntent(level.id, this.draftAnswer, this.requestIdentity());
    this.answers.push(intent);
    await this.performAnswer(intent, autoNextDelay);
  }

  get minigameLaunching(): boolean { return this.minigame.busy; }

  minigameDock(): GameplayMinigameDockView | null {
    const level = this.currentLevel();
    if (level === null || level.question?.kind !== 'minigame') { return null; }
    const config = level.question.minigame;
    const completed = level.completedAt.length > 0;
    const replay = completed && config?.allowReplay === true;
    const nextIndex = this.activeIndex + 1;
    const showNext = completed && this.hasReadableQuestion(nextIndex);
    let action: GameplayMinigameDockAction = 'none';
    if (this.retryAnswer) { action = 'retry'; }
    else if (!completed) { action = 'launch'; }
    else if (showNext) { action = 'next'; }
    else if (replay) { action = 'replay'; }

    let label = completed ? '再次体验' : config?.actionLabel || '开始挑战';
    const cooldownSeconds = Math.ceil((Date.parse(level.cooldownUntil) - this.now) / 1000);
    if (this.minigameLaunching) { label = '正在启动…'; }
    else if (!completed && cooldownSeconds > 0) { label = `${cooldownSeconds} 秒后可挑战`; }

    return { action: action, actionLabel: label,
      launchEnabled: this.minigameAllowed(completed ? 'replay' : 'play'),
      replayInField: action === 'next' && replay, nextEnabled: showNext && this.canMoveTo(nextIndex) };
  }

  minigameAllowed(mode: GameplayMinigameMode): boolean {
    const level = this.currentLevel();
    const detail = this.snapshot?.detail;
    const config = level?.question?.minigame;
    if (level === null || detail === undefined || !config || !isAllowedMinigameUrl(config.entryUrl) ||
      this.minigameLaunching || this.minigame.session !== null || !this.visible || this.error.length > 0) { return false; }
    if (mode === 'play') { return this.answerAllowed(); }
    return config.allowReplay && level.completedAt.length > 0 && !level.locked && !this.starting && !this.loading &&
      !this.refreshing && !this.submitting && !this.retryAnswer && !this.advancing && this.rankUp === null &&
      (detail.status === 'active' || detail.status === 'completed') &&
      !(Date.parse(detail.startsAt) > this.now) && !(Date.parse(detail.endsAt) <= this.now);
  }

  async startMinigame(mode: GameplayMinigameMode, autoNextDelay: number = 0): Promise<void> {
    this.tick();
    const level = this.currentLevel();
    const config = level?.question?.minigame;
    if (level === null || !config || !this.minigameAllowed(mode)) { return; }
    this.interruptPolling();
    const epoch = this.epoch;
    const revision = this.revision;
    const id = this.assignmentId;
    await this.minigame.open(this.repository, id, level, config, mode, new Date(this.now).toISOString(),
      this.requestIdentity, () => this.current(epoch, revision, id) && this.currentLevel()?.id === level.id,
      (input: GameplayMinigameSubmitInput, requestId: string) =>
        this.submitMinigame(level.id, input, requestId, autoNextDelay),
      (failure: GameFailure) => this.retryable(failure), (failure: GameFailure) =>
        this.handleMinigameFailure(failure, epoch, revision, id));
    if (this.current(epoch, revision, id)) { this.schedulePoll(); }
  }

  async submitMinigame(sessionLevelId: string, input: GameplayMinigameSubmitInput, requestId: string,
    autoNextDelay: number = 0): Promise<MinigameSettlement> {
    const session = this.minigame.session;
    if (session?.mode !== 'play' || session.levelId !== sessionLevelId ||
      this.currentLevel()?.id !== sessionLevelId || this.submitting || this.refreshing) {
      throw new GameFailure('CANCELLED', '本次小游戏会话已结束。');
    }
    const epoch = this.epoch;
    const revision = this.revision;
    const id = this.assignmentId;
    const previous = this.snapshot;
    const submittedIndex = this.activeIndex;
    const clueGeneration = this.clueGeneration;
    const intent = this.answerIntent(sessionLevelId, '', requestId);
    this.interruptPolling();
    this.submitting = true;
    try {
      const result = await this.repository.answerMinigameAssignment(id, sessionLevelId, input, requestId,
        session.cancellation);
      if (!this.current(epoch, revision, id) || this.minigame.session !== session) {
        throw new GameFailure('CANCELLED', '本次小游戏会话已结束。');
      }
      this.requireAnswerOwner(result, id, sessionLevelId);
      return {
        result,
        apply: (stayInGame: boolean) => {
          if (!this.current(epoch, revision, id) || this.currentLevel()?.id !== sessionLevelId) { return; }
          this.acceptAnswerFacts(result);
          if (this.current(epoch, revision, id)) {
            this.restoreSettledForm(intent, submittedIndex);
            if (!stayInGame) {
              this.applySettledAnswer(result, intent, previous, submittedIndex, clueGeneration, autoNextDelay);
            }
          }
        }
      };
    } catch (error) {
      if (error instanceof GameFailure && this.current(epoch, revision, id) && this.minigame.session === session) {
        this.handleMinigameFailure(error, epoch, revision, id);
      }
      throw error instanceof GameFailure ? error : new GameFailure('REQUEST_FAILED', '提交失败，请稍后重试。');
    } finally {
      if (this.current(epoch, revision, id)) {
        this.submitting = false;
        this.schedulePoll();
      }
    }
  }

  private handleMinigameFailure(failure: GameFailure, epoch: number, revision: number, id: string): void {
    if (isPlayerSessionFailure(failure) || widgetResourceUnavailable(failure) || failure.code === 'SESSION_OFFLINE') {
      this.minigame.reset();
      this.clearRefreshFacts();
      this.fail(failure);
    } else if (failure.status === 409) {
      void this.recoverRejection(epoch, revision, id);
    }
  }

  private answerIntent(levelId: string, answer: string, requestId: string): AnswerIntent {
    const player: Player | null = this.currentPlayer();
    const order: number = player !== null && player.id === this.owner && player.level.id.length > 0 ?
      player.level.order : -1;
    return new AnswerIntent(this.assignmentId, levelId, answer, requestId, order, this.rankGeneration);
  }

  private announceFeedback(transient: boolean): void {
    this.feedbackTransient = transient;
    this.feedbackVersion++;
  }

  async retrySubmission(autoNextDelay: number = 0): Promise<void> {
    if (!this.retryAnswer || this.submitting || this.loading || this.refreshing || this.owner.length === 0) {
      return;
    }
    const intent: AnswerIntent | undefined = this.answers.find((item: AnswerIntent) =>
      item.assignmentId === this.assignmentId);
    if (intent !== undefined) {
      await this.performAnswer(intent, autoNextDelay);
    }
  }

  private async recoverRejection(epoch: number, revision: number, id: string): Promise<void> {
    this.loading = true;
    try {
      const snapshot: GameplaySnapshot = await this.repository.gameplay(id);
      if (this.current(epoch, revision, id)) {
        this.accept(snapshot);
        this.restoreForm(this.activeIndex);
      }
    } catch (error) {
      if (this.current(epoch, revision, id)) {
        this.snapshot = null;
        this.fail(error as Object);
      }
    } finally {
      if (this.current(epoch, revision, id)) {
        this.loading = false;
      }
    }
  }

  private presentRegularSuccess(result: GameplayAnswerResult, level: GameplayLevel | undefined,
    submittedIndex: number, autoNextDelay: number): void {
    const snapshot: GameplaySnapshot = result.assignment;
    const completed: boolean = snapshot.detail.status === 'completed';
    if (level === undefined || level.id !== this.currentLevel()?.id || level.completedAt.length === 0 ||
      (!completed && snapshot.detail.status !== 'active')) {
      this.presentPendingRankUp();
      return;
    }
    const autoIndex: number = snapshot.detail.currentIndex;
    const autoAdvance: boolean = level.autoNext && !completed && autoIndex > submittedIndex &&
      !!snapshot.levels[autoIndex]?.question;
    const delay: number = Number.isFinite(autoNextDelay) ? Math.max(0, Math.min(1500, autoNextDelay)) : 0;
    if (autoAdvance && delay === 0) {
      this.advanceSettledAnswer(autoIndex);
      return;
    }
    const nextIndex: number = autoAdvance ? autoIndex :
      !completed && snapshot.levels[submittedIndex + 1]?.question ? submittedIndex + 1 : -1;
    const burst: GameplayAnswerBurst = new GameplayAnswerBurst(++this.answerBurstSequence, this.imageOwnerKey(),
      level.id, completed, result.xpDelta, nextIndex, autoAdvance);
    this.answerBurst = burst;
    if (!autoAdvance) {
      this.scheduleManualBurstDismissal(burst);
      return;
    }
    const epoch: number = this.epoch;
    const revision: number = this.revision;
    const id: string = this.assignmentId;
    this.advancing = true;
    const timer: number = setTimeout(() => {
      if (this.advanceTimer !== timer) { return; }
      this.advanceTimer = -1;
      this.advancing = false;
      if (!this.current(epoch, revision, id) || this.answerBurst !== burst) { return; }
      if (!this.answerBurstCurrent(burst)) {
        this.discardAnswerBurst();
      } else if (this.activeIndex === submittedIndex && this.snapshot?.detail.currentIndex === autoIndex &&
        this.canMoveTo(autoIndex)) {
        this.advanceSettledAnswer(autoIndex);
      } else {
        this.finishAnswerBurst(burst, false);
      }
    }, delay);
    this.advanceTimer = timer;
  }

  private scheduleManualBurstDismissal(burst: GameplayAnswerBurst): void {
    const timer: number = setTimeout(() => {
      if (this.burstDismissTimer !== timer) { return; }
      this.burstDismissTimer = -1;
      if (this.answerBurstCurrent(burst)) { this.finishAnswerBurst(burst, false); }
    }, MANUAL_BURST_IDLE_MS);
    this.burstDismissTimer = timer;
  }

  private advanceSettledAnswer(index: number): void {
    this.clearAnswerBurst();
    this.selectQuestion(index);
    this.presentPendingRankUp();
  }

  private requireAnswerOwner(result: GameplayAnswerResult, id: string, sessionLevelId: string): void {
    if (result.player.id !== this.owner || result.assignment.detail.id !== id ||
      result.assignment.detail.player !== this.owner ||
      !result.assignment.levels.some((level: GameplayLevel) => level.id === sessionLevelId)) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回的答题身份不一致，请确认原请求结果。');
    }
  }

  private acceptAnswerFacts(result: GameplayAnswerResult): void {
    this.accept(result.assignment);
    this.playerAccepted(result.player, result.rewardIds.length > 0);
  }

  private restoreSettledForm(intent: AnswerIntent, submittedIndex: number): void {
    this.answers = this.answers.filter((item: AnswerIntent) => item !== intent);
    this.clearedAnswerHistory.delete(this.answerHistoryKey(intent.sessionLevelId));
    this.restoreForm(submittedIndex);
  }

  private applySettledAnswer(result: GameplayAnswerResult, intent: AnswerIntent, previous: GameplaySnapshot | null,
    submittedIndex: number, clueGeneration: number, autoNextDelay: number): void {
    const settled: GameplayLevel | undefined = result.assignment.levels.find((level: GameplayLevel) =>
      level.id === intent.sessionLevelId);
    this.feedbackDanger = result.result === 'incorrect';
    if (result.assignment.detail.status === 'cancelled') {
      this.feedback = '本场冒险已取消，进度已同步。';
    } else if (result.result === 'incorrect') {
      this.feedback = settled?.locked ? '当前题目已永久锁定。请联系游戏管理员处理。' :
        (settled?.cooldownUntil || '').length > 0 ? '惩罚倒计时结束后可以再次作答。' : '可以继续尝试。';
    } else if (result.result === 'correct') {
      const completed: boolean = result.assignment.detail.status === 'completed';
      const newCompletion: boolean = completed && previous?.detail.status !== 'completed';
      const finale: boolean = newCompletion && result.assignment.presentation.completionStyle === 'finale';
      this.feedback = completed ? '全部题目已经完成。' : '回答正确，当前题目已完成。';
      if (intent.rankGeneration === this.rankGeneration && intent.rankOrder >= 0 &&
        settled !== undefined &&
        settled.completedAt.length > 0 &&
        result.player.level.order > intent.rankOrder && result.player.level.name.trim().length > 0) {
        this.pendingRankUp = new GameplayRankUp(result.player.level.order, result.player.level.name);
      }
      const effects = result.effectsProvided ? result.effects : undefined;
      const automatic: GameplayClue[] = settled === undefined ? [] :
        answerAutomaticClues(previous, result.assignment, settled, effects);
      const completion: GameplayClue[] | null = newCompletion && result.assignment.detail.totalLevels > 1 ?
        completionCombinations(previous, result.assignment, effects) : null;
      if (finale) {
        if (clueGeneration === this.clueGeneration) {
          this.presentFinale(automatic, completion ?? [], result.assignment.completionTarget);
        }
      } else if (automatic.length > 0) {
        if (clueGeneration === this.clueGeneration) {
          this.automaticClueQueue = automatic;
          this.pendingCompletionClues = completion;
          this.clueAdvanceIndex = !completed && settled?.autoNext ? result.assignment.detail.currentIndex : -1;
          this.automaticClue = this.automaticClueQueue.shift() ?? null;
        }
      } else if (clueGeneration === this.clueGeneration) {
        if (completion !== null) {
          this.presentCompletion(completion);
        } else {
          this.presentRegularSuccess(result, settled, submittedIndex, autoNextDelay);
        }
      }
    }
    if (this.feedback.length > 0) {
      if (result.assignment.detail.status !== 'cancelled' &&
        (result.result === 'correct' || result.result === 'incorrect')) {
        this.answerJudgment = {
          levelId: intent.sessionLevelId, correct: result.result === 'correct', message: this.feedback
        };
      }
      this.announceFeedback(false);
    }
  }

  private async performAnswer(intent: AnswerIntent, autoNextDelay: number): Promise<void> {
    this.interruptPolling();
    const epoch: number = this.epoch;
    const revision: number = this.revision;
    const id: string = this.assignmentId;
    const previous: GameplaySnapshot | null = this.snapshot;
    const submittedIndex: number = this.activeIndex;
    const clueGeneration: number = this.clueGeneration;
    this.cancelAutoAdvance();
    this.submitting = true;
    this.retryAnswer = true;
    this.answerError = '';
    this.feedback = '';
    this.answerJudgment = null;
    try {
      const result: GameplayAnswerResult = await this.repository.answerAssignment(id,
        intent.sessionLevelId, intent.answer, intent.requestId);
      if (!this.current(epoch, revision, id)) {
        return;
      }
      this.requireAnswerOwner(result, id, intent.sessionLevelId);
      this.acceptAnswerFacts(result);
      if (!this.current(epoch, revision, id)) { return; }
      this.restoreSettledForm(intent, submittedIndex);
      this.applySettledAnswer(result, intent, previous, submittedIndex, clueGeneration, autoNextDelay);
    } catch (error) {
      if (this.current(epoch, revision, id)) {
        const failure: Object = error as Object;
        const retry: boolean = this.retryable(failure);
        this.retryAnswer = retry;
        this.answerError = error instanceof Error ? error.message : '提交失败，请稍后重试。';
        if (!retry) {
          this.announceFeedback(false);
          this.answers = this.answers.filter((item: AnswerIntent) => item !== intent);
          if (error instanceof GameFailure && (error.status === 401 || error.code === 'ACCOUNT_DISABLED' ||
            error.code === 'PASSWORD_CHANGE_REQUIRED')) {
            this.fail(failure);
          } else if (error instanceof GameFailure && (error.status === 403 || error.status === 404 || error.status === 410)) {
            this.snapshot = null;
            this.fail(failure);
          } else if (error instanceof GameFailure && error.status === 409) {
            await this.recoverRejection(epoch, revision, id);
          }
        }
      }
    } finally {
      if (this.current(epoch, revision, id)) {
        this.submitting = false;
        this.schedulePoll();
      }
    }
  }
}
