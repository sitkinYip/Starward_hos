import { GameRepository } from '../business/GameRepository';
import { isNarrativeClue } from '../business/GameplayClues';
import { GameplayClue, GameplayCompletionTarget, GameplayLevel, GameplayMinigameMode, GameplayMinigameSubmitInput,
  GameplaySnapshot } from '../business/GameplayModels';
import { GameplayAnswerBlock, gameplayAnswerBlock, isGameplayMinigameAllowed, isRetryableGameplayError,
  isTransientGameplayRefreshFailure, projectGameplayMinigameDock } from '../business/GameplayRules';
import { GameFailure, isPlayerSessionFailure, Player } from '../business/Models';
import { ReadCancellation } from '../business/ReadCancellation';
import { createRequestIdentity } from '../platform/network/RequestIdentity';
import { AccountScoped } from './session/AccountScoped';
import { widgetResourceUnavailable } from './WidgetSync';
import { GameplayMinigameLaunch } from './GameplayMinigameLaunch';
import { MinigameSettlement } from './GameplayMinigameSession';
import { GameplayAnswerToastState } from './gameplay/GameplayAnswerToastState';
import { GameplaySubmissionCoordinator, GameplaySubmissionScope, GameplaySubmissionState } from './gameplay/GameplaySubmissionCoordinator';
import { GameplayDraftStore, GameplayRestoredForm } from './gameplay/GameplayDraftStore';
import { GameplayPoller } from './gameplay/GameplayPoller';
import { GameplayPresentationCoordinator, GameplayPresentationState } from './gameplay/GameplayPresentationCoordinator';
import { FinaleStage, GameplayAnswerBurst, GameplayAnswerJudgment, GameplayMinigameDockView,
  GameplayRankUp } from './gameplay/GameplayTypes';

export { EntryIntent, AnswerIntent, AnswerDraft, FinaleStage, GameplayRankUp, GameplayAnswerBurst, GameplayAnswerJudgment,
  GameplayMinigameDockAction, GameplayMinigameDockView } from './gameplay/GameplayTypes';

/** 保留页面观察和账号校验，协调器同步更新门面的响应式字段。 */
@ObservedV2
export class GameplayViewModel implements AccountScoped, GameplayPresentationState, GameplaySubmissionState {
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
  readonly answerToast: GameplayAnswerToastState = new GameplayAnswerToastState();
  @Trace feedback: string = '';
  @Trace feedbackDanger: boolean = false;
  @Trace feedbackVersion: number = 0;
  @Trace completionRevision: number = 0;
  @Trace finaleStage: FinaleStage = 'idle';
  @Trace completionClues: GameplayClue[] = [];
  @Trace automaticClue: GameplayClue | null = null;
  @Trace answerBurst: GameplayAnswerBurst | null = null;
  @Trace answerJudgment: GameplayAnswerJudgment | null = null;
  @Trace rankUp: GameplayRankUp | null = null;
  @Trace advancing: boolean = false;
  @Trace now: number = Date.now();
  private readonly repository: GameRepository;
  private readonly accepted: (snapshot: GameplaySnapshot) => void;
  private readonly authenticationFailed: (message: string) => void;
  private readonly assignmentLost: (id: string) => void;
  private owner: string = '';
  private epoch: number = 0;
  private revision: number = 0;
  private assignmentId: string = '';
  private contentGeneration: number = 0;
  private serverOffset: number = 0;
  private readonly drafts: GameplayDraftStore = new GameplayDraftStore();
  private readonly poller: GameplayPoller;
  private readonly presentation: GameplayPresentationCoordinator;
  private readonly submission: GameplaySubmissionCoordinator;
  private syncEpisodeSequence: number = 0;
  private assignmentSyncFailed: boolean = false;
  private playerSyncFailed: boolean = false;

  constructor(repository: GameRepository, accepted: (snapshot: GameplaySnapshot) => void = () => {},
    authenticationFailed: (message: string) => void = () => {}, requestIdentity: () => string = createRequestIdentity,
    playerAccepted: (player: Player, rewardGranted: boolean, earnedXp: number) => void = () => {},
    currentPlayer: () => Player | null = () => null, assignmentLost: (id: string) => void = () => {}) {
    this.repository = repository;
    this.accepted = accepted;
    this.authenticationFailed = authenticationFailed;
    this.assignmentLost = assignmentLost;
    this.poller = new GameplayPoller(() => this.canPoll(),
      (read: ReadCancellation, currentRead: () => boolean) => this.poll(read, currentRead));
    this.presentation = new GameplayPresentationCoordinator(this, (index: number) => this.selectQuestion(index));
    this.submission = new GameplaySubmissionCoordinator(repository, this, {
      scope: () => this.submissionScope(),
      beginEntry: (id: string) => this.beginEntry(id),
      accept: (snapshot: GameplaySnapshot) => this.accept(snapshot),
      restoreForm: (index: number) => this.restoreForm(index),
      clearRefreshFacts: () => this.clearRefreshFacts(),
      fail: (failure: Object) => this.fail(failure),
      requestIdentity, currentPlayer, playerAccepted
    }, this.drafts, this.poller, this.presentation);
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
    this.submission.reset();
    this.drafts.reset();
    this.leave();
  }

  leave(): void {
    this.minigame.reset();
    this.poller.reset();
    this.clearQuestionFacts();
    this.revision++;
    this.assignmentId = '';
    this.visible = false;
    this.loading = false;
    this.refreshing = false;
    this.starting = false;
    this.error = '';
    this.errorCode = '';
    this.retryEntry = false;
    this.submitting = false;
    this.serverOffset = 0;
  }

  private current(epoch: number, revision: number, assignmentId: string): boolean {
    return epoch === this.epoch && revision === this.revision && this.owner.length > 0 &&
      assignmentId === this.assignmentId;
  }

  private submissionScope(): GameplaySubmissionScope {
    const epoch: number = this.epoch;
    const revision: number = this.revision;
    const assignmentId: string = this.assignmentId;
    return { assignmentId, owner: this.owner, current: () => this.current(epoch, revision, assignmentId) };
  }

  /** 刷新沿用题图所属代次，离场时使旧资源失效。 */
  imageOwnerKey(): string {
    return `${this.epoch}:${this.contentGeneration}:${this.assignmentId}`;
  }

  private fail(error: Object): void {
    this.error = error instanceof Error && error.message.length > 0 ? error.message : '请求失败，请稍后重试。';
    this.errorCode = error instanceof GameFailure ? error.code : 'UNKNOWN_ERROR';
    if (isPlayerSessionFailure(error)) {
      this.authenticationFailed(this.error);
    } else if (widgetResourceUnavailable(error) || (error instanceof GameFailure && error.code === 'SESSION_OFFLINE')) {
      this.assignmentLost(this.assignmentId);
    }
  }

  transientRefreshFailure(error: Object): boolean { return isTransientGameplayRefreshFailure(error); }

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
    this.clearQuestionFacts();
  }

  private clearQuestionFacts(): void {
    this.cancelAutomaticClues();
    this.contentGeneration++;
    this.snapshot = null;
    this.activeIndex = 0;
    this.draftAnswer = '';
    this.drafts.clearDrafts();
    this.retryAnswer = false;
    this.refreshError = '';
    this.assignmentSyncFailed = false;
    this.setPlayerSyncFailed(false);
    this.answerToast.clear();
    this.feedback = '';
    this.feedbackDanger = false;
    this.answerJudgment = null;
    this.presentation.clearCompletion();
  }

  private accept(snapshot: GameplaySnapshot): void {
    if (snapshot.detail.id !== this.assignmentId || snapshot.detail.player !== this.owner) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回的场次身份不一致。');
    }
    if (this.currentLevel()?.id !== snapshot.levels[this.activeIndex]?.id) { this.answerToast.clear(); }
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

  cancelAutoAdvance(): void { this.presentation.cancelAutoAdvance(); }

  cancelAutomaticClues(keepDestination: boolean = false): void {
    this.presentation.cancelAutomaticClues(keepDestination);
  }

  suspendClueReading(): void { this.presentation.suspendClueReading(); }

  cancelRankUpPresentation(): void { this.presentation.cancelRankUpPresentation(); }

  dismissRankUp(rank: GameplayRankUp): void { this.presentation.dismissRankUp(rank); }

  answerBurstCurrent(burst: GameplayAnswerBurst): boolean {
    const level: GameplayLevel | null = this.currentLevel();
    const detail = this.snapshot?.detail;
    return this.answerBurst === burst && this.visible && this.error.length === 0 &&
      burst.owner === this.imageOwnerKey() && detail !== undefined && detail.player === this.owner &&
      (detail.status === 'active' || detail.status === 'completed') && level !== null &&
      burst.completed === (detail.status === 'completed') &&
      level.id === burst.levelId && level.completedAt.length > 0;
  }

  finishAnswerBurst(burst: GameplayAnswerBurst, advance: boolean): void {
    this.presentation.finishAnswerBurst(burst, advance);
  }

  discardAnswerBurst(): void { this.presentation.discardAnswerBurst(); }

  finishCompletionPresentation(revision: number): void { this.presentation.finishCompletionPresentation(revision); }

  finishAutomaticClue(clue: GameplayClue, allowAdvance: boolean): void {
    this.presentation.finishAutomaticClue(clue, allowAdvance);
  }

  isEntryClue(clue: GameplayClue): boolean { return this.presentation.isEntryClue(clue); }

  acknowledgeFinale(revision: number): void { this.presentation.acknowledgeFinale(revision); }

  currentFinaleTarget(): GameplayCompletionTarget | null { return this.presentation.currentFinaleTarget(); }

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

  dismissFinaleDestination(revision: number): void { this.presentation.dismissFinaleDestination(revision); }

  currentLevel(): GameplayLevel | null {
    return this.snapshot !== null && this.activeIndex >= 0 && this.activeIndex < this.snapshot.levels.length ?
      this.snapshot.levels[this.activeIndex] : null;
  }

  private restoreForm(index: number): void {
    if (this.snapshot === null) { return; }
    const form: GameplayRestoredForm = this.drafts.restoreForm(this.snapshot, index);
    if (this.activeIndex !== form.activeIndex) { this.answerToast.clear(); }
    this.activeIndex = form.activeIndex;
    this.retryAnswer = form.retryAnswer;
    this.draftAnswer = form.answer;
  }

  get answerBlock(): GameplayAnswerBlock | null {
    return gameplayAnswerBlock(this.snapshot, this.currentLevel(), this.activeIndex, this.now);
  }

  blockedReason(): string { return this.answerBlock?.message ?? ''; }

  answerEditable(): boolean {
    return !this.presentation.presentingEntryClues() && this.owner.length > 0 && !this.loading && !this.starting && !this.submitting &&
      !this.advancing && !this.retryAnswer && this.rankUp === null && this.blockedReason().length === 0;
  }

  answerAllowed(): boolean {
    // 空白输入仍可提交校验，以便提示填写答案。
    return !this.refreshing && this.answerEditable();
  }

  editAnswer(value: string): void {
    const level: GameplayLevel | null = this.currentLevel();
    if (value === this.draftAnswer || level === null || !this.answerEditable()) {
      return;
    }
    this.draftAnswer = value;
    this.drafts.edit(this.assignmentId, level, value);
    this.feedback = '';
  }

  private hasReadableQuestion(index: number): boolean {
    return this.snapshot !== null && index >= 0 && index < this.snapshot.levels.length &&
      this.snapshot.levels[index].question !== null;
  }

  canMoveTo(index: number): boolean {
    return !this.minigameLaunching && this.minigame.session === null &&
      !this.presentation.presentingEntryClues() && !this.loading && !this.submitting && !this.retryAnswer &&
      (this.finaleStage === 'idle' || this.finaleStage === 'destination') &&
      this.rankUp === null && this.hasReadableQuestion(index);
  }

  moveTo(index: number): void {
    if (!this.refreshing && this.canMoveTo(index)) { this.presentation.moveToQuestion(index); }
  }

  private selectQuestion(index: number): void {
    this.minigame.reset();
    this.restoreForm(index);
    this.answerToast.clear();
    this.feedback = '';
    this.answerJudgment = null;
  }

  nextQuestion(): void {
    const level: GameplayLevel | null = this.currentLevel();
    if (level !== null && level.completedAt.length > 0) {
      this.moveTo(this.activeIndex + 1);
    }
  }

  enter(id: string, previousClueIds: string[] = []): Promise<void> {
    return this.submission.enter(id, previousClueIds);
  }

  private beginEntry(id: string): GameplaySubmissionScope {
    this.answerToast.clear();
    this.revision++;
    this.assignmentId = id;
    return this.submissionScope();
  }

  /** 通过已授权的读取恢复已入场场次。 */
  restoreFromBriefing(snapshot: GameplaySnapshot): boolean {
    const detail = snapshot.detail;
    if (this.owner.length === 0 || detail.player !== this.owner || detail.id.length === 0 ||
      this.visible || this.starting || this.retryEntry || detail.startedAt.length === 0 ||
      (detail.status !== 'active' && detail.status !== 'completed')) { return false; }
    this.assignmentId = detail.id;
    this.accept(snapshot);
    this.restoreForm(detail.currentIndex);
    this.submission.confirmEntry(detail.id);
    this.poller.schedule();
    return true;
  }

  async open(id: string, keepPosition: boolean = false): Promise<void> {
    if (this.owner.length === 0 || id.length === 0 || this.starting || this.loading || this.submitting || this.refreshing) {
      return;
    }
    this.minigame.reset();
    this.poller.interrupt();
    const epoch: number = this.epoch;
    const revision: number = ++this.revision;
    const index: number = keepPosition ? this.activeIndex : -1;
    this.cancelAutomaticClues();
    this.assignmentId = id;
    this.visible = true;
    this.loading = true;
    this.snapshot = null;
    this.error = '';
    this.errorCode = '';
    this.refreshError = '';
    this.setAssignmentSyncFailed(false);
    this.answerToast.clear();
    this.feedback = '';
    this.answerJudgment = null;
    this.presentation.clearCompletion();
    try {
      const snapshot: GameplaySnapshot = await this.repository.gameplay(id);
      if (this.current(epoch, revision, id)) {
        this.accept(snapshot);
        this.restoreForm(index >= 0 ? index : snapshot.detail.currentIndex);
        if (snapshot.detail.startedAt.length > 0) {
          this.submission.confirmEntry(id);
        }
      }
    } catch (error) {
      if (this.current(epoch, revision, id)) {
        this.fail(error as Object);
      }
    } finally {
      if (this.current(epoch, revision, id)) {
        this.loading = false;
        this.poller.schedule();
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
      this.answerBurst?.continuation !== 'clues' &&
      (this.automaticClue === null || (handoffClue?.kind === 'text' && this.automaticClue === handoffClue));
  }

  /** 手动刷新保留当前题面，未决提交继续走原请求恢复流程。 */
  async refresh(handoffClue?: GameplayClue): Promise<void> {
    if (!this.canRefresh(handoffClue)) {
      return;
    }
    this.poller.interrupt();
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
        this.poller.schedule();
      }
    }
  }

  private applyRefresh(snapshot: GameplaySnapshot): void {
    const levelId: string = this.currentLevel()?.id || '';
    this.accept(snapshot);
    if (snapshot.detail.status === 'cancelled' || snapshot.detail.startedAt.length === 0) {
      this.drafts.confirmAnswers(snapshot);
      this.clearRefreshFacts();
      this.snapshot = snapshot;
      return;
    }
    this.drafts.pruneDrafts(snapshot);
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

  setPollingActive(active: boolean): void { this.poller.setActive(active); }

  private canPoll(): boolean {
    return this.owner.length > 0 && this.visible && this.error.length === 0 &&
      this.snapshot !== null && (this.snapshot.detail.status === 'active' || this.snapshot.detail.status === 'completed') &&
      !this.loading && !this.starting && !this.minigameLaunching && !this.submitting && !this.retryEntry &&
      !this.retryAnswer && !this.refreshing;
  }

  private async poll(read: ReadCancellation, currentRead: () => boolean): Promise<void> {
    const epoch: number = this.epoch;
    const revision: number = this.revision;
    const id: string = this.assignmentId;
    try {
      const snapshot: GameplaySnapshot = await this.repository.gameplay(id, read);
      if (currentRead() && this.current(epoch, revision, id)) { this.applyRefresh(snapshot); }
    } catch (error) {
      if (currentRead() && this.current(epoch, revision, id)) { this.reportRefreshFailure(error as Object, false); }
    }
  }

  submitAnswer(autoNextDelay: number = 0): Promise<void> { return this.submission.submitAnswer(autoNextDelay); }

  retrySubmission(autoNextDelay: number = 0): Promise<void> { return this.submission.retrySubmission(autoNextDelay); }

  get minigameLaunching(): boolean { return this.minigame.busy; }

  minigameDock(): GameplayMinigameDockView | null {
    const level: GameplayLevel | null = this.currentLevel();
    if (level === null || level.question?.kind !== 'minigame') { return null; }
    const nextIndex: number = this.activeIndex + 1;
    return projectGameplayMinigameDock(level, this.now, {
      retryAnswer: this.retryAnswer, launching: this.minigameLaunching,
      launchEnabled: this.minigameAllowed(level.completedAt.length > 0 ? 'replay' : 'play'),
      nextReadable: this.hasReadableQuestion(nextIndex), nextEnabled: this.canMoveTo(nextIndex)
    });
  }

  minigameAllowed(mode: GameplayMinigameMode): boolean {
    return isGameplayMinigameAllowed(this.snapshot?.detail, this.currentLevel(), mode, this.now, {
      sceneReady: !this.minigameLaunching && this.minigame.session === null && this.visible && this.error.length === 0,
      answerAllowed: mode === 'play' && this.answerAllowed(),
      replayReady: !this.starting && !this.loading && !this.refreshing && !this.submitting &&
        !this.retryAnswer && !this.advancing && this.rankUp === null
    });
  }

  startMinigame(mode: GameplayMinigameMode, autoNextDelay: number = 0): Promise<void> {
    return this.submission.startMinigame(mode, autoNextDelay);
  }

  submitMinigame(sessionLevelId: string, input: GameplayMinigameSubmitInput, requestId: string,
    autoNextDelay: number = 0): Promise<MinigameSettlement> {
    return this.submission.submitMinigame(sessionLevelId, input, requestId, autoNextDelay);
  }
}
