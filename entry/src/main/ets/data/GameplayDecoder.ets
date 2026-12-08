import { GameFailure, utf8Length } from '../business/Models';
import { GameplayAnswerResult, GameplayClue, GameplayClueContent, GameplayCompletionTarget, GameplayContentBlock,
  GameplayEffect, GameplayLevel, GameplayMinigameConfig, GameplayMinigameStartResult, GameplayMinigameStats,
  GameplayMinigameSubmissionMeta, GameplayOption, GameplayPresentation, GameplayQuestion,
  GameplaySnapshot } from '../business/GameplayModels';
import { isAllowedMinigameUrl, isMinigameDuration, isMinigameScore, isMinigameStats, isMinigameTimestamp,
  minigameEntryMatches } from '../business/MinigameProtocol';
import { decodeAssignmentRecord, decodeExtraDisplay, decodePlayerRecord, dtoReader } from './DtoDecoder';
import { JsonReader } from './JsonReader';

function invalid(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '服务返回了不兼容的冒险数据，请重试或联系管理员。');
}

const reader: JsonReader = new JsonReader(invalid);

function presentation(value: Object): GameplayPresentation {
  const source: Record<string, Object> = reader.record(value);
  const result: GameplayPresentation = new GameplayPresentation();
  const backgroundMode: string | undefined = reader.optionalText(source['backgroundMode']);
  result.backgroundMode = backgroundMode === undefined ? undefined : reader.oneOf(backgroundMode, ['inherit', 'custom', 'none']);
  result.hideTitle = reader.optionalBool(source['hideTitle']);
  const bgmMode: string | undefined = reader.optionalText(source['bgmMode']);
  result.bgmMode = bgmMode === undefined ? undefined : reader.oneOf(bgmMode, ['inherit', 'custom', 'silent']);
  result.bgmUrl = reader.optionalText(source['bgmUrl']);
  result.backgroundUrl = reader.optionalText(source['backgroundUrl']);
  const style: string | undefined = reader.optionalText(source['completionStyle']);
  result.completionStyle = style === undefined ? undefined : reader.oneOf(style, ['normal', 'finale']);
  return result;
}

function minigameConfig(value: Object, extraAllowedOrigins: string[]): GameplayMinigameConfig {
  const source = reader.record(value);
  const config = new GameplayMinigameConfig();
  config.entryUrl = reader.text(source['entryUrl'], true);
  config.slug = reader.text(source['slug'], true);
  config.versionHash = reader.text(source['versionHash'], true);
  if (!isAllowedMinigameUrl(config.entryUrl, extraAllowedOrigins) ||
    !minigameEntryMatches(config.entryUrl, config.slug, config.versionHash)) { throw invalid(); }
  const judge = reader.text(source['judgeMode']);
  const bgm = reader.text(source['bgmPolicy']);
  const orientation = reader.text(source['orientation']);
  if ((judge !== 'result' && judge !== 'score' && judge !== 'answer') ||
    (bgm !== 'pause_host' && bgm !== 'keep_host') ||
    (orientation !== 'any' && orientation !== 'portrait' && orientation !== 'landscape')) { throw invalid(); }
  const minScore = source['minScore'];
  if (judge === 'score' ? !isMinigameScore(minScore) : minScore !== null) { throw invalid(); }
  config.judgeMode = judge;
  config.minScore = minScore as number | null;
  config.bgmPolicy = bgm;
  config.orientation = orientation;
  config.allowReplay = reader.bool(source['allowReplay']);
  config.actionLabel = reader.text(source['actionLabel']);
  try {
    config.gameConfigJson = JSON.stringify(reader.record(source['gameConfig']), (_key: string, item: Object): Object => {
      if (typeof item === 'number' && !Number.isFinite(item)) { throw invalid(); }
      return item;
    });
  } catch {
    throw invalid();
  }
  if (config.actionLabel.length > 30 || utf8Length(config.gameConfigJson) > 32768) { throw invalid(); }
  return config;
}

function minigameSubmissionMeta(value: Object): GameplayMinigameSubmissionMeta {
  const source = reader.record(value);
  const outcome = reader.text(source['outcome']);
  const score = source['score'];
  const summary = reader.text(source['summary']);
  const duration = source['durationMs'];
  const stats = source['stats'];
  if ((outcome !== 'passed' && outcome !== 'failed') || summary.length > 120 ||
    (score !== null && !isMinigameScore(score)) || (duration !== null && !isMinigameDuration(duration)) ||
    (stats !== null && !isMinigameStats(stats))) { throw invalid(); }
  const meta = new GameplayMinigameSubmissionMeta();
  meta.outcome = outcome;
  meta.score = score as number | null;
  meta.summary = summary;
  meta.durationMs = duration as number | null;
  meta.stats = stats as GameplayMinigameStats | null;
  return meta;
}

function question(value: Object, extraAllowedOrigins: string[]): GameplayQuestion {
  const source: Record<string, Object> = reader.record(value);
  const result: GameplayQuestion = new GameplayQuestion();
  result.id = reader.text(source['id'], true);
  result.kind = reader.oneOf(source['kind'], ['text', 'choice', 'minigame']);
  if (result.kind === 'minigame') {
    result.minigame = minigameConfig(source['minigame'], extraAllowedOrigins);
  } else if (source['minigame'] !== undefined && source['minigame'] !== null) {
    throw invalid();
  }
  result.title = reader.text(source['title']);
  result.placeholder = reader.text(source['placeholder']);
  const content: Object[] = reader.array(source['content']);
  for (let i: number = 0; i < content.length; i++) {
    const item: Record<string, Object> = reader.record(content[i]);
    const block: GameplayContentBlock = new GameplayContentBlock();
    block.text = reader.text(item['text']);
    block.hint = reader.text(item['hint']);
    block.imageUrl = reader.text(item['imageUrl']);
    block.imageUrls = reader.stringArray(item['imageUrls']);
    block.videoUrl = reader.text(item['videoUrl']);
    result.content.push(block);
  }
  const options: Object[] = reader.array(source['options']);
  const keys: string[] = [];
  for (let i: number = 0; i < options.length; i++) {
    const item: Record<string, Object> = reader.record(options[i]);
    const option: GameplayOption = new GameplayOption();
    option.key = reader.text(item['key'], true);
    option.text = reader.text(item['text']);
    option.imageUrl = reader.text(item['imageUrl']);
    option.videoUrl = reader.text(item['videoUrl']);
    if (keys.indexOf(option.key) >= 0) {
      throw invalid();
    }
    keys.push(option.key);
    result.options.push(option);
  }
  return result;
}

function level(value: Object, extraAllowedOrigins: string[]): GameplayLevel {
  const source: Record<string, Object> = reader.record(value);
  const result: GameplayLevel = new GameplayLevel();
  result.id = reader.text(source['id'], true);
  result.position = reader.integer(source['position']);
  result.xp = reader.integer(source['xp']);
  result.autoNext = reader.bool(source['autoNext']);
  result.completedAt = reader.date(source['completedAt']);
  result.wrongCount = reader.integer(source['wrongCount']);
  result.cooldownUntil = reader.date(source['cooldownUntil']);
  result.locked = reader.bool(source['locked']);
  result.presentationOverride = presentation(source['presentationOverride']);
  result.question = source['question'] === null ? null : question(source['question'], extraAllowedOrigins);
  result.lastAnswer = reader.text(source['lastAnswer']);
  result.hasPenalty = reader.optionalBool(source['hasPenalty']) ?? false;
  const meta = source['lastSubmissionMeta'];
  if (meta !== null && meta !== undefined) { result.lastSubmissionMeta = minigameSubmissionMeta(meta); }
  if (result.question !== null) {
    result.extraDisplay = decodeExtraDisplay(source['extraDisplay']);
  }
  return result;
}

function effect(value: Object): GameplayEffect {
  const source: Record<string, Object> = reader.record(value);
  const result: GameplayEffect = new GameplayEffect();
  result.type = reader.oneOf(source['type'], ['clue']);
  result.clueId = reader.text(source['clueId'], true);
  result.autoPlay = reader.optionalBool(source['autoPlay']);
  return result;
}

export function decodeGameplayClue(value: Object): GameplayClue {
  const source: Record<string, Object> = reader.record(value);
  const result: GameplayClue = new GameplayClue();
  result.id = reader.text(source['id'], true);
  result.source = reader.oneOf(reader.optionalText(source['source']) || 'session', ['session', 'question']);
  result.definitionId = reader.optionalText(source['definitionId']) || result.id;
  result.question = reader.optionalText(source['question']) || '';
  result.sessionLevel = reader.optionalText(source['sessionLevel']) || '';
  result.trigger = reader.oneOf(source['trigger'],
    ['start', 'level_completed', 'session_completed', 'manual', 'question_completed']);
  result.kind = reader.oneOf(source['kind'], ['text', 'image', 'video', 'link', 'letter', 'bless']);
  result.position = reader.integer(source['position']);
  result.narrative = reader.text(source['narrative']);
  result.autoPlay = reader.bool(source['autoPlay']);
  result.unlockedAt = reader.date(source['unlockedAt']);
  const body: Record<string, Object> = reader.record(source['content']);
  const content: GameplayClueContent = new GameplayClueContent();
  content.title = reader.text(body['title']);
  content.text = reader.text(body['text']);
  content.url = reader.text(body['url']);
  content.imageUrls = reader.stringArray(body['imageUrls']);
  content.buttonText = reader.text(body['buttonText']);
  content.description = reader.optionalText(body['description']);
  content.tips = reader.optionalText(body['tips']);
  result.content = content;
  if (result.source === 'question' && (result.question.length === 0 || result.sessionLevel.length === 0 ||
    result.trigger !== 'question_completed' || result.kind === 'letter' || result.kind === 'bless')) {
    throw invalid();
  }
  return result;
}

function completionTarget(value: Object): GameplayCompletionTarget | null {
  if (value === null) {
    return null;
  }
  const source: Record<string, Object> = reader.record(value);
  const result: GameplayCompletionTarget = new GameplayCompletionTarget();
  result.kind = reader.oneOf(source['kind'], ['narrative', 'link']);
  if (result.kind === 'narrative') {
    result.id = reader.text(source['id'], true);
  } else {
    result.url = reader.text(source['url']);
  }
  return result;
}

export function decodeGameplay(body: string, extraAllowedOrigins: string[] = []): GameplaySnapshot {
  return decodeGameplayRecord(dtoReader.parse(body), extraAllowedOrigins);
}

function decodeGameplayRecord(source: Record<string, Object>, extraAllowedOrigins: string[]): GameplaySnapshot {
  const result: GameplaySnapshot = new GameplaySnapshot();
  result.detail = decodeAssignmentRecord(source);
  result.presentation = presentation(source['presentation']);
  result.completionTarget = completionTarget(source['completionTarget']);
  const levels: Object[] = reader.array(source['levels']);
  const ids: string[] = [];
  const unlocked: boolean = result.detail.startedAt.length > 0 && result.detail.status !== 'cancelled';
  if (levels.length !== result.detail.totalLevels || result.detail.currentIndex > Math.max(0, levels.length - 1)) {
    throw invalid();
  }
  for (let i: number = 0; i < levels.length; i++) {
    const item: GameplayLevel = level(levels[i], extraAllowedOrigins);
    if (ids.indexOf(item.id) >= 0 || ((!unlocked || i > result.detail.currentIndex) &&
      (item.question !== null || item.lastAnswer.length > 0)) ||
      (unlocked && i <= result.detail.currentIndex && item.question === null)) {
      throw invalid();
    }
    ids.push(item.id);
    result.levels.push(item);
  }
  const clues: Object[] = reader.array(source['clues']);
  for (let i: number = 0; i < clues.length; i++) {
    result.clues.push(decodeGameplayClue(clues[i]));
  }
  if (source['transitionEffects'] !== undefined) {
    result.transitionEffectsProvided = true;
    const effects: Object[] = reader.array(source['transitionEffects']);
    for (let i: number = 0; i < effects.length; i++) {
      result.transitionEffects.push(effect(effects[i]));
    }
  }
  return result;
}

function minigameToken(value: Object): string {
  const token: string = reader.text(value, true, 128);
  if (token.trim().length === 0) { throw invalid(); }
  return token;
}

export function decodeMinigameStart(body: string): GameplayMinigameStartResult {
  const source: Record<string, Object> = reader.parse(body);
  const mode = reader.text(source['mode']);
  const result = new GameplayMinigameStartResult();
  result.startedAt = reader.text(source['startedAt']);
  result.serverTime = reader.text(source['serverTime']);
  if (!isMinigameTimestamp(result.startedAt) || !isMinigameTimestamp(result.serverTime)) { throw invalid(); }
  if (mode === 'play') {
    result.attemptToken = minigameToken(source['attemptToken']);
    const expiresAt = reader.text(source['expiresAt']);
    if (!isMinigameTimestamp(expiresAt) || Date.parse(expiresAt) <= Date.parse(result.startedAt)) { throw invalid(); }
    result.expiresAt = expiresAt;
  } else if (mode !== 'replay' || source['attemptToken'] !== null || source['expiresAt'] !== null) {
    throw invalid();
  }
  result.mode = mode;
  return result;
}

// 旧答题回执的 JSON 往返把溢出数字转成 null，并把 -0 转成 0。
function normalizeAnswerValue(value: Object | null): Object | null {
  if (typeof value === 'number') {
    return Number.isFinite(value) ? (value === 0 ? 0 : value) : null;
  }
  if (Array.isArray(value)) {
    const items: Object[] = value as Object[];
    for (let i: number = 0; i < items.length; i++) { items[i] = normalizeAnswerValue(items[i]) as Object; }
  } else if (value !== null && typeof value === 'object') {
    normalizeAnswerNumbers(value as Record<string, Object>);
  }
  return value;
}

function normalizeAnswerNumbers(source: Record<string, Object>): void {
  for (const key of Object.keys(source)) { source[key] = normalizeAnswerValue(source[key]) as Object; }
}

export function decodeGameplayAnswer(body: string, extraAllowedOrigins: string[] = []): GameplayAnswerResult {
  const source: Record<string, Object> = reader.parse(body);
  const result: GameplayAnswerResult = new GameplayAnswerResult();
  result.result = reader.oneOf(source['result'], ['correct', 'incorrect', 'already_completed']);
  result.rejectedReason = reader.optionalText(source['rejectedReason']) ?? '';
  if (result.rejectedReason.length > 100) { throw invalid(); }
  const nextToken = source['nextAttemptToken'];
  if (nextToken !== null && nextToken !== undefined) {
    if (result.result !== 'incorrect') { throw invalid(); }
    result.nextAttemptToken = minigameToken(nextToken);
  }
  result.xpDelta = reader.integer(source['xpDelta']);
  result.rewardIds = reader.stringArray(source['rewardIds']);
  if (result.rewardIds.some((id: string) => id.length === 0)) {
    throw invalid();
  }
  if (source['effects'] !== undefined) {
    result.effectsProvided = true;
    const effects: Object[] = reader.array(source['effects']);
    for (let i: number = 0; i < effects.length; i++) {
      result.effects.push(effect(effects[i]));
    }
  }
  const assignment = reader.record(source['assignment']);
  normalizeAnswerNumbers(assignment);
  result.assignment = decodeGameplayRecord(assignment, extraAllowedOrigins);
  const player = reader.record(source['player']);
  normalizeAnswerNumbers(player);
  result.player = decodePlayerRecord(player);
  // A replay keeps the old outcome but returns freshly read assignment/player facts.
  // Do not infer current progress, rank or XP from the historical result/xpDelta.
  return result;
}
