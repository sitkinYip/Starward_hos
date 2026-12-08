const HANDOFF_TIMEOUT_MS: number = 8000;

export interface ExternalLinkHandoffRequest {
  readingOwner: Object | null;
  isCurrent: () => boolean;
  isForeground: () => boolean;
  open: () => Promise<boolean>;
  onTimeout?: () => void;
}

export interface ExternalLinkHandoffOutcome {
  keepHandoff: boolean;
  keepReading: boolean;
  failed: boolean;
}

export interface ExternalLinkHandoffTimer {
  schedule(callback: () => void, delay: number): number;
  cancel(id: number): void;
}

class SystemHandoffTimer implements ExternalLinkHandoffTimer {
  schedule(callback: () => void, delay: number): number { return setTimeout(callback, delay); }

  cancel(id: number): void { clearTimeout(id); }
}

class ExternalLinkAttempt {
  readonly request: ExternalLinkHandoffRequest;
  timeout: number = -1;
  backgrounded: boolean = false;
  failed: boolean = false;

  constructor(request: ExternalLinkHandoffRequest) { this.request = request; }
}

/** 管理一次外链交接的计时及前后台状态。 */
export class ExternalLinkHandoff {
  private attempt: ExternalLinkAttempt | null = null;
  private readonly onCleared: () => void;
  private readonly onFailure: () => void;
  private readonly timer: ExternalLinkHandoffTimer;

  constructor(onCleared: () => void, onFailure: () => void,
    timer: ExternalLinkHandoffTimer = new SystemHandoffTimer()) {
    this.onCleared = onCleared;
    this.onFailure = onFailure;
    this.timer = timer;
  }

  get suspended(): boolean { return this.attempt?.backgrounded ?? false; }

  ownsReading(owner: Object): boolean { return this.attempt?.request.readingOwner === owner; }

  async start(request: ExternalLinkHandoffRequest): Promise<void> {
    if (this.attempt !== null || !request.isForeground() || !request.isCurrent()) { return; }
    const attempt: ExternalLinkAttempt = new ExternalLinkAttempt(request);
    this.attempt = attempt;
    let opened: boolean;
    try {
      opened = await request.open();
    } catch {
      if (!this.isCurrentAttempt(attempt)) { return; }
      if (!request.isForeground()) {
        attempt.failed = true;
      } else {
        this.clear();
        if (request.isCurrent()) { this.onFailure(); }
      }
      return;
    }
    if (!this.isCurrentAttempt(attempt) || !request.isForeground()) { return; }
    if (!opened) {
      this.clear();
      return;
    }
    // 系统确认打开且窗口仍在前台时才开始计时。
    attempt.timeout = this.timer.schedule(() => {
      attempt.timeout = -1;
      if (!this.isCurrentAttempt(attempt) || attempt.backgrounded || !request.isForeground()) { return; }
      this.clear();
      request.onTimeout?.();
    }, HANDOFF_TIMEOUT_MS);
  }

  suspendForBackground(): ExternalLinkHandoffOutcome {
    const attempt: ExternalLinkAttempt | null = this.currentAttempt();
    if (attempt !== null) {
      attempt.backgrounded = true;
      this.stopTimer(attempt);
    }
    return this.outcome(attempt);
  }

  resumeForeground(): ExternalLinkHandoffOutcome {
    const outcome: ExternalLinkHandoffOutcome = this.outcome(this.currentAttempt());
    this.clear();
    return outcome;
  }

  validateOwner(): void { this.currentAttempt(); }

  clear(): void {
    const attempt: ExternalLinkAttempt | null = this.attempt;
    if (attempt === null) { return; }
    this.attempt = null;
    this.stopTimer(attempt);
    this.onCleared();
  }

  private currentAttempt(): ExternalLinkAttempt | null {
    const attempt: ExternalLinkAttempt | null = this.attempt;
    if (attempt !== null && !attempt.request.isCurrent()) {
      this.clear();
      return null;
    }
    return attempt;
  }

  private isCurrentAttempt(attempt: ExternalLinkAttempt): boolean {
    return this.attempt === attempt && this.currentAttempt() === attempt;
  }

  private stopTimer(attempt: ExternalLinkAttempt): void {
    if (attempt.timeout < 0) { return; }
    this.timer.cancel(attempt.timeout);
    attempt.timeout = -1;
  }

  private outcome(attempt: ExternalLinkAttempt | null): ExternalLinkHandoffOutcome {
    return {
      keepHandoff: attempt !== null,
      keepReading: attempt !== null && attempt.request.readingOwner !== null,
      failed: attempt?.failed ?? false
    };
  }
}
