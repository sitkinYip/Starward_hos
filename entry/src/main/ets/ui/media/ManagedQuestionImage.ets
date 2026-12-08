import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppEnvironment } from '../../platform/AppEnvironment';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { QuestionImageFailure, QuestionImageLoader, QuestionImageResult } from '../../platform/media/QuestionImageLoader';

export type ManagedImageState = 'idle' | 'loading' | 'ready' | 'failed';

export interface ManagedImageRequest {
  source: string;
  cache: QuestionImageCache;
  isCurrent: () => boolean;
  requireActive?: boolean;
  isActive?: () => boolean;
}

export interface ManagedImageLoader {
  load(source: string): Promise<QuestionImageResult>;
  cancel(): void;
}

export type ManagedImageRecord = (state: ManagedImageState, httpStatus: number,
  value: QuestionImageResult | undefined, cacheHit: boolean) => void;

/** 管理一份显示引用，缓存持有自己的引用。 */
@ObservedV2
export class ManagedQuestionImage {
  @Trace value: QuestionImageResult | undefined = undefined;
  @Trace state: ManagedImageState = 'idle';
  @Trace loadedFromNetwork: boolean = false;
  private generation: number = 0;
  private mounted: boolean = false;
  private readonly loader: ManagedImageLoader;
  private readonly record?: ManagedImageRecord;

  constructor(loader: ManagedImageLoader = new QuestionImageLoader(), record?: ManagedImageRecord) {
    this.loader = loader;
    this.record = record;
  }

  mount(): void { this.mounted = true; }

  unmount(): void {
    this.mounted = false;
    this.clear();
  }

  cancel(): void {
    this.generation++;
    this.loader.cancel();
    if (this.state === 'loading') { this.state = 'idle'; }
  }

  clear(): void {
    this.cancel();
    const previous: QuestionImageResult | undefined = this.value;
    this.value = undefined;
    this.state = 'idle';
    this.loadedFromNetwork = false;
    void previous?.release();
  }

  async load(request: ManagedImageRequest): Promise<void> {
    this.clear();
    const generation: number = this.generation;
    if (!this.mounted || request.source.length === 0 || !request.isCurrent()) { return; }
    // 相邻题可回显缓存，只有激活态发起下载。
    const cached: QuestionImageResult | undefined = request.cache.acquire(request.source);
    if (cached !== undefined) {
      this.value = cached;
      this.state = 'ready';
      this.record?.('ready', 0, cached, true);
      return;
    }
    if (!this.canRequest(request)) { return; }

    const cacheVersion: number = request.cache.version();
    this.state = 'loading';
    this.record?.('loading', 0, undefined, false);
    let loaded: QuestionImageResult | undefined;
    try {
      loaded = await this.loader.load(request.source);
      if (!this.accepts(request, generation, cacheVersion)) {
        if (generation === this.generation) { this.state = 'idle'; }
        return;
      }
      request.cache.remember(request.source, loaded, cacheVersion);
      this.loadedFromNetwork = true;
      this.value = loaded;
      loaded = undefined;
      this.state = 'ready';
    } catch (error) {
      if (generation !== this.generation) { return; }
      if (!this.accepts(request, generation, cacheVersion) || (error instanceof QuestionImageFailure && error.cancelled)) {
        this.state = 'idle';
        return;
      }
      this.state = 'failed';
      this.record?.('failed', error instanceof QuestionImageFailure ? error.httpStatus : 0, undefined, false);
      return;
    } finally {
      if (loaded !== undefined) { await loaded.release(); }
    }
    this.record?.('ready', 200, this.value, false);
  }

  private canRequest(request: ManagedImageRequest): boolean {
    return request.requireActive !== true || request.isActive?.() === true;
  }

  private accepts(request: ManagedImageRequest, generation: number, cacheVersion: number): boolean {
    return this.mounted && generation === this.generation && request.isCurrent() && this.canRequest(request) &&
      request.cache.version() === cacheVersion;
  }
}

export function recordQuestionImage(slot: string, state: ManagedImageState, httpStatus: number,
  value: QuestionImageResult | undefined, cacheHit: boolean): void {
  if (AppEnvironment.endpoint.length === 0 || !AppEnvironment.probeTls) { return; }
  hilog.info(0x0000, 'StarwardQuestionImage', '%{public}s', JSON.stringify({
    slot, state, httpStatus, cacheHit,
    naturalWidthPx: value?.naturalWidthPx || 0, naturalHeightPx: value?.naturalHeightPx || 0,
    decodedWidthPx: value?.decodedWidthPx || 0, decodedHeightPx: value?.decodedHeightPx || 0
  }));
}
