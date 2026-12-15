import { HOME_LETTER_LOTTIE_TIMEOUT_MS, HomeLetterLottieAsset, HomeLetterLottieLoader,
  HomeLetterLottieRequest } from './HomeLetterLottieLoader';

const MAX_ENTRIES: number = 3;

export interface HomeLetterTimer {
  schedule: (callback: () => void, delay: number) => number;
  cancel: (id: number) => void;
}

const systemTimer: HomeLetterTimer = {
  schedule: (callback: () => void, delay: number): number => setTimeout(callback, delay),
  cancel: (id: number): void => clearTimeout(id)
};

class AnimationDownload {
  readonly ready: Promise<HomeLetterLottieAsset | undefined>;
  asset?: HomeLetterLottieAsset;
  private finish?: (asset?: HomeLetterLottieAsset) => void;

  constructor(source: string, loader: HomeLetterLottieRequest, timer: HomeLetterTimer) {
    this.ready = new Promise<HomeLetterLottieAsset | undefined>((resolve) => {
      const deadline: number = timer.schedule(() => this.cancel(), HOME_LETTER_LOTTIE_TIMEOUT_MS);
      this.finish = (asset?: HomeLetterLottieAsset): void => {
        this.finish = undefined;
        this.asset = asset;
        timer.cancel(deadline);
        // destroy 不保证底层 Promise 在取消时立即结束，先独立结清所有等待者。
        resolve(asset);
        if (asset === undefined) { loader.cancel(); }
      };
      loader.load(source).then((asset: HomeLetterLottieAsset) => this.finish?.(asset), () => this.cancel());
    });
  }

  cancel(): void { this.finish?.(); }
}

/** 每个首页信队列独占。预热和展示共享同一份在途请求，切换账号时整体清空。 */
export class HomeLetterLottieCache {
  readonly timer: HomeLetterTimer;
  private readonly create: () => HomeLetterLottieRequest;
  private readonly entries: Map<string, AnimationDownload> = new Map();

  constructor(create: () => HomeLetterLottieRequest = () => new HomeLetterLottieLoader(),
    timer: HomeLetterTimer = systemTimer) {
    this.create = create;
    this.timer = timer;
  }

  cached(source: string): HomeLetterLottieAsset | undefined { return this.entries.get(source)?.asset; }

  prepare(source: string): Promise<HomeLetterLottieAsset | undefined> {
    const hit: AnimationDownload | undefined = this.entries.get(source);
    if (hit !== undefined) {
      this.entries.delete(source);
      this.entries.set(source, hit);
      return hit.ready;
    }
    if (this.entries.size >= MAX_ENTRIES) {
      const oldest: string = Array.from(this.entries.keys())[0];
      this.entries.get(oldest)?.cancel();
      this.entries.delete(oldest);
    }
    const entry: AnimationDownload = new AnimationDownload(source, this.create(), this.timer);
    this.entries.set(source, entry);
    return entry.ready;
  }

  cancelExcept(current: string = '', next: string = ''): void {
    this.entries.forEach((entry: AnimationDownload, source: string) => {
      // 同一轮预热失败也交给当前信处理，避免每次首页轮询都重试坏文件。离开后允许重新加载。
      if (entry.asset === undefined && source !== current && source !== next) {
        this.entries.delete(source);
        entry.cancel();
      }
    });
  }

  clear(): void {
    this.cancelExcept();
    this.entries.clear();
  }
}
