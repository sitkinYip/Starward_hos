import { entryAutomaticClues } from '../../business/GameplayClues';
import { GameplayAnswerResult, GameplayClue, GameplayCompletionTarget, GameplayLevel,
  GameplaySnapshot } from '../../business/GameplayModels';
import { currentGameplayFinaleTarget, GameplaySuccessPresentation } from '../../business/GameplaySettlement';
import { FinaleStage, GameplayAnswerBurst, GameplayRankUp } from './GameplayTypes';

const MANUAL_BURST_IDLE_MS: number = 3000;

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
  moveTo(index: number): void;
  answerBurstCurrent(burst: GameplayAnswerBurst): boolean;
  imageOwnerKey(): string;
  currentLevel(): GameplayLevel | null;
}

export class GameplayPresentationCoordinator {
  private readonly state: GameplayPresentationState;
  private readonly selectQuestion: (index: number) => void;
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
    if (plan.rankUp !== null) { this.pendingRankUp = plan.rankUp; }
    if (clueGeneration !== this.clueGeneration) { return; }
    if (plan.kind === 'finale') {
      this.presentFinale(plan.automaticClues, plan.completionClues ?? [], plan.finaleTarget);
    } else if (plan.kind === 'automatic') {
      this.automaticClueQueue = plan.automaticClues;
      this.pendingCompletionClues = plan.completionClues;
      this.clueAdvanceIndex = plan.clueAdvanceIndex;
      this.state.automaticClue = this.automaticClueQueue.shift() ?? null;
    } else if (plan.kind === 'completion') {
      this.presentCompletion(plan.completionClues ?? []);
    } else {
      this.presentRegularSuccess(result, plan.level, submittedIndex, autoNextDelay, isCurrent);
    }
  }

  moveToQuestion(index: number): void {
    if (this.state.answerBurst !== null && this.state.answerBurstCurrent(this.state.answerBurst)) {
      this.clearAnswerBurst();
      this.cancelAutoAdvance();
      this.advanceSettledAnswer(index);
      return;
    }
    this.cancelAutomaticClues(this.state.finaleStage === 'destination');
    this.cancelAutoAdvance();
    this.selectQuestion(index);
  }

  currentFinaleTarget(): GameplayCompletionTarget | null {
    return currentGameplayFinaleTarget(this.state.snapshot, this.finaleTarget);
  }

  cancelAutoAdvance(): void {
    if (this.advanceTimer !== -1) {
      clearTimeout(this.advanceTimer);
      this.advanceTimer = -1;
      if (this.state.answerBurst?.autoAdvance === true) { this.clearAnswerBurst(); }
      this.presentPendingRankUp();
    }
    this.clueAdvanceIndex = -1;
    this.state.advancing = false;
  }

  cancelAutomaticClues(keepDestination: boolean = false): void {
    const hadBurst: boolean = this.state.answerBurst !== null;
    this.clearAnswerBurst();
    this.clueGeneration++;
    this.automaticClueQueue = [];
    this.entryClueSequence = false;
    this.pendingCompletionClues = null;
    this.clueAdvanceIndex = -1;
    this.state.automaticClue = null;
    if (!keepDestination || this.state.finaleStage !== 'destination') {
      this.clearFinale();
      this.cancelRankUpPresentation();
    }
    if (hadBurst) { this.cancelAutoAdvance(); }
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
    const nextIndex: number = this.state.activeIndex + 1;
    if (advance && burst.nextIndex >= 0 && !this.state.refreshing && this.state.canMoveTo(nextIndex)) {
      this.state.moveTo(nextIndex);
      return;
    }
    this.clearAnswerBurst();
    this.cancelAutoAdvance();
    this.presentPendingRankUp();
  }

  discardAnswerBurst(): void {
    if (this.state.answerBurst === null) { return; }
    this.clearAnswerBurst();
    this.cancelRankUpPresentation();
    this.cancelAutoAdvance();
  }

  private clearAnswerBurst(): void {
    if (this.burstDismissTimer !== -1) {
      clearTimeout(this.burstDismissTimer);
      this.burstDismissTimer = -1;
    }
    this.state.answerBurst = null;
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

  private presentRegularSuccess(result: GameplayAnswerResult, level: GameplayLevel | undefined,
    submittedIndex: number, autoNextDelay: number, isCurrent: () => boolean): void {
    const snapshot: GameplaySnapshot = result.assignment;
    const completed: boolean = snapshot.detail.status === 'completed';
    if (level === undefined || level.id !== this.state.currentLevel()?.id || level.completedAt.length === 0 ||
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
    const burst: GameplayAnswerBurst = new GameplayAnswerBurst(++this.answerBurstSequence, this.state.imageOwnerKey(),
      level.id, completed, result.xpDelta, nextIndex, autoAdvance);
    this.state.answerBurst = burst;
    if (!autoAdvance) {
      this.scheduleManualBurstDismissal(burst);
      return;
    }
    this.state.advancing = true;
    const timer: number = setTimeout(() => {
      if (this.advanceTimer !== timer) { return; }
      this.advanceTimer = -1;
      this.state.advancing = false;
      if (!isCurrent() || this.state.answerBurst !== burst) { return; }
      if (!this.state.answerBurstCurrent(burst)) {
        this.discardAnswerBurst();
      } else if (this.state.activeIndex === submittedIndex && this.state.snapshot?.detail.currentIndex === autoIndex &&
        this.state.canMoveTo(autoIndex)) {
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
      if (this.state.answerBurstCurrent(burst)) { this.finishAnswerBurst(burst, false); }
    }, MANUAL_BURST_IDLE_MS);
    this.burstDismissTimer = timer;
  }

  private advanceSettledAnswer(index: number): void {
    this.clearAnswerBurst();
    this.selectQuestion(index);
    this.presentPendingRankUp();
  }
}
