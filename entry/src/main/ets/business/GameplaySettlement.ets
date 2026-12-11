import { answerAutomaticClues, completionCombinations } from './GameplayClues';
import { GameplayAnswerResult, GameplayClue, GameplayCompletionTarget, GameplayLevel,
  GameplaySnapshot } from './GameplayModels';

export class GameplayRankUp {
  readonly order: number;
  readonly name: string;

  constructor(order: number, name: string) {
    this.order = order;
    this.name = name;
  }
}

export interface GameplayAnswerJudgment {
  readonly levelId: string;
  readonly correct: boolean;
  readonly message: string;
}

type GameplayPresentationKind = 'finale' | 'automatic' | 'completion' | 'regular';

export interface GameplaySuccessPresentation {
  kind: GameplayPresentationKind;
  level: GameplayLevel | undefined;
  rankUp: GameplayRankUp | null;
  automaticClues: GameplayClue[];
  completionClues: GameplayClue[] | null;
  finaleTarget: GameplayCompletionTarget | null;
  autoNextIndex: number;
}

export interface GameplayAnswerSettlement {
  message: string;
  danger: boolean;
  judgment: GameplayAnswerJudgment | null;
  presentation: GameplaySuccessPresentation | null;
}

export function detectGameplayRankUp(result: GameplayAnswerResult, level: GameplayLevel | undefined,
  previousOrder: number): GameplayRankUp | null {
  const rank = result.player.level;
  if (result.result !== 'correct' || result.assignment.detail.status === 'cancelled' || !(previousOrder >= 0) ||
    level === undefined || level.completedAt.length === 0 || !(rank.order > previousOrder) ||
    rank.name.trim().length === 0) { return null; }
  return new GameplayRankUp(rank.order, rank.name);
}

/** 只从本次判题回执推导反馈和演出。 */
export function deriveGameplaySettlement(result: GameplayAnswerResult, levelId: string,
  previous: GameplaySnapshot | null, previousRankOrder: number): GameplayAnswerSettlement {
  const danger: boolean = result.result === 'incorrect';
  const snapshot: GameplaySnapshot = result.assignment;
  if (snapshot.detail.status === 'cancelled') {
    return { message: '本场冒险已取消，进度已同步。', danger, judgment: null, presentation: null };
  }
  const levelIndex: number = snapshot.levels.findIndex((item: GameplayLevel) => item.id === levelId);
  const level: GameplayLevel | undefined = levelIndex >= 0 ? snapshot.levels[levelIndex] : undefined;
  if (danger) {
    const message: string = incorrectMessage(level);
    return { message, danger, judgment: { levelId, correct: false, message }, presentation: null };
  }
  if (result.result !== 'correct') {
    return { message: '', danger, judgment: null, presentation: null };
  }
  const message: string = snapshot.detail.status === 'completed' ? '全部题目已经完成。' : '回答正确，当前题目已完成。';
  return {
    message, danger, judgment: { levelId, correct: true, message },
    presentation: successPresentation(result, level, levelIndex, previous, previousRankOrder)
  };
}

function incorrectMessage(level: GameplayLevel | undefined): string {
  if (level?.locked) { return '当前题目已永久锁定。请联系游戏管理员处理。'; }
  return (level?.cooldownUntil || '').length > 0 ? '惩罚倒计时结束后可以再次作答。' : '可以继续尝试。';
}

function successPresentation(result: GameplayAnswerResult, level: GameplayLevel | undefined, levelIndex: number,
  previous: GameplaySnapshot | null, previousRankOrder: number): GameplaySuccessPresentation {
  const snapshot: GameplaySnapshot = result.assignment;
  const completed: boolean = snapshot.detail.status === 'completed';
  const newCompletion: boolean = completed && previous?.detail.status !== 'completed';
  const finale: boolean = newCompletion && snapshot.presentation.completionStyle === 'finale';
  const effects = result.effectsProvided ? result.effects : undefined;
  const automaticClues: GameplayClue[] = level === undefined ? [] : answerAutomaticClues(previous, snapshot, level, effects);
  const completionClues: GameplayClue[] | null = newCompletion && snapshot.detail.totalLevels > 1 ?
    completionCombinations(previous, snapshot, effects) : null;
  let kind: GameplayPresentationKind = 'regular';
  if (finale) { kind = 'finale'; }
  else if (automaticClues.length > 0) { kind = 'automatic'; }
  else if (completionClues !== null) { kind = 'completion'; }
  const nextIndex: number = snapshot.detail.currentIndex;
  const autoNextIndex: number = snapshot.detail.status === 'active' && level?.autoNext && level.completedAt.length > 0 &&
    nextIndex > levelIndex && snapshot.levels[nextIndex]?.question ? nextIndex : -1;
  return {
    kind, level, rankUp: detectGameplayRankUp(result, level, previousRankOrder), automaticClues, completionClues,
    finaleTarget: finale ? snapshot.completionTarget : null, autoNextIndex
  };
}

export function currentGameplayFinaleTarget(snapshot: GameplaySnapshot | null,
  accepted: GameplayCompletionTarget | null): GameplayCompletionTarget | null {
  const current: GameplayCompletionTarget | null = snapshot?.completionTarget ?? null;
  if (snapshot?.detail.status !== 'completed' || accepted === null || current === null || current.kind !== accepted.kind) {
    return null;
  }
  if (current.kind === 'narrative' && current.id.length > 0 && current.id === accepted.id) { return current; }
  return current.kind === 'link' && current.url.trim().length > 0 && current.url === accepted.url ? current : null;
}
