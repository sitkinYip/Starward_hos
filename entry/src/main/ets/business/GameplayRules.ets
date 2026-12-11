import { GameplayLevel, GameplayMinigameMode, GameplaySnapshot } from './GameplayModels';
import { isAllowedMinigameUrl } from './MinigameProtocol';
import { AssignmentDetail, GameFailure, isPlayerSessionFailure, isTransientReadFailure } from './Models';

export function gameplayBlockedReason(snapshot: GameplaySnapshot | null, level: GameplayLevel | null,
  activeIndex: number, now: number): string {
  return gameplayAnswerBlock(snapshot, level, activeIndex, now)?.message ?? '';
}

export type GameplayAnswerBlockKind = 'info' | 'cooldown' | 'locked';

export interface GameplayAnswerBlock {
  kind: GameplayAnswerBlockKind;
  message: string;
}

export function gameplayAnswerBlock(snapshot: GameplaySnapshot | null, level: GameplayLevel | null,
  activeIndex: number, now: number): GameplayAnswerBlock | null {
  if (snapshot === null || level === null || level.question === null) {
    return { kind: 'info', message: '题目尚未解锁。' };
  }
  if (snapshot.detail.status === 'cancelled') {
    return { kind: 'info', message: '本场冒险已取消。' };
  }
  if (level.completedAt.length > 0) {
    return { kind: 'info', message: '当前题目已完成。' };
  }
  if (snapshot.detail.endsAt.length > 0 && Date.parse(snapshot.detail.endsAt) <= now) {
    return { kind: 'info', message: '本次冒险已经结束。' };
  }
  if (snapshot.detail.startsAt.length > 0 && Date.parse(snapshot.detail.startsAt) > now) {
    return { kind: 'info', message: '冒险尚未开始，请耐心等待。' };
  }
  if (snapshot.detail.status !== 'active') {
    return { kind: 'info', message: '当前场次不能提交答案。' };
  }
  if (activeIndex !== snapshot.detail.currentIndex) {
    return { kind: 'info', message: '请先完成前面的题目。' };
  }
  if (level.locked) {
    return { kind: 'locked', message: '此题已永久锁定' };
  }
  const remaining: number = cooldownSeconds(level, now);
  if (Number.isFinite(remaining) && remaining > 0) {
    const minutes: string = Math.floor(remaining / 60).toString().padStart(2, '0');
    const seconds: string = (remaining % 60).toString().padStart(2, '0');
    return { kind: 'cooldown', message: `距离再次尝试还有 ${minutes}:${seconds}` };
  }
  return null;
}

function cooldownSeconds(level: GameplayLevel, now: number): number {
  return Math.ceil((Date.parse(level.cooldownUntil) - now) / 1000);
}

export function validateGameplayAnswer(rawAnswer: string): string {
  const length: number = rawAnswer.trim().length;
  if (length === 0) { return '请先输入或选择答案。'; }
  return length > 4000 ? '答案不能超过4000字。' : '';
}

export function isRetryableGameplayError(error: Object): boolean {
  return error instanceof GameFailure && (error.code === 'NETWORK_ERROR' || error.code === 'TIMEOUT' ||
    error.code === 'CONTRACT_ERROR' || error.status === 408 || error.status === 429 || error.status >= 500);
}

export function isTransientGameplayRefreshFailure(error: Object): boolean {
  return error instanceof GameFailure && !isPlayerSessionFailure(error) && error.code !== 'SESSION_OFFLINE' &&
    error.status !== 403 && error.status !== 404 && error.status !== 410 && isTransientReadFailure(error);
}

export type GameplayMinigameDockAction = 'launch' | 'replay' | 'next' | 'retry' | 'none';

export interface GameplayMinigameDockView {
  action: GameplayMinigameDockAction;
  actionLabel: string;
  launchEnabled: boolean;
  replayInField: boolean;
  nextEnabled: boolean;
}

export interface GameplayMinigameDockState {
  retryAnswer: boolean;
  launching: boolean;
  launchEnabled: boolean;
  nextReadable: boolean;
  nextEnabled: boolean;
}

export function projectGameplayMinigameDock(level: GameplayLevel | null, now: number,
  state: GameplayMinigameDockState): GameplayMinigameDockView | null {
  if (level === null || level.question?.kind !== 'minigame') { return null; }
  const config = level.question.minigame;
  const completed: boolean = level.completedAt.length > 0;
  const replay: boolean = completed && config?.allowReplay === true;
  const showNext: boolean = completed && state.nextReadable;
  let action: GameplayMinigameDockAction = 'none';
  if (state.retryAnswer) { action = 'retry'; }
  else if (!completed) { action = 'launch'; }
  else if (showNext) { action = 'next'; }
  else if (replay) { action = 'replay'; }

  let label: string = completed ? '再次体验' : config?.actionLabel || '开始挑战';
  const remaining: number = cooldownSeconds(level, now);
  if (state.launching) { label = '正在启动…'; }
  else if (!completed && remaining > 0) { label = `${remaining} 秒后可挑战`; }
  return {
    action: action, actionLabel: label, launchEnabled: state.launchEnabled,
    replayInField: action === 'next' && replay, nextEnabled: showNext && state.nextEnabled
  };
}

export interface GameplayMinigameAccess {
  sceneReady: boolean;
  answerAllowed: boolean;
  replayReady: boolean;
}

export function isGameplayMinigameAllowed(detail: AssignmentDetail | undefined, level: GameplayLevel | null,
  mode: GameplayMinigameMode, now: number, access: GameplayMinigameAccess): boolean {
  const config = level?.question?.minigame;
  if (level === null || detail === undefined || !config || !isAllowedMinigameUrl(config.entryUrl) ||
    !access.sceneReady) { return false; }
  if (mode === 'play') { return access.answerAllowed; }
  return config.allowReplay && level.completedAt.length > 0 && !level.locked && access.replayReady &&
    (detail.status === 'active' || detail.status === 'completed') &&
    !(Date.parse(detail.startsAt) > now) && !(Date.parse(detail.endsAt) <= now);
}
