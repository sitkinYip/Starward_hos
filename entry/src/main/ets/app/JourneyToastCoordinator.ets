const JOURNEY_TOAST_DELAY_MS: number = 320;

export interface JourneyToastEffects {
  playerId: () => string;
  sessionReady: () => boolean;
  avatarCovered: () => boolean;
  show: (message: string, openInbox: () => void) => void;
  dismiss: () => void;
  openInbox: () => void;
}

export interface JourneyToastTimer {
  schedule(callback: () => void, delay: number): number;
  cancel(id: number): void;
}

class SystemJourneyToastTimer implements JourneyToastTimer {
  schedule(callback: () => void, delay: number): number { return setTimeout(callback, delay); }

  cancel(id: number): void { clearTimeout(id); }
}

export class JourneyToastCoordinator {
  private timerId: number = -1;
  private revision: number = 0;
  private readonly effects: JourneyToastEffects;
  private readonly timer: JourneyToastTimer;

  constructor(effects: JourneyToastEffects, timer: JourneyToastTimer = new SystemJourneyToastTimer()) {
    this.effects = effects;
    this.timer = timer;
  }

  notifyArrived(count: number, visible: boolean): void {
    if (count > 0 && visible) { this.show(`收到 ${count} 封新来信`); }
  }

  notifyAllRead(revision: number, unreadCount: number, assignmentActive: boolean): void {
    if (revision > 0 && unreadCount === 0 && assignmentActive) {
      this.show('已阅读的来信可在「来信」中查看。');
    }
  }

  clear(): void {
    this.revision++;
    if (this.timerId !== -1) { this.timer.cancel(this.timerId); }
    this.timerId = -1;
    this.effects.dismiss();
  }

  private show(message: string): void {
    this.clear();
    const owner: string = this.effects.playerId();
    const revision: number = this.revision;
    const current = (): boolean =>
      revision === this.revision && this.effects.sessionReady() && this.effects.playerId() === owner;
    this.timerId = this.timer.schedule(() => {
      // 迟到的旧定时器不能清掉新提示的定时器。
      if (revision !== this.revision) { return; }
      this.timerId = -1;
      if (!current() || this.effects.avatarCovered()) { return; }
      this.effects.show(message, () => { if (current()) { this.effects.openInbox(); } });
    }, JOURNEY_TOAST_DELAY_MS);
  }
}
