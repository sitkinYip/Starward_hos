import { GameRepository } from '../business/GameRepository';
import { GameplayLevel, GameplayMinigameConfig, GameplayMinigameMode, GameplayMinigameStartResult,
  GameplayMinigameSubmitInput } from '../business/GameplayModels';
import { GameFailure } from '../business/Models';
import { ReadCancellation } from '../business/ReadCancellation';
import { GameplayMinigameSession, MinigameSettlement } from './GameplayMinigameSession';

interface StartIntent {
  assignmentId: string;
  levelId: string;
  requestId: string;
}

@ObservedV2
export class GameplayMinigameLaunch {
  @Trace session: GameplayMinigameSession | null = null;
  @Trace busy: boolean = false;
  @Trace error: string = '';
  private intent: StartIntent | null = null;
  private pending: ReadCancellation | null = null;

  async open(repository: GameRepository, assignmentId: string, level: GameplayLevel, config: GameplayMinigameConfig,
    mode: GameplayMinigameMode, serverTime: string, requestIdentity: () => string, isCurrent: () => boolean,
    submit: (input: GameplayMinigameSubmitInput, requestId: string) => Promise<MinigameSettlement>,
    retryable: (failure: GameFailure) => boolean, onFailure: (failure: GameFailure) => void): Promise<void> {
    if (this.busy || this.session !== null) { return; }
    this.error = '';
    if (mode === 'replay') {
      this.begin(mode, level, config, null, serverTime, requestIdentity, submit, retryable);
      return;
    }
    if (this.intent?.assignmentId !== assignmentId || this.intent?.levelId !== level.id) {
      this.intent = { assignmentId, levelId: level.id, requestId: requestIdentity() };
    }
    const cancellation = new ReadCancellation();
    this.pending = cancellation;
    this.busy = true;
    try {
      const start: GameplayMinigameStartResult = await repository.startMinigameAttempt(assignmentId, level.id,
        this.intent.requestId, cancellation);
      if (cancellation.cancelled || !isCurrent()) { return; }
      if (start.mode !== mode) {
        throw new GameFailure('ALREADY_COMPLETED', '当前题目已完成，正在同步进度。', 409);
      }
      if (start.attemptToken === null || start.expiresAt === null ||
        Date.parse(start.expiresAt) <= Date.parse(start.serverTime)) {
        throw new GameFailure('INVALID_ATTEMPT', '挑战票据已失效，请重新开始。', 409);
      }
      this.intent = null;
      this.begin(mode, level, config, start.attemptToken, start.serverTime, requestIdentity, submit, retryable);
    } catch (error) {
      if (cancellation.cancelled || !isCurrent()) { return; }
      const failure = error instanceof GameFailure ? error : new GameFailure('REQUEST_FAILED', '小游戏启动失败，请重试。');
      this.error = failure.message;
      if (!retryable(failure)) { this.intent = null; }
      onFailure(failure);
    } finally {
      if (this.pending === cancellation) {
        this.pending = null;
        this.busy = false;
      }
    }
  }

  reset(): void {
    this.pending?.cancel();
    this.pending = null;
    this.busy = false;
    this.intent = null;
    this.error = '';
    this.session?.close();
  }

  private begin(mode: GameplayMinigameMode, level: GameplayLevel, config: GameplayMinigameConfig,
    token: string | null, serverTime: string, requestIdentity: () => string,
    submit: (input: GameplayMinigameSubmitInput, requestId: string) => Promise<MinigameSettlement>,
    retryable: (failure: GameFailure) => boolean): void {
    this.session = new GameplayMinigameSession(mode, level, config, token, serverTime, requestIdentity, submit,
      retryable, () => { this.session = null; });
  }
}
