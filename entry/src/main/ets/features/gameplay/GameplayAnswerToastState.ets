export type GameplayAnswerToastCause = 'validation' | 'rejection';

export interface GameplayAnswerToastMessage {
  readonly id: number;
  readonly message: string;
  readonly duration: number;
  readonly expiresAt: number;
}

export interface GameplayAnswerToastClock {
  now: () => number;
  schedule: (callback: () => void, duration: number) => number;
  cancel: (timer: number) => void;
}

const ANSWER_TOAST_CLOCK: GameplayAnswerToastClock = {
  now: () => Date.now(),
  schedule: (callback: () => void, duration: number) => setTimeout(callback, duration),
  cancel: (timer: number) => clearTimeout(timer)
};

@ObservedV2
export class GameplayAnswerToastState {
  @Trace current: GameplayAnswerToastMessage | null = null;
  private sequence: number = 0;
  private timer: number = -1;
  private readonly clock: GameplayAnswerToastClock;

  constructor(clock: GameplayAnswerToastClock = ANSWER_TOAST_CLOCK) { this.clock = clock; }

  show(message: string, cause: GameplayAnswerToastCause): void {
    this.clear();
    const duration: number = cause === 'validation' ? 3000 : 4200;
    const id: number = ++this.sequence;
    this.current = { id, message, duration, expiresAt: this.clock.now() + duration };
    this.timer = this.clock.schedule(() => this.dismiss(id), duration);
  }

  dismiss(id: number): void {
    if (this.current?.id === id) { this.clear(); }
  }

  clear(): void {
    if (this.timer !== -1) {
      this.clock.cancel(this.timer);
      this.timer = -1;
    }
    this.current = null;
  }
}
