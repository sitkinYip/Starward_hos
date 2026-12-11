import { entryAutomaticClues } from '../../business/GameplayClues';
import { GameplayAnswerResult, GameplayClue, GameplayCompletionTarget, GameplayLevel,
  GameplaySnapshot } from '../../business/GameplayModels';
import { currentGameplayFinaleTarget, GameplaySuccessPresentation } from '../../business/GameplaySettlement';
import { FinaleStage, GameplayAnswerBurst, GameplayBurstContinuation, GameplayRankUp } from './GameplayTypes';

const MANUAL_BURST_IDLE_MS: number = 3000;
const CLUE_BURST_DELAY_MS: number = 1800;
const AUTO_NEXT_DELAY_MS: number = 1500;

export interface GameplayPresentationState {
  completionRevision: number;
  finaleStage: FinaleStage;
  completionClues: GameplayClue[];
  automaticClue: GameplayClue | null;
  answerBurst: GameplayAnswerBurst | null;
  rankUp: GameplayRankUp | null;
  advancing: boolean;
  readonly snapshot: GameplaySnapshot | null;
  readonly activeIndex: number;
  readonly refreshing: boolean;
  canMoveTo(index: number): boolean;
  answerBurstCurrent(burst: GameplayAnswerBurst): boolean;
  imageOwnerKey(): string;
  currentLevel(): GameplayLevel | null;
}

export class GameplayPresentationCoordinator {
  private readonly state: GameplayPresentationState;
  private readonly selectQuestion: (index: number) => void;
  private burstTimer: number = -1;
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

  constructor(state: GameplayPresentationState, selectQuestion: (index: number) => void) {
    this.state = state;
    this.selectQuestion = selectQuestion;
  }

  clueToken(): number { return this.clueGeneration; }

  rankToken(): number { return this.rankGeneration; }

  clearCompletion(): void {
    this.state.completionRevision = 0;
    this.state.completionClues = [];
  }

  presentEntry(previousClueIds: string[], snapshot: GameplaySnapshot, clueGeneration: number): void {
    if (clueGeneration !== this.clueGeneration) { return; }
    this.automaticClueQueue = entryAutomaticClues(previousClueIds, snapshot);
    this.entryClueSequence = this.automaticClueQueue.length > 0;
    this.state.automaticClue = this.automaticClueQueue.shift() ?? null;
  }

  presentAnswer(plan: GameplaySuccessPresentation, result: GameplayAnswerResult, submittedIndex: number,
    clueGeneration: number, autoNextDelay: number, isCurrent: () => boolean): void {
    if (clueGeneration !== this.clueGeneration) { return; }
    if (plan.rankUp !== null) { this.pendingRankUp = plan.rankUp; }
    if (plan.kind === 'finale') {
      this.presentFinale(plan.automaticClues, plan.completionClues ?? [], plan.finaleTarget);
    } else if (plan.kind === 'completion') {
      this.presentCompletion(plan.completionClues ?? []);
    } else {
      this.presentSuccessBurst(plan, result, submittedIndex, autoNextDelay, isCurrent);
    }
  }

  moveToQuestion(index: number): void {
    if (this.state.answerBurst !== null && this.state.answerBurstCurrent(this.state.answerBurst)) {
      this.clearQueuedClues();
      this.selectQuestion(index);
      this.presentPendingRankUp();
      return;
    }
    this.cancelAutomaticClues(this.state.finaleStage === 'destination');
    this.selectQuestion(index);
  }

  currentFinaleTarget(): GameplayCompletionTarget | null {
    return currentGameplayFinaleTarget(this.state.snapshot, this.finaleTarget);
  }

  cancelAutoAdvance(): void {
    if (this.state.answerBurst?.autoAdvance === true) {
      this.clearAnswerBurst();
      this.presentPendingRankUp();
    }
    this.clueAdvanceIndex = -1;
  }

  cancelAutomaticClues(keepDestination: boolean = false): void {
    this.clearQueuedClues();
    this.entryClueSequence = false;
    this.state.automaticClue = null;
    if (!keepDestination || this.state.finaleStage !== 'destination') {
      this.clearFinale();
      this.cancelRankUpPresentation();
    }
  }

  suspendClueReading(): void {
    this.clearQueuedClues();
    if (this.state.finaleStage === 'idle') { this.cancelRankUpPresentation(); }
  }

  private clearQueuedClues(): void {
    this.clearAnswerBurst();
    this.clueGeneration++;
    this.automaticClueQueue = [];
    this.pendingCompletionClues = null;
    this.clueAdvanceIndex = -1;
  }

  private clearFinale(): void {
    this.state.finaleStage = 'idle';
    this.finaleTarget = null;
  }

  cancelRankUpPresentation(): void {
    this.rankGeneration++;
    this.pendingRankUp = null;
    this.rankCompletionRevision = 0;
    this.state.rankUp = null;
  }

  private presentPendingRankUp(): void {
    if (this.pendingRankUp !== null && this.state.answerBurst === null) {
      this.state.rankUp = this.pendingRankUp;
      this.pendingRankUp = null;
    }
  }

  dismissRankUp(rank: GameplayRankUp): void {
    if (this.state.rankUp === rank) { this.state.rankUp = null; }
  }

  finishAnswerBurst(burst: GameplayAnswerBurst, advance: boolean): void {
    if (!this.state.answerBurstCurrent(burst) || (advance && burst.autoAdvance)) { return; }
    this.continueAfterBurst(burst, advance);
  }

  private continueAfterBurst(burst: GameplayAnswerBurst, advance: boolean): void {
    this.clearAnswerBurst();
    if (burst.continuation === 'clues') {
      this.state.automaticClue = this.automaticClueQueue.shift() ?? null;
      return;
    }
    if (advance && burst.nextIndex > this.state.activeIndex && !this.state.refreshing &&
      this.state.canMoveTo(burst.nextIndex) && (!burst.autoAdvance || this.state.snapshot?.detail.currentIndex === burst.nextIndex)) {
      this.selectQuestion(burst.nextIndex);
    }
    this.presentPendingRankUp();
  }

  discardAnswerBurst(): void {
    if (this.state.answerBurst !== null) { this.cancelAutomaticClues(); }
  }

  private clearAnswerBurst(): void {
    if (this.burstTimer !== -1) {
      clearTimeout(this.burstTimer);
      this.burstTimer = -1;
    }
    this.state.answerBurst = null;
    this.state.advancing = false;
  }

  finishCompletionPresentation(revision: number): void {
    if (revision > 0 && revision === this.state.completionRevision && this.state.finaleStage === 'combination') {
      if (this.currentFinaleTarget() !== null) {
        this.state.finaleStage = 'destination';
        return;
      }
      this.clearFinale();
    }
    if (revision <= 0 || revision !== this.rankCompletionRevision) { return; }
    this.rankCompletionRevision = 0;
    this.presentPendingRankUp();
  }

  finishAutomaticClue(clue: GameplayClue, allowAdvance: boolean): void {
    if (this.state.automaticClue !== clue) { return; }
    if (!allowAdvance) { this.clueAdvanceIndex = -1; }
    this.state.automaticClue = this.automaticClueQueue.shift() ?? null;
    if (this.state.automaticClue !== null) { return; }
    if (this.state.finaleStage === 'clues') {
      this.state.finaleStage = 'combination';
      return;
    }
    this.entryClueSequence = false;
    const index: number = this.clueAdvanceIndex;
    const completion: GameplayClue[] | null = this.pendingCompletionClues;
    this.clueAdvanceIndex = -1;
    this.pendingCompletionClues = null;
    if (completion !== null && this.state.snapshot?.detail.status === 'completed') {
      this.presentCompletion(completion);
      return;
    }
    if (this.state.snapshot?.detail.status === 'active' && index === this.state.snapshot.detail.currentIndex &&
      index > this.state.activeIndex && !this.state.refreshing && this.state.canMoveTo(index)) {
      this.selectQuestion(index);
    }
    this.presentPendingRankUp();
  }

  isEntryClue(clue: GameplayClue): boolean {
    return this.entryClueSequence && this.state.automaticClue === clue;
  }

  presentingEntryClues(): boolean {
    return this.state.automaticClue !== null && this.entryClueSequence;
  }

  private presentCompletion(clues: GameplayClue[]): void {
    this.state.completionClues = clues;
    const revision: number = ++this.completionSequence;
    this.rankCompletionRevision = this.pendingRankUp === null ? 0 : revision;
    this.state.completionRevision = revision;
  }

  private presentFinale(clues: GameplayClue[], combinations: GameplayClue[], target: GameplayCompletionTarget | null): void {
    this.finaleTarget = target;
    this.automaticClueQueue = clues;
    this.state.finaleStage = 'notice';
    this.presentCompletion(combinations);
  }

  acknowledgeFinale(revision: number): void {
    if (this.state.finaleStage !== 'notice' || revision !== this.state.completionRevision ||
      this.state.snapshot?.detail.status !== 'completed') { return; }
    this.state.automaticClue = this.automaticClueQueue.shift() ?? null;
    this.state.finaleStage = this.state.automaticClue === null ? 'combination' : 'clues';
  }

  dismissFinaleDestination(revision: number): void {
    if (revision !== this.state.completionRevision || this.state.finaleStage !== 'destination') { return; }
    this.clearFinale();
    this.finishCompletionPresentation(revision);
  }

  private presentSuccessBurst(plan: GameplaySuccessPresentation, result: GameplayAnswerResult,
    submittedIndex: number, autoNextDelay: number, isCurrent: () => boolean): void {
    const snapshot: GameplaySnapshot = result.assignment;
    const completed: boolean = snapshot.detail.status === 'completed';
    const level: GameplayLevel | undefined = plan.level;
    if (level === undefined || level.id !== this.state.currentLevel()?.id || level.completedAt.length === 0 ||
      (!completed && snapshot.detail.status !== 'active')) {
      this.presentPendingRankUp();
      return;
    }
    if (plan.kind === 'automatic') {
      this.automaticClueQueue = plan.automaticClues;
      this.pendingCompletionClues = plan.completionClues;
      this.clueAdvanceIndex = plan.autoNextIndex;
      this.showBurst(level.id, completed, result.xpDelta, -1, 'clues', CLUE_BURST_DELAY_MS, isCurrent);
      return;
    }
    if (plan.autoNextIndex >= 0) {
      const delay: number = Number.isFinite(autoNextDelay) ? Math.max(0, Math.min(AUTO_NEXT_DELAY_MS, autoNextDelay)) : 0;
      if (delay === 0) {
        this.selectQuestion(plan.autoNextIndex);
        this.presentPendingRankUp();
      } else {
        this.showBurst(level.id, completed, result.xpDelta, plan.autoNextIndex, 'next', delay, isCurrent);
      }
      return;
    }
    const nextIndex: number = !completed && snapshot.levels[submittedIndex + 1]?.question ? submittedIndex + 1 : -1;
    this.showBurst(level.id, completed, result.xpDelta, nextIndex, 'manual', MANUAL_BURST_IDLE_MS, isCurrent);
  }

  private showBurst(levelId: string, completed: boolean, xpDelta: number, nextIndex: number,
    continuation: GameplayBurstContinuation, durationMs: number, isCurrent: () => boolean): void {
    this.clearAnswerBurst();
    const burst = new GameplayAnswerBurst(++this.answerBurstSequence, this.state.imageOwnerKey(),
      levelId, completed, xpDelta, nextIndex, continuation, durationMs);
    this.state.answerBurst = burst;
    this.state.advancing = burst.autoAdvance;
    this.burstTimer = setTimeout(() => {
      if (this.state.answerBurst !== burst) { return; }
      if (!this.state.answerBurstCurrent(burst) || (burst.continuation !== 'manual' && !isCurrent())) {
        this.discardAnswerBurst();
        return;
      }
      this.continueAfterBurst(burst, burst.autoAdvance);
    }, durationMs);
  }
}
