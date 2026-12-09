import lottie, { AnimationConfigWithData, AnimationItem } from '@ohos/lottie';
import { HomeLetterLottieLoader } from '../../platform/media/HomeLetterLottieLoader';

let animationSequence: number = 0;

@ComponentV2
export struct StarwardLottieView {
  @Require @Param source: string;
  @Require @Param current: () => boolean;
  @Param active: boolean = false;
  @Param loop: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event frameReady: () => void = () => {};
  @Event failed: () => void = () => {};
  @Local private rendered: boolean = false;
  private readonly canvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private readonly loader: HomeLetterLottieLoader = new HomeLetterLottieLoader();
  private name: string = '';
  private item: AnimationItem | undefined;
  private canvasReady: boolean = false;
  private loading: boolean = false;
  private generation: number = 0;
  private startupTimer: number = -1;

  aboutToDisappear(): void {
    this.canvasReady = false;
    this.cancelLoad();
    this.destroy();
  }

  @Monitor('active', 'reducedMotion')
  private synchronize(): void {
    if (!this.canvasReady) { return; }
    if (!this.active || !this.current()) { this.cancelLoad(); }
    if (this.item !== undefined) {
      this.syncAnimation();
    } else if (this.active && this.current() && !this.loading) {
      void this.load();
    }
  }

  private async load(): Promise<void> {
    const generation: number = ++this.generation;
    this.loading = true;
    try {
      const data: Record<string, Object> = await this.loader.load(this.source);
      if (generation !== this.generation || !this.active || !this.current()) { return; }
      this.name = `starward-home-letter-${++animationSequence}`;
      const config: AnimationConfigWithData = { name: this.name, container: this.canvas, animationData: data,
        renderer: 'canvas', contentMode: 'Contain', autoplay: false, loop: this.loop, autoFontSize: false, autoSkip: false };
      const animation: AnimationItem = lottie.loadAnimation(config);
      this.item = animation;
      animation.addEventListener('error', () => this.fail(generation));
      animation.addEventListener('data_failed', () => this.fail(generation));
      animation.addEventListener('DOMLoaded', () => this.ready(generation));
      if (animation.isLoaded) { this.ready(generation); }
      else { this.startupTimer = setTimeout(() => this.fail(generation), 4000); }
    } catch {
      this.fail(generation);
    } finally {
      if (generation === this.generation) { this.loading = false; }
    }
  }

  private ready(generation: number): void {
    if (generation !== this.generation || !this.canvasReady || !this.current() || this.rendered) { return; }
    this.clearStartupTimer();
    this.rendered = true;
    this.syncAnimation();
    if (this.rendered) { this.frameReady(); }
  }

  private syncAnimation(): void {
    const animation: AnimationItem | undefined = this.item;
    if (animation === undefined || !this.rendered) { return; }
    try {
      if (this.reducedMotion) { animation.goToAndStop(0, true); }
      else if (this.active && this.current()) { animation.play(); }
      else { animation.pause(); }
    } catch {
      this.fail(this.generation);
    }
  }

  private cancelLoad(): void {
    if (!this.loading) { return; }
    this.generation++;
    this.loading = false;
    this.loader.cancel();
  }

  private clearStartupTimer(): void {
    if (this.startupTimer < 0) { return; }
    clearTimeout(this.startupTimer);
    this.startupTimer = -1;
  }

  private fail(generation: number): void {
    if (generation !== this.generation || !this.canvasReady || !this.current()) { return; }
    this.cancelLoad();
    this.generation++;
    this.destroy();
    this.failed();
  }

  private destroy(): void {
    this.clearStartupTimer();
    const name: string = this.name;
    this.name = '';
    this.item = undefined;
    this.rendered = false;
    if (name.length > 0) {
      try { lottie.destroy(name); } catch { /* 播放器可能在载入阶段已经销毁。 */ }
    }
  }

  build() {
    Canvas(this.canvas).id('home-letter-lottie').width('100%').height('100%').opacity(this.rendered ? 1 : 0)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      .onReady(() => { this.canvasReady = true; this.synchronize(); })
  }
}
