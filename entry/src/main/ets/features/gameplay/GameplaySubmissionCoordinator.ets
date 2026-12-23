import { GameRepository } from '../../business/GameRepository';
import { GameplayAnswerResult, GameplayLevel, GameplayMinigameMode, GameplayMinigameSubmitInput,
  GameplaySnapshot } from '../../business/GameplayModels';
import { isRetryableGameplayError, validateGameplayAnswer } from '../../business/GameplayRules';
import { deriveGameplaySettlement, GameplayAnswerSettlement } from '../../business/GameplaySettlement';
import { GameFailure, isPlayerSessionFailure, Player } from '../../business/Models';
import { GameplayMinigameLaunch } from '../GameplayMinigameLaunch';
import { MinigameSettlement } from '../GameplayMinigameSession';
import { widgetResourceUnavailable } from '../WidgetSync';
import { GameplayAnswerToastState } from './GameplayAnswerToastState';
import { GameplayDraftStore } from './GameplayDraftStore';
import { GameplayPoller } from './GameplayPoller';
import { GameplayPresentationCoordinator } from './GameplayPresentationCoordinator';
import { AnswerIntent, EntryIntent, GameplayAnswerJudgment } from './GameplayTypes';

export interface GameplaySubmissionState {
  readonly minigame: GameplayMinigameLaunch;
  readonly activeIndex: number;
  readonly draftAnswer: string;
  readonly now: number;
  readonly refreshing: boolean;
  snapshot: GameplaySnapshot | null;
  loading: boolean;
  starting: boolean;
  retryEntry: boolean;
  error: string;
  errorCode: string;
  refreshError: string;
  submitting: boolean;
  retryAnswer: boolean;
  readonly answerToast: GameplayAnswerToastState;
  feedback: string;
  feedbackDanger: boolean;
  feedbackVersion: number;
  answerJudgment: GameplayAnswerJudgment | null;
  currentLevel(): GameplayLevel | null;
  answerAllowed(): boolean;
  minigameAllowed(mode: GameplayMinigameMode): boolean;
  tick(): void;
}

export interface GameplaySubmissionScope {
  assignmentId: string;
  owner: string;
  current: () => boolean;
}

export interface GameplaySubmissionActions {
  scope: () => GameplaySubmissionScope;
  beginEntry: (assignmentId: string) => GameplaySubmissionScope;
  accept: (snapshot: GameplaySnapshot) => void;
  restoreForm: (index: number) => void;
  clearRefreshFacts: () => void;
  fail: (failure: Object) => void;
  requestIdentity: () => string;
  currentPlayer: () => Player | null;
  playerAccepted: (player: Player, rewardGranted: boolean, earnedXp: number) => void;
}

export class GameplaySubmissionCoordinator {
  private readonly repository: GameRepository;
  private readonly state: GameplaySubmissionState;
  private readonly actions: GameplaySubmissionActions;
  private readonly drafts: GameplayDraftStore;
  private readonly poller: GameplayPoller;
  private readonly presentation: GameplayPresentationCoordinator;
  private entries: EntryIntent[] = [];

  constructor(repository: GameRepository, state: GameplaySubmissionState, actions: GameplaySubmissionActions,
    drafts: GameplayDraftStore, poller: GameplayPoller, presentation: GameplayPresentationCoordinator) {
    this.repository = repository;
    this.state = state;
    this.actions = actions;
    this.drafts = drafts;
    this.poller = poller;
    this.presentation = presentation;
  }

  async enter(id: string, previousClueIds: string[]): Promise<void> {
    if (this.actions.scope().owner.length === 0 || id.length === 0 || this.state.starting ||
      this.state.loading || this.state.refreshing) { return; }
    this.state.minigame.reset();
    this.poller.interrupt();
    const scope: GameplaySubmissionScope = this.actions.beginEntry(id);
    const clueGeneration: number = this.presentation.clueToken();
    this.state.starting = true;
    this.state.error = '';
    this.state.errorCode = '';
    this.state.refreshError = '';
    let intent: EntryIntent | undefined = this.entries.find((item: EntryIntent) => item.assignmentId === id);
    if (intent === undefined) {
      intent = new EntryIntent(id, this.actions.requestIdentity(), previousClueIds);
      this.entries.push(intent);
    }
    this.state.retryEntry = true;
    try {
      const snapshot: GameplaySnapshot = await this.repository.startAssignment(id, intent.requestId);
      if (!scope.current()) { return; }
      if (snapshot.detail.id !== id || snapshot.detail.player !== scope.owner ||
        snapshot.detail.startedAt.length === 0 || (snapshot.detail.status !== 'active' &&
        snapshot.detail.status !== 'completed' && snapshot.detail.status !== 'cancelled')) {
        throw new GameFailure('CONTRACT_ERROR', '服务尚未确认入场，请重试原请求。');
      }
      this.actions.accept(snapshot);
      if (!scope.current()) { return; }
      this.confirmEntry(id);
      this.state.retryEntry = false;
      this.actions.restoreForm(snapshot.detail.currentIndex);
      if (scope.current()) { this.presentation.presentEntry(intent.previousClueIds, snapshot, clueGeneration); }
    } catch (error) {
      if (scope.current()) {
        this.state.retryEntry = isRetryableGameplayError(error as Object);
        if (!this.state.retryEntry) { this.confirmEntry(id); }
        this.actions.fail(error as Object);
      }
    } finally {
      if (scope.current()) {
        this.state.starting = false;
        this.poller.schedule();
      }
    }
  }

  confirmEntry(id: string): void {
    this.entries = this.entries.filter((item: EntryIntent) => item.assignmentId !== id);
  }

  reset(): void { this.entries = []; }

  async submitAnswer(autoNextDelay: number = 0): Promise<void> {
    const level: GameplayLevel | null = this.state.currentLevel();
    if (level === null || level.question?.kind === 'minigame' || !this.state.answerAllowed()) {
      return;
    }
    const validation: string = validateGameplayAnswer(this.state.draftAnswer);
    if (validation.length > 0) {
      this.state.answerToast.show(validation, 'validation');
      return;
    }
    const intent = this.answerIntent(level.id, this.state.draftAnswer, this.actions.requestIdentity());
    this.drafts.trackAnswer(intent);
    await this.performAnswer(intent, autoNextDelay);
  }

  async startMinigame(mode: GameplayMinigameMode, autoNextDelay: number = 0): Promise<void> {
    this.state.tick();
    const level = this.state.currentLevel();
    const config = level?.question?.minigame;
    if (level === null || !config || !this.state.minigameAllowed(mode)) { return; }
    this.poller.interrupt();
    const scope: GameplaySubmissionScope = this.actions.scope();
    await this.state.minigame.open(this.repository, scope.assignmentId, level, config, mode,
      new Date(this.state.now).toISOString(), this.actions.requestIdentity,
      () => scope.current() && this.state.currentLevel()?.id === level.id,
      (input: GameplayMinigameSubmitInput, requestId: string) =>
        this.submitMinigame(level.id, input, requestId, autoNextDelay),
      isRetryableGameplayError, (failure: GameFailure) =>
        this.handleMinigameFailure(failure, scope));
    if (scope.current()) { this.poller.schedule(); }
  }

  async submitMinigame(sessionLevelId: string, input: GameplayMinigameSubmitInput, requestId: string,
    autoNextDelay: number = 0): Promise<MinigameSettlement> {
    const session = this.state.minigame.session;
    if (session?.mode !== 'play' || session.levelId !== sessionLevelId ||
      this.state.currentLevel()?.id !== sessionLevelId || this.state.submitting || this.state.refreshing) {
      throw new GameFailure('CANCELLED', '本次小游戏会话已结束。');
    }
    const scope: GameplaySubmissionScope = this.actions.scope();
    const previous = this.state.snapshot;
    const submittedIndex = this.state.activeIndex;
    const clueGeneration = this.presentation.clueToken();
    const intent = this.answerIntent(sessionLevelId, '', requestId);
    this.poller.interrupt();
    this.state.submitting = true;
    try {
      const result = await this.repository.answerMinigameAssignment(scope.assignmentId, sessionLevelId, input, requestId,
        session.cancellation);
      if (!scope.current() || this.state.minigame.session !== session) {
        throw new GameFailure('CANCELLED', '本次小游戏会话已结束。');
      }
      this.requireAnswerOwner(result, scope, sessionLevelId);
      return {
        result,
        apply: (stayInGame: boolean) => {
          if (!scope.current() || this.state.currentLevel()?.id !== sessionLevelId) { return; }
          this.acceptAnswerFacts(result);
          if (scope.current()) {
            this.restoreSettledForm(intent, submittedIndex);
            if (!stayInGame) {
              this.applySettledAnswer(result, intent, previous, submittedIndex, clueGeneration, autoNextDelay, scope.current);
            }
          }
        }
      };
    } catch (error) {
      if (error instanceof GameFailure && scope.current() && this.state.minigame.session === session) {
        this.handleMinigameFailure(error, scope);
      }
      throw error instanceof GameFailure ? error : new GameFailure('REQUEST_FAILED', '提交失败，请稍后重试。');
    } finally {
      if (scope.current()) {
        this.state.submitting = false;
        this.poller.schedule();
      }
    }
  }

  private handleMinigameFailure(failure: GameFailure, scope: GameplaySubmissionScope): void {
    if (isPlayerSessionFailure(failure) || widgetResourceUnavailable(failure) || failure.code === 'SESSION_OFFLINE') {
      this.state.minigame.reset();
      this.actions.clearRefreshFacts();
      this.actions.fail(failure);
    } else if (failure.status === 409) {
      void this.recoverRejection(scope);
    }
  }

  private answerIntent(levelId: string, answer: string, requestId: string): AnswerIntent {
    const scope: GameplaySubmissionScope = this.actions.scope();
    const player: Player | null = this.actions.currentPlayer();
    const order: number = player !== null && player.id === scope.owner && player.level.id.length > 0 ?
      player.level.order : -1;
    return new AnswerIntent(scope.assignmentId, levelId, answer, requestId, order, this.presentation.rankToken());
  }

  async retrySubmission(autoNextDelay: number = 0): Promise<void> {
    const scope: GameplaySubmissionScope = this.actions.scope();
    if (!this.state.retryAnswer || this.state.submitting || this.state.loading || this.state.refreshing ||
      scope.owner.length === 0) {
      return;
    }
    const intent: AnswerIntent | undefined = this.drafts.pendingAnswer(scope.assignmentId);
    if (intent !== undefined) {
      await this.performAnswer(intent, autoNextDelay);
    }
  }

  private async recoverRejection(scope: GameplaySubmissionScope): Promise<void> {
    this.state.loading = true;
    try {
      const snapshot: GameplaySnapshot = await this.repository.gameplay(scope.assignmentId);
      if (scope.current()) {
        this.actions.accept(snapshot);
        this.actions.restoreForm(this.state.activeIndex);
      }
    } catch (error) {
      if (scope.current()) {
        this.state.snapshot = null;
        this.actions.fail(error as Object);
      }
    } finally {
      if (scope.current()) {
        this.state.loading = false;
      }
    }
  }

  private requireAnswerOwner(result: GameplayAnswerResult, scope: GameplaySubmissionScope, sessionLevelId: string): void {
    if (result.player.id !== scope.owner || result.assignment.detail.id !== scope.assignmentId ||
      result.assignment.detail.player !== scope.owner ||
      !result.assignment.levels.some((level: GameplayLevel) => level.id === sessionLevelId)) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回的答题身份不一致，请确认原请求结果。');
    }
  }

  private acceptAnswerFacts(result: GameplayAnswerResult): void {
    this.actions.accept(result.assignment);
    this.actions.playerAccepted(result.player, result.rewardIds.length > 0, result.result === 'correct' ? result.xpDelta : 0);
  }

  private restoreSettledForm(intent: AnswerIntent, submittedIndex: number): void {
    this.drafts.settleAnswer(intent);
    this.actions.restoreForm(submittedIndex);
  }

  private applySettledAnswer(result: GameplayAnswerResult, intent: AnswerIntent, previous: GameplaySnapshot | null,
    submittedIndex: number, clueGeneration: number, autoNextDelay: number, current: () => boolean): void {
    const previousRankOrder: number = intent.rankGeneration === this.presentation.rankToken() ? intent.rankOrder : -1;
    const settlement: GameplayAnswerSettlement =
      deriveGameplaySettlement(result, intent.sessionLevelId, previous, previousRankOrder);
    this.state.feedbackDanger = settlement.danger;
    if (settlement.message.length > 0) { this.state.feedback = settlement.message; }
    if (settlement.presentation !== null) {
      this.presentation.presentAnswer(settlement.presentation, result, submittedIndex, clueGeneration, autoNextDelay, current);
    }
    if (this.state.feedback.length > 0) {
      if (settlement.judgment !== null) { this.state.answerJudgment = settlement.judgment; }
      this.state.feedbackVersion++;
    }
  }

  private async performAnswer(intent: AnswerIntent, autoNextDelay: number): Promise<void> {
    this.poller.interrupt();
    const scope: GameplaySubmissionScope = this.actions.scope();
    const previous: GameplaySnapshot | null = this.state.snapshot;
    const submittedIndex: number = this.state.activeIndex;
    const clueGeneration: number = this.presentation.clueToken();
    this.presentation.cancelAutoAdvance();
    this.state.submitting = true;
    this.state.retryAnswer = true;
    this.state.answerToast.clear();
    this.state.feedback = '';
    this.state.answerJudgment = null;
    try {
      const result: GameplayAnswerResult = await this.repository.answerAssignment(scope.assignmentId,
        intent.sessionLevelId, intent.answer, intent.requestId);
      if (!scope.current()) {
        return;
      }
      this.requireAnswerOwner(result, scope, intent.sessionLevelId);
      this.acceptAnswerFacts(result);
      if (!scope.current()) { return; }
      this.restoreSettledForm(intent, submittedIndex);
      this.applySettledAnswer(result, intent, previous, submittedIndex, clueGeneration, autoNextDelay, scope.current);
    } catch (error) {
      if (scope.current()) {
        const failure: Object = error as Object;
        const retry: boolean = isRetryableGameplayError(failure);
        this.state.retryAnswer = retry;
        if (!retry) {
          this.drafts.discardAnswer(intent);
          if (isPlayerSessionFailure(failure)) {
            this.actions.fail(failure);
          } else if (error instanceof GameFailure && (error.status === 403 || error.status === 404 || error.status === 410)) {
            this.state.snapshot = null;
            this.actions.fail(failure);
          } else {
            if (error instanceof GameFailure && error.status === 409) { await this.recoverRejection(scope); }
            if (scope.current() && this.state.currentLevel()?.id === intent.sessionLevelId && this.state.error.length === 0) {
              const message: string = error instanceof Error && error.message.length > 0 ?
                error.message : '提交失败，请稍后重试。';
              this.state.answerToast.show(message, 'rejection');
            }
          }
        }
      }
    } finally {
      if (scope.current()) {
        this.state.submitting = false;
        this.poller.schedule();
      }
    }
  }
}
