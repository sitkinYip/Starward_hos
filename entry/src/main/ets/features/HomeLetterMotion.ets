import { HomeLetter, isPureHomeLetterLottie } from '../business/HomeLetter';
import { HomeLetterLottieCache } from '../platform/media/HomeLetterLottieCache';
import { hasSafeHomeLetterLottiePath, HomeLetterLottieAsset } from '../platform/media/HomeLetterLottieLoader';

const SILENT_WINDOW_MS: number = 2500;

export function letterMotionSource(letter: HomeLetter): string {
  return letter.heroType === 'lottie' && hasSafeHomeLetterLottiePath(letter.heroUrl) ? letter.heroUrl : '';
}

/** 一次展示拥有独立的首帧、海报和关闭权限，缓存只共享动效原始数据。 */
@ObservedV2
export class HomeLetterMotion {
  @Trace asset: HomeLetterLottieAsset | undefined = undefined;
  @Trace state: 'idle' | 'loading' | 'ready' | 'failed' = 'idle';
  @Trace delayed: boolean = false;
  @Trace hasPoster: boolean = false;
  readonly source: string;
  readonly letterId: string;
  private disposed: boolean = false;
  private cancelWindow?: () => void;

  constructor(letter?: HomeLetter) {
    this.letterId = letter?.id ?? '';
    this.source = letter ? letterMotionSource(letter) : '';
    if (letter?.heroType === 'lottie') { this.state = this.source ? 'loading' : 'failed'; }
  }

  prepare(cache: HomeLetterLottieCache, visible: boolean, reveal: () => void): void {
    if (this.state !== 'loading') { reveal(); return; }
    this.asset = cache.cached(this.source);
    this.delayed = visible && this.asset === undefined;
    if (!this.delayed) {
      const timer: number = cache.timer.schedule(() => {
        this.cancelWindow = undefined;
        if (this.disposed || this.state !== 'loading') { return; }
        this.delayed = true;
        if (this.asset === undefined) { reveal(); }
      }, SILENT_WINDOW_MS);
      this.cancelWindow = () => { this.cancelWindow = undefined; cache.timer.cancel(timer); };
    }
    if (this.asset !== undefined) { reveal(); return; }
    cache.prepare(this.source).then((asset: HomeLetterLottieAsset | undefined) => {
      if (this.disposed) { return; }
      if (asset === undefined) { this.fail(); } else { this.asset = asset; }
      if (!this.delayed) { reveal(); }
    });
  }

  frameReady(): void {
    if (this.disposed || !this.asset || this.state !== 'loading') { return; }
    this.cancelWindow?.();
    this.state = 'ready';
  }

  fail(): void {
    if (this.disposed) { return; }
    this.cancelWindow?.();
    this.state = 'failed';
    this.asset = undefined;
  }

  showsRing(): boolean { return this.delayed && this.state === 'loading' && !this.hasPoster; }

  closeLabel(letter: HomeLetter): string {
    return !letter.dismissible && this.state === 'loading' ? '跳过等待，关闭首页信' : '关闭首页信';
  }

  canSkip(letter: HomeLetter): boolean {
    return !this.disposed && !letter.dismissible && letter.id === this.letterId && (this.state === 'loading' ||
      (this.state === 'failed' && isPureHomeLetterLottie(letter) && !this.hasPoster));
  }

  dispose(): void {
    this.disposed = true;
    this.cancelWindow?.();
  }
}
