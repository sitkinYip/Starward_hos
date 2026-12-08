import { GameplayMinigameConfig, GameplayMinigameJudgeMode, GameplayMinigameMode } from '../business/GameplayModels';
import { MINIGAME_PROTOCOL_VERSION, MinigameContext, MinigameHostState, minigameObjectRecord,
  MinigameProtocolMessage, readMinigameMessage } from '../business/MinigameProtocol';
import { createDefaultMinigameJsapiRegistry } from './DefaultMinigameJsapi';
import { encodeHostJsapiResponseMessage, JsapiManifest, JsapiRequest, parseJsapiRequest } from './JsapiProtocol';
import { JsapiHostActions, JsapiRegistry } from './JsapiRegistry';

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

export class MinigameGameMessage extends MinigameProtocolMessage {
  jsapi: JsapiRequest | null = null;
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

export function parseGameMessage(raw: string): MinigameGameMessage | null {
  if (raw.length > 32768) { return null; }
  try {
    const envelope = minigameObjectRecord(JSON.parse(raw) as Object);
    if (envelope === null) { return null; }
    const payload = minigameObjectRecord(envelope['payload']);
    const type = envelope['type'];
    if (payload === null || typeof type !== 'string') { return null; }
    const message = new MinigameGameMessage();
    if (type === 'game:jsapi') {
      const request = parseJsapiRequest(envelope['requestId'], payload);
      if (request === null) { return null; }
      message.type = type;
      message.jsapi = request;
      return message;
    }
    return readMinigameMessage(type, payload, envelope['requestId'], message) ? message : null;
  } catch {
    return null;
  }
}

export function dispatchMinigameJsapiMessage(message: MinigameGameMessage, registry: JsapiRegistry,
  actions: JsapiHostActions): string | null {
  return message.jsapi === null ? null : encodeHostJsapiResponseMessage(registry.dispatch(message.jsapi, actions));
}
