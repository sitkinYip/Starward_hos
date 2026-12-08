import { ReadCancellation } from '../../business/ReadCancellation';

const GAMEPLAY_POLL_INTERVAL_MS: number = 5000;

export class GameplayPoller {
  private active: boolean = false;
  private timer: number = -1;
  private read: ReadCancellation | null = null;
  private readonly canRead: () => boolean;
  private readonly readSnapshot: (read: ReadCancellation, isCurrent: () => boolean) => Promise<void>;

  constructor(canRead: () => boolean,
    readSnapshot: (read: ReadCancellation, isCurrent: () => boolean) => Promise<void>) {
    this.canRead = canRead;
    this.readSnapshot = readSnapshot;
  }

  setActive(active: boolean): void {
    this.active = active;
    if (active) { this.schedule(); } else { this.interrupt(); }
  }

  reset(): void { this.setActive(false); }

  interrupt(): void {
    if (this.timer !== -1) { clearTimeout(this.timer); this.timer = -1; }
    const read: ReadCancellation | null = this.read;
    this.read = null;
    read?.cancel();
  }

  schedule(): void {
    if (this.timer !== -1 || this.read !== null || !this.active || !this.canRead()) { return; }
    this.timer = setTimeout(() => {
      this.timer = -1;
      void this.poll();
    }, GAMEPLAY_POLL_INTERVAL_MS);
  }

  private async poll(): Promise<void> {
    if (!this.active || !this.canRead()) { return; }
    const read: ReadCancellation = new ReadCancellation();
    this.read = read;
    try {
      // 主动刷新或离场摘除读句柄，迟到的成功和失败都由发起方忽略。
      await this.readSnapshot(read, () => this.read === read);
    } finally {
      if (this.read === read) {
        this.read = null;
        this.schedule();
      }
    }
  }
}
