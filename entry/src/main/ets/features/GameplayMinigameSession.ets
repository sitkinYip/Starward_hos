import { GameplayAnswerResult, GameplayLevel, GameplayMinigameConfig, GameplayMinigameMode, GameplayMinigamePayload,
  GameplayMinigameSubmitInput } from '../business/GameplayModels';
import { computeRemainingCooldownMs, computeServerTimeOffsetMs, encodeHostContextUpdateMessage,
  encodeHostInitMessage, encodeHostStateUpdateMessage, encodeHostSubmitErrorMessage, encodeHostSubmitSuccessMessage,
  EXIT_REQUEST_EVENT, MinigameContext, MinigameGameMessage, MinigameHostState, MinigameSubmitResult } from
  '../business/MinigameProtocol';
import { GameFailure } from '../business/models';
import { ReadCancellation } from '../business/ReadCancellation';
import { createDefaultMinigameJsapiRegistry } from '../jsapi/DefaultMinigameJsapi';
import { encodeHostJsapiResponseMessage } from '../jsapi/JsapiProtocol';
import { JsapiHostActions, JsapiOutcome, JsapiRegistry } from '../jsapi/JsapiRegistry';

interface MinigameRound {
  gameRequestIds: Set<string>;
  requestId: string;
  input: GameplayMinigameSubmitInput;
}

interface MinigameReceipt {
  result: MinigameSubmitResult;
  close: boolean;
  reason: string;
}

export interface MinigameSettlement {
  result: GameplayAnswerResult;
  apply: (stayInGame: boolean) => void;
}

function hostState(level: GameplayLevel, serverTime: string): MinigameHostState {
  const deadline = Date.parse(level.cooldownUntil);
  return { wrongCount: level.wrongCount, locked: level.locked, serverTime,
    cooldownUntil: Number.isFinite(deadline) ? new Date(deadline).toISOString() : null };
}

/** 当前题目的票据、命令重试和回执独立于 Web 页面重载。 */
@ObservedV2
export class GameplayMinigameSession {
  @Trace status: 'loading' | 'ready' | 'failed' = 'loading';
  @Trace confirming: boolean = false;
  @Trace customExit: boolean = false;
  readonly cancellation: ReadCancellation = new ReadCancellation();
  readonly mode: GameplayMinigameMode;
  readonly levelId: string;
  readonly config: GameplayMinigameConfig;
  private readonly hasPenalty: boolean;
  private readonly requestIdentity: () => string;
  private readonly submitAnswer: (input: GameplayMinigameSubmitInput, requestId: string) => Promise<MinigameSettlement>;
  private readonly retryable: (failure: GameFailure) => boolean;
  private readonly onClose: () => void;
  private readonly jsapiRegistry: JsapiRegistry;
  private readonly receipts: Map<string, MinigameReceipt> = new Map();
  private token: string | null;
  private state: MinigameHostState;
  private offset: number;
  private round: MinigameRound | null = null;
  private send: (message: string) => void = () => {};
  private release: () => void = () => {};
  private inGameCooldown: boolean = false;
  private pending: boolean = false;
  private closed: boolean = false;
  private cooldownTimer: number = -1;
  private closeTimer: number = -1;
  private readonly jsapiActions: JsapiHostActions = {
    isReady: (): boolean => this.status === 'ready',
    isClosing: (): boolean => this.closed || this.closeTimer !== -1,
    // 复用结算的退场等待时间，为复玩端口留出接收回包的时间。
    requestConfirmedExit: (): JsapiOutcome => this.confirmExitOr(() => this.closeSoon())
  };

  constructor(mode: GameplayMinigameMode, level: GameplayLevel, config: GameplayMinigameConfig,
    token: string | null, serverTime: string, requestIdentity: () => string,
    submitAnswer: (input: GameplayMinigameSubmitInput, requestId: string) => Promise<MinigameSettlement>,
    retryable: (failure: GameFailure) => boolean, onClose: () => void,
    jsapiRegistry: JsapiRegistry = createDefaultMinigameJsapiRegistry()) {
    this.mode = mode;
    this.levelId = level.id;
    this.hasPenalty = level.hasPenalty;
    this.config = config;
    this.token = token;
    this.state = hostState(level, serverTime);
    this.offset = computeServerTimeOffsetMs(serverTime);
    this.requestIdentity = requestIdentity;
    this.submitAnswer = submitAnswer;
    this.retryable = retryable;
    this.onClose = onClose;
    this.jsapiRegistry = jsapiRegistry;
  }

  attach(send: (message: string) => void, release: () => void): void {
    if (this.closed) { release(); return; }
    this.send = send;
    this.release = release;
  }

  initialMessage(id: string, context: MinigameContext): string {
    return encodeHostInitMessage(id, this.mode, this.config, this.hasPenalty, context, this.currentState(),
      this.jsapiRegistry.manifest());
  }

  updateContext(context: MinigameContext): void {
    if (this.status === 'ready' && !this.closed) { this.send(encodeHostContextUpdateMessage(context)); }
  }

  synchronize(level: GameplayLevel, serverTime: string): void {
    const was = this.currentState();
    this.state = hostState(level, serverTime);
    this.offset = computeServerTimeOffsetMs(serverTime);
    const current = this.currentState();
    if (this.status === 'ready' && !this.closed &&
      (was.wrongCount !== current.wrongCount || was.locked !== current.locked ||
        was.cooldownUntil !== current.cooldownUntil)) {
      this.send(encodeHostStateUpdateMessage(current));
    }
    this.scheduleCooldown();
  }

  receive(message: MinigameGameMessage): void {
    if (this.closed || this.status === 'failed') { return; }
    if (message.jsapi !== null) {
      const response = this.jsapiRegistry.dispatch(message.jsapi, this.jsapiActions);
      this.send(encodeHostJsapiResponseMessage(response));
      return;
    }
    if (this.status === 'loading') {
      if (message.capabilities === null) { return; }
      this.inGameCooldown = message.capabilities.inGameCooldown;
      this.customExit = message.capabilities.customExit;
      this.status = 'ready';
      this.scheduleCooldown();
      return;
    }
    if (message.submit !== null) {
      void this.submit(message.requestId, message.submit);
    } else if (message.type === 'game:exit') {
      if (this.closeTimer === -1) { this.close(); }
    } else if (message.eventName === EXIT_REQUEST_EVENT && this.closeTimer === -1) {
      this.requestConfirmedExit();
    }
  }

  fail(): void {
    if (this.closed || this.closeTimer !== -1) { return; }
    this.customExit = false;
    this.confirming = false;
    this.status = 'failed';
    this.disconnect();
  }

  retryLoad(): void {
    if (!this.closed && this.status === 'failed') {
      this.customExit = false;
      this.status = 'loading';
    }
  }

  requestExit(): boolean {
    if (this.closed || this.closeTimer !== -1) { return true; }
    if (this.confirming) { this.confirming = false; } else { this.requestConfirmedExit(); }
    return true;
  }

  requestConfirmedExit(): JsapiOutcome {
    return this.confirmExitOr(() => this.close());
  }

  close(): void {
    if (this.closed) { return; }
    this.closed = true;
    this.customExit = false;
    this.confirming = false;
    this.cancellation.cancel();
    clearTimeout(this.closeTimer);
    this.disconnect();
    this.round = null;
    this.token = null;
    this.receipts.clear();
    this.onClose();
  }

  private confirmExitOr(close: () => void): JsapiOutcome {
    if (this.closed || this.closeTimer !== -1) { return 'closed'; }
    if (this.mode === 'replay' || this.status !== 'ready') {
      close();
      return 'closed';
    }
    this.confirming = true;
    return 'confirm_shown';
  }

  private disconnect(): void {
    clearTimeout(this.cooldownTimer);
    this.send = () => {};
    const release = this.release;
    this.release = () => {};
    release();
  }

  private currentState(): MinigameHostState {
    const now = Date.now();
    const cooling = computeRemainingCooldownMs(this.state.cooldownUntil, this.offset, now) > 0;
    return { wrongCount: this.state.wrongCount, locked: this.state.locked,
      cooldownUntil: cooling ? this.state.cooldownUntil : null, serverTime: new Date(now + this.offset).toISOString() };
  }

  private scheduleCooldown(): void {
    clearTimeout(this.cooldownTimer);
    if (this.closed || this.status !== 'ready' || this.state.cooldownUntil === null) { return; }
    const remaining = computeRemainingCooldownMs(this.state.cooldownUntil, this.offset);
    if (remaining > 0) {
      this.cooldownTimer = setTimeout(() => this.scheduleCooldown(), Math.min(remaining, 2147483647));
    } else {
      this.state = this.currentState();
      this.send(encodeHostStateUpdateMessage(this.state));
    }
  }

  private reply(id: string, receipt: MinigameReceipt): void {
    this.receipts.set(id, receipt);
    this.send(encodeHostSubmitSuccessMessage(id, this.currentState(), receipt.result, receipt.close, receipt.reason));
  }

  private closeSoon(settlement?: MinigameSettlement): void {
    this.closeTimer = setTimeout(() => {
      this.close();
      settlement?.apply(false);
    }, 120);
  }

  private async submit(id: string, payload: GameplayMinigamePayload): Promise<void> {
    const cached = this.receipts.get(id);
    if (cached !== undefined) { this.reply(id, cached); return; }
    if (this.closeTimer !== -1) { return; }
    if (this.mode === 'replay') {
      const close = payload.outcome === 'passed';
      this.reply(id, { result: 'already_completed', close, reason: '' });
      if (close) { this.closeSoon(); }
      return;
    }
    const state = this.currentState();
    if (state.locked || state.cooldownUntil !== null) {
      this.reply(id, { result: 'rejected', close: false, reason: state.locked ? 'LOCKED' : 'COOLING_DOWN' });
      return;
    }
    if (this.pending || this.token === null) {
      this.send(this.pending ? encodeHostSubmitErrorMessage(id, 'SUBMIT_PENDING', '正在确认本轮挑战结果。') :
        encodeHostSubmitErrorMessage(id, 'ATTEMPT_UNAVAILABLE', '挑战票据不可用，请重新开始。'));
      return;
    }
    if (this.round === null) {
      const input: GameplayMinigameSubmitInput = {
        attemptToken: this.token, outcome: payload.outcome, score: payload.score, answer: payload.answer,
        summary: payload.summary, durationMs: payload.durationMs, stats: payload.stats
      };
      this.round = { gameRequestIds: new Set<string>(), requestId: this.requestIdentity(), input };
    }
    const round = this.round;
    round.gameRequestIds.add(id);
    this.pending = true;
    try {
      const settled = await this.submitAnswer(round.input, round.requestId);
      if (this.closed) { return; }
      this.round = null;
      this.token = settled.result.nextAttemptToken || null;
      const snapshot = settled.result.assignment;
      const level = snapshot.levels.find((item: GameplayLevel) => item.id === this.levelId);
      if (level !== undefined) {
        this.state = hostState(level, snapshot.detail.serverTime);
        this.offset = computeServerTimeOffsetMs(snapshot.detail.serverTime);
      }
      const current = this.currentState();
      const result = settled.result.result as MinigameSubmitResult;
      const close = result !== 'incorrect' || snapshot.detail.status !== 'active' || current.locked ||
        (current.cooldownUntil !== null && !this.inGameCooldown) || this.token === null;
      const receipt: MinigameReceipt = { result, close, reason: settled.result.rejectedReason };
      round.gameRequestIds.forEach((gameId: string) => this.receipts.set(gameId, receipt));
      this.reply(id, receipt);
      if (close) {
        this.closeSoon(settled);
      } else {
        settled.apply(true);
        this.send(encodeHostStateUpdateMessage(current));
        this.scheduleCooldown();
      }
    } catch (error) {
      if (this.closed) { return; }
      const failure = error instanceof GameFailure ? error : new GameFailure('REQUEST_FAILED', '提交失败，请稍后重试。');
      this.send(encodeHostSubmitErrorMessage(id, failure.code, failure.message));
      if (!this.retryable(failure)) {
        this.round = null;
        if (failure.status === 409 || failure.status === 403 || failure.status === 404 || failure.status === 410) {
          this.closeSoon();
        }
      }
    } finally {
      this.pending = false;
    }
  }
}
