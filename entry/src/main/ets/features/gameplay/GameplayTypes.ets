export type FinaleStage = 'idle' | 'notice' | 'clues' | 'combination' | 'destination';

export class EntryIntent {
  readonly assignmentId: string;
  readonly requestId: string;
  readonly previousClueIds: string[];

  constructor(assignmentId: string, requestId: string, previousClueIds: string[]) {
    this.assignmentId = assignmentId;
    this.requestId = requestId;
    this.previousClueIds = previousClueIds.slice();
  }
}

export class AnswerIntent {
  readonly assignmentId: string;
  readonly sessionLevelId: string;
  readonly answer: string;
  readonly requestId: string;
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

export class AnswerDraft {
  readonly levelId: string;
  answer: string;

  constructor(levelId: string, answer: string) {
    this.levelId = levelId;
    this.answer = answer;
  }
}

export type GameplayBurstContinuation = 'manual' | 'clues' | 'next';

export class GameplayAnswerBurst {
  readonly id: number;
  readonly owner: string;
  readonly levelId: string;
  readonly completed: boolean;
  readonly xpDelta: number;
  readonly nextIndex: number;
  readonly continuation: GameplayBurstContinuation;
  readonly durationMs: number;
  readonly expiresAt: number;

  constructor(id: number, owner: string, levelId: string, completed: boolean, xpDelta: number, nextIndex: number,
    continuation: GameplayBurstContinuation, durationMs: number) {
    this.id = id;
    this.owner = owner;
    this.levelId = levelId;
    this.completed = completed;
    this.xpDelta = xpDelta;
    this.nextIndex = nextIndex;
    this.continuation = continuation;
    this.durationMs = durationMs;
    this.expiresAt = Date.now() + durationMs;
  }

  get autoAdvance(): boolean { return this.continuation === 'next'; }
}

export { GameplayRankUp, GameplayAnswerJudgment } from '../../business/GameplaySettlement';
export { GameplayMinigameDockAction, GameplayMinigameDockView } from '../../business/GameplayRules';
