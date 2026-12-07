import { GameplayMinigameConfig, GameplayMinigameMode, GameplayMinigameOutcome, GameplayMinigamePayload, GameplayMinigameStats,
  GameplayMinigameJudgeMode, GameplayMinigameSubmitInput } from './GameplayModels';
import { createDefaultMinigameJsapiRegistry } from '../jsapi/DefaultMinigameJsapi';
import { JsapiManifest, JsapiRequest, parseJsapiRequest } from '../jsapi/JsapiProtocol';

export const MINIGAME_PROTOCOL_VERSION: number = 1;
export const CONNECT_MESSAGE_TYPE: string = 'starward:connect';
export const EXIT_REQUEST_EVENT: string = 'exit_requested';
export const MINIGAME_REFERER_ORIGIN: string = 'https://sitkin.top/';
export const DEFAULT_MINIGAME_ORIGIN: string = 'https://games.sitkin.top';

const ENTRY_PATH: RegExp = /^\/minigames\/([a-z0-9][a-z0-9-]{1,47})\/([a-f0-9]{10})\/index\.html$/;
const HTTPS_AUTHORITY: RegExp = /^https:\/\/([a-z0-9.-]+)(?::([1-9][0-9]{0,4}))?(?=[/?#]|$)/;

export function parseMinigameOrigin(rawUrl: string): string {
  if (/[\s\x00-\x20\x7f\\]/.test(rawUrl)) { return ''; }
  const match = HTTPS_AUTHORITY.exec(rawUrl);
  if (match === null) { return ''; }
  const host: string = match[1];
  const port: string | undefined = match[2];
  if (host.length > 253 || (port !== undefined && (Number(port) > 65535 || port === '443'))) { return ''; }
  const labels: string[] = host.split('.');
  if (labels.some((label: string) => !/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/.test(label))) { return ''; }
  if (/^(?:[0-9]+|0x[0-9a-f]*)$/.test(labels[labels.length - 1]) &&
      (labels.length !== 4 || labels.some((label: string) => !/^(?:0|[1-9][0-9]{0,2})$/.test(label) ||
      Number(label) > 255))) { return ''; }
  return match[0];
}

export function isAllowedMinigameUrl(rawUrl: string, extraAllowedOrigins: string[] = []): boolean {
  const origin = parseMinigameOrigin(rawUrl);
  return origin.length > 0 && (origin === DEFAULT_MINIGAME_ORIGIN || extraAllowedOrigins.includes(origin)) &&
    ENTRY_PATH.test(rawUrl.slice(origin.length)) && !/[?#]/.test(rawUrl);
}

export function minigameEntryMatches(rawUrl: string, slug: string, versionHash: string): boolean {
  const path = ENTRY_PATH.exec(rawUrl.slice(parseMinigameOrigin(rawUrl).length));
  return path !== null && path[1] === slug && path[2] === versionHash;
}

export function isAllowedMinigameSubresourceOrNavigation(targetUrl: string, allowedOrigin: string,
  isMainFrame: boolean, entryUrl: string = ''): boolean {
  const origin = parseMinigameOrigin(targetUrl);
  return origin.length > 0 && origin === allowedOrigin &&
    (!isMainFrame || (targetUrl === entryUrl && isAllowedMinigameUrl(entryUrl, [allowedOrigin])));
}

export interface MinigameSafeArea {
  top: number;
  right: number;
  bottom: number;
  left: number;
}

export interface MinigameContext {
  theme: 'light' | 'dark';
  muted: boolean;
  reducedMotion: boolean;
  safeArea: MinigameSafeArea;
}

export interface MinigameHostState {
  wrongCount: number;
  cooldownUntil: string | null;
  locked: boolean;
  serverTime: string;
}

export type MinigameSubmitResult = 'correct' | 'incorrect' | 'already_completed' | 'rejected';

export interface MinigameCapabilities {
  inGameCooldown: boolean;
  inGameRetry: boolean;
  customExit: boolean;
}

interface MinigameRules {
  hasPenalty: boolean;
  judgeMode: GameplayMinigameJudgeMode;
  minScore?: number;
}

interface MinigameInit extends MinigameContext {
  protocolVersion: number;
  sessionId: string;
  mode: GameplayMinigameMode;
  config: Object;
  rules: MinigameRules;
  state: MinigameHostState;
  jsapi: JsapiManifest;
}

interface MinigameSuccess extends MinigameHostState {
  result: MinigameSubmitResult;
  reason?: string;
  hostWillClose: boolean;
}

interface MinigameError {
  code: string;
  message: string;
}

export class MinigameGameMessage {
  type: string = '';
  requestId: string = '';
  submit: GameplayMinigamePayload | null = null;
  capabilities: MinigameCapabilities | null = null;
  jsapi: JsapiRequest | null = null;
  eventName: string = '';
}

export function encodeConnectMessage(sessionId: string): string {
  return JSON.stringify({ type: CONNECT_MESSAGE_TYPE, protocolVersion: MINIGAME_PROTOCOL_VERSION, sessionId });
}

export function encodeHostInitMessage(sessionId: string, mode: GameplayMinigameMode, config: GameplayMinigameConfig,
  hasPenalty: boolean, context: MinigameContext, state: MinigameHostState,
  jsapi: JsapiManifest = createDefaultMinigameJsapiRegistry().manifest()): string {
  const payload: MinigameInit = {
    protocolVersion: MINIGAME_PROTOCOL_VERSION, sessionId, mode,
    theme: context.theme, muted: context.muted, reducedMotion: context.reducedMotion, safeArea: context.safeArea,
    config: JSON.parse(config.gameConfigJson) as Object,
    rules: { hasPenalty, judgeMode: config.judgeMode, minScore: config.minScore ?? undefined },
    state, jsapi
  };
  return JSON.stringify({ type: 'host:init', payload });
}

export function encodeHostContextUpdateMessage(payload: MinigameContext): string {
  return JSON.stringify({ type: 'host:contextUpdate', payload });
}

export function encodeHostStateUpdateMessage(payload: MinigameHostState): string {
  return JSON.stringify({ type: 'host:stateUpdate', payload });
}

export function encodeHostSubmitSuccessMessage(requestId: string, state: MinigameHostState, result: MinigameSubmitResult,
  hostWillClose: boolean, reason: string = ''): string {
  const data: MinigameSuccess = {
    wrongCount: state.wrongCount, cooldownUntil: state.cooldownUntil, locked: state.locked,
    serverTime: state.serverTime, result, reason: reason || undefined, hostWillClose
  };
  return JSON.stringify({ type: 'host:response', requestId, ok: true, data });
}

export function encodeHostSubmitErrorMessage(requestId: string, code: string, message: string): string {
  const error: MinigameError = { code, message };
  return JSON.stringify({ type: 'host:response', requestId, ok: false, error });
}

function objectRecord(value: Object | undefined): Record<string, Object> | null {
  return value !== null && typeof value === 'object' && !Array.isArray(value) ? value as Record<string, Object> : null;
}

function limitedText(value: Object | undefined, max: number): boolean {
  return typeof value === 'string' && value.length <= max;
}

export function isMinigameScore(value: Object | undefined): boolean {
  return typeof value === 'number' && Number.isFinite(value) && Math.abs(value) <= 1e9;
}

export function isMinigameDuration(value: Object | undefined): boolean {
  return typeof value === 'number' && Number.isInteger(value) && value >= 0 && value <= 86400000;
}

export function isMinigameStats(value: Object | undefined): boolean {
  const fields = objectRecord(value);
  if (fields === null) { return false; }
  const keys: string[] = Object.keys(fields);
  return keys.length <= 16 && keys.every((key: string) => key.length <= 40 &&
    (limitedText(fields[key], 80) || (typeof fields[key] === 'number' && Number.isFinite(fields[key] as number))));
}

export function isMinigameSubmitInput(input: GameplayMinigameSubmitInput): boolean {
  return input.attemptToken.trim().length > 0 && input.attemptToken.length <= 128 && isSubmitPayload(input);
}

function isSubmitPayload(input: GameplayMinigamePayload): boolean {
  return (input.outcome === 'passed' || input.outcome === 'failed') &&
    (input.score === undefined || isMinigameScore(input.score)) &&
    (input.answer === undefined || limitedText(input.answer, 4000)) &&
    (input.summary === undefined || limitedText(input.summary, 120)) &&
    (input.durationMs === undefined || isMinigameDuration(input.durationMs)) &&
    (input.stats === undefined || isMinigameStats(input.stats));
}

export function parseGameMessage(raw: string): MinigameGameMessage | null {
  if (raw.length > 32768) { return null; }
  try {
    const envelope = objectRecord(JSON.parse(raw) as Object);
    if (envelope === null) { return null; }
    const payload = objectRecord(envelope['payload']);
    if (payload === null) { return null; }
    const message = new MinigameGameMessage();
    const type = envelope['type'];
    if (type === 'game:ready') {
      const flags = objectRecord(payload['capabilities']);
      if (flags === null || typeof flags['inGameCooldown'] !== 'boolean' ||
        typeof flags['inGameRetry'] !== 'boolean') { return null; }
      const customExit = flags['customExit'];
      if (customExit !== undefined && typeof customExit !== 'boolean') { return null; }
      message.capabilities = { inGameCooldown: flags['inGameCooldown'] as boolean,
        inGameRetry: flags['inGameRetry'] as boolean, customExit: customExit === true };
    } else if (type === 'game:jsapi') {
      const request = parseJsapiRequest(envelope['requestId'], payload);
      if (request === null) { return null; }
      message.jsapi = request;
    } else if (type === 'game:submit') {
      const id = envelope['requestId'];
      if (typeof id !== 'string' || id.trim().length === 0 || id.length > 100) { return null; }
      const input: GameplayMinigamePayload = {
        outcome: payload['outcome'] as GameplayMinigameOutcome,
        score: payload['score'] as number | undefined,
        answer: payload['answer'] as string | undefined,
        summary: payload['summary'] as string | undefined,
        durationMs: payload['durationMs'] as number | undefined,
        stats: payload['stats'] as GameplayMinigameStats | undefined
      };
      if (!isSubmitPayload(input)) { return null; }
      message.requestId = id;
      message.submit = input;
    } else if (type === 'game:exit') {
      const reason = payload['reason'];
      if ((reason !== undefined && reason !== 'user_cancel' && reason !== 'completed' && reason !== 'error') ||
        (payload['message'] !== undefined && !limitedText(payload['message'], 240))) { return null; }
    } else if (type === 'game:event') {
      const name = payload['name'];
      if (typeof name !== 'string' || name.trim().length === 0 || name.length > 100 ||
        (payload['payload'] !== undefined && objectRecord(payload['payload']) === null)) { return null; }
      message.eventName = name;
    } else {
      return null;
    }
    message.type = type as string;
    return message;
  } catch {
    return null;
  }
}

export function isMinigameTimestamp(value: string): boolean {
  const iso = /^\d{4}-\d{2}-\d{2}T(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.\d+)?(?:Z|[+-](?:[01]\d|2[0-3]):[0-5]\d)$/;
  if (!iso.test(value) ||
    !Number.isFinite(Date.parse(value))) { return false; }
  const day = new Date(value.slice(0, 10) + 'T00:00:00Z');
  return Number.isFinite(day.getTime()) && day.toISOString().slice(0, 10) === value.slice(0, 10);
}

export function computeServerTimeOffsetMs(serverTime: string, now: number = Date.now()): number {
  return isMinigameTimestamp(serverTime) && Number.isFinite(now) ? Date.parse(serverTime) - now : 0;
}

export function computeRemainingCooldownMs(cooldownUntil: string | null, offset: number = 0,
  now: number = Date.now()): number {
  return cooldownUntil !== null && isMinigameTimestamp(cooldownUntil) && Number.isFinite(offset) && Number.isFinite(now) ?
    Math.max(0, Date.parse(cooldownUntil) - now - offset) : 0;
}
