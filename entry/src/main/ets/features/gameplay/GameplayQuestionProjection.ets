import { ordinaryClues } from '../../business/GameplayClues';
import { GameplayClue, GameplayCompletionTarget, GameplayContentBlock, GameplayLevel,
  GameplayOption, GameplaySnapshot } from '../../business/GameplayModels';
import { GameplayAnswerBlock } from '../../business/GameplayRules';
import { externalClueLinkHref } from '../../platform/network/ExternalClueLink';
import { GameplayComposerAction, GameplayComposerView } from '../GameplayAnswerComposer';
import { GameplayProgressItem } from '../GameplayChrome';
import { GameplayViewModel } from '../GameplayViewModel';
import { FinaleStage, GameplayMinigameDockView } from './GameplayTypes';

export function readableQuestionId(play: GameplayViewModel): string {
  const level: GameplayLevel | null = play.currentLevel();
  return level?.question ? level.id : '';
}

export function levelById(snapshot: GameplaySnapshot | null, id: string): GameplayLevel | undefined {
  return snapshot?.levels.find((level: GameplayLevel) => level.id === id);
}

export function contentBlocks(snapshot: GameplaySnapshot | null, id: string): GameplayContentBlock[] {
  return levelById(snapshot, id)?.question?.content ?? [];
}

export function legacyQuestionText(snapshot: GameplaySnapshot | null, id: string, index: number, hint: boolean): string {
  const block: GameplayContentBlock | undefined = contentBlocks(snapshot, id)[index];
  return (hint ? block?.hint : block?.text) ?? '';
}

export function questionLegacyNodeId(snapshot: GameplaySnapshot | null, id: string, activeId: string,
  index: number, hint: boolean): string {
  return hint ? `question-hint-content-${index}` : id === activeId ?
    `question-content-text-${index}` : `question-rich-preview-${levelById(snapshot, id)?.position || 0}-${index}`;
}

export function currentCompleted(level: GameplayLevel | null): boolean {
  return (level?.completedAt ?? '').length > 0;
}

export function currentOption(level: GameplayLevel | null, key: string): GameplayOption | undefined {
  return level?.question?.options.find((option: GameplayOption) => option.key === key);
}

export function shownAnswer(level: GameplayLevel | null, draft: string): string {
  return currentCompleted(level) ? level?.lastAnswer || '' : draft;
}

export function buildGameplayComposerView(play: GameplayViewModel, minigame: GameplayMinigameDockView | null,
  presentationReady: boolean, minigameOwnerReady: boolean): GameplayComposerView {
  const level: GameplayLevel | null = play.currentLevel();
  const answer: string = shownAnswer(level, play.draftAnswer);
  const option: GameplayOption | undefined = currentOption(level, answer);
  const completed: boolean = currentCompleted(level);
  const answerAction: GameplayComposerAction = completed ?
    play.canMoveTo(play.activeIndex + 1) ? 'next' : 'none' :
    play.retryAnswer && !play.submitting ? 'retry' : 'submit';
  const action: GameplayComposerAction = minigame?.action ?? answerAction;
  const minigameLaunchEnabled: boolean = minigame?.launchEnabled === true && presentationReady && minigameOwnerReady;
  let actionEnabled: boolean = presentationReady && action !== 'none';
  if (action === 'submit') { actionEnabled = actionEnabled && play.answerAllowed(); }
  else if (action === 'launch' || action === 'replay') { actionEnabled = minigameLaunchEnabled; }
  else if (action === 'next' && minigame !== null) { actionEnabled = actionEnabled && minigame.nextEnabled; }
  return {
    buttonOnly: minigame !== null, actionLabel: minigame?.actionLabel ?? '',
    replayInField: minigame?.replayInField ?? false, minigameLaunchEnabled: minigameLaunchEnabled,
    choice: level?.question?.kind === 'choice', choiceKey: option?.key ?? '',
    choiceLabel: option ? option.text || `选项 ${option.key}` : '', answer: answer,
    placeholder: level?.question?.placeholder || '输入你的答案',
    editable: minigame === null && play.answerEditable(), completed: completed, choiceEnabled: presentationReady,
    action: action, actionEnabled: actionEnabled,
    submitting: play.submitting, advancing: play.advancing
  };
}

export function computeSwipeableQuestionIds(levels: GameplayLevel[], current: number, previous: string[] = []): string[] {
  if (!levels[current]?.question) { return []; }
  let first: number = current;
  let last: number = current;
  while (first > 0 && levels[first - 1].question !== null) { first--; }
  while (last + 1 < levels.length && levels[last + 1].question !== null) { last++; }
  // 同一可读区间保持 Swiper 页身份，成功刷新时无需替换页面数组。
  if (previous.length === last - first + 1 &&
    previous.every((id: string, index: number) => id === levels[first + index].id)) { return previous; }
  return levels.slice(first, last + 1).map((level: GameplayLevel) => level.id);
}

export function buildQuestionNavigationItems(play: GameplayViewModel, presentationReady: boolean): GameplayProgressItem[] {
  return (play.snapshot?.levels ?? []).map((level: GameplayLevel, index: number): GameplayProgressItem => ({
    id: level.id, completed: level.completedAt.length > 0,
    enabled: presentationReady && play.canMoveTo(index), locked: level.question === null
  }));
}

export function cluesForLevel(play: GameplayViewModel, playerId: string, level: GameplayLevel | null): GameplayClue[] {
  return play.visible && play.error.length === 0 && play.snapshot?.detail.player === playerId ?
    ordinaryClues(play.snapshot, level) : [];
}

export function buildQuestionPreviewClues(play: GameplayViewModel, playerId: string): Map<string, GameplayClue[]> {
  const clues: Map<string, GameplayClue[]> = new Map();
  const active: number = play.activeIndex;
  for (const level of (play.snapshot?.levels ?? []).slice(Math.max(0, active - 1), active + 2)) {
    const grants: GameplayClue[] = cluesForLevel(play, playerId, level);
    if (grants.length > 0) { clues.set(level.id, grants); }
  }
  return clues;
}

export function choicePopupStatus(level: GameplayLevel | null, draft: string, editable: boolean,
  prompted: boolean = false): string {
  if (currentCompleted(level)) { return '已作答 · 仅查看选项'; }
  if (!editable) { return '当前仅可查看选项'; }
  const selection: GameplayOption | undefined = currentOption(level, draft);
  if (selection) { return `已选 ${selection.key} · 点击选项可更换`; }
  return prompted ? '请先选择一个选项' : '请选择一个选项';
}

export function blockImages(block: GameplayContentBlock): string[] {
  const sources: string[] = [];
  if (block.imageUrl.length > 0) { sources.push(block.imageUrl); }
  for (const source of block.imageUrls) {
    if (source.length > 0 && !sources.includes(source)) { sources.push(source); }
  }
  return sources;
}

export function showsQuestionImages(play: GameplayViewModel, foreground: boolean, id: string): boolean {
  if (id === readableQuestionId(play)) { return true; }
  if (!foreground) { return false; }
  const levels: GameplayLevel[] = play.snapshot?.levels ?? [];
  const previous: GameplayLevel | undefined = levels[play.activeIndex - 1];
  const next: GameplayLevel | undefined = levels[play.activeIndex + 1];
  return (previous?.id === id && previous.question !== null) || (next?.id === id && next.question !== null);
}

export function titleVisible(snapshot: GameplaySnapshot | null, id: string): boolean {
  const hidden: boolean | undefined = levelById(snapshot, id)?.presentationOverride.hideTitle;
  return hidden === undefined ? snapshot?.presentation.hideTitle !== true : !hidden;
}

export function hasHints(snapshot: GameplaySnapshot | null, id: string): boolean {
  return contentBlocks(snapshot, id).some((block: GameplayContentBlock) => block.hint.trim().length > 0);
}

export type GameplayQuestionSeal = 'cooldown' | 'locked';
export type GameplayQuestionEdge = GameplayQuestionSeal | 'minigame-completed';

export function isCompletedMinigame(level: GameplayLevel | undefined): boolean {
  return level?.question?.kind === 'minigame' && currentCompleted(level);
}

export function gameplayQuestionEdge(level: GameplayLevel | undefined,
  seal: GameplayQuestionSeal | null): GameplayQuestionEdge | null {
  return seal ?? (isCompletedMinigame(level) ? 'minigame-completed' : null);
}

export function questionBlockNotice(play: GameplayViewModel): GameplayAnswerBlock | null {
  const level: GameplayLevel | null = play.currentLevel();
  return !level?.question || currentCompleted(level) ? null : play.answerBlock;
}

export function questionSeal(notice: GameplayAnswerBlock | null): GameplayQuestionSeal | null {
  const kind = notice?.kind;
  return kind === 'cooldown' || kind === 'locked' ? kind : null;
}

export function resolveFinalDestination(stage: FinaleStage, visible: boolean, error: string,
  target: GameplayCompletionTarget | null,
  normalizeLink: (href: string) => string = externalClueLinkHref): GameplayCompletionTarget | null {
  if (stage !== 'destination' || !visible || error.length > 0) { return null; }
  return target?.kind === 'narrative' || (target?.kind === 'link' && normalizeLink(target.url).length > 0) ?
    target : null;
}
