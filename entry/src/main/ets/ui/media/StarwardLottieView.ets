import lottie, { AnimationConfigWithData, AnimationItem } from '@ohos/lottie';
import { HOME_LETTER_LOTTIE_TIMEOUT_MS, HomeLetterLottieAsset } from '../../platform/media/HomeLetterLottieLoader';

let animationSequence: number = 0;

@ComponentV2
export struct StarwardLottieView {
  @Require @Param asset: HomeLetterLottieAsset;
  @Require @Param current: () => boolean;
  @Param active: boolean = false;
  @Param loop: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param fadeIn: boolean = false;
  @Event frameReady: () => void = () => {};
  @Event failed: () => void = () => {};
  @Local private rendered: boolean = false;
  private readonly canvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private name: string = '';
  private item: AnimationItem | undefined;
  private canvasReady: boolean = false;
  private generation: number = 0;
  private startupTimer: number = -1;

  aboutToDisappear(): void {
    this.canvasReady = false;
    this.generation++;
    this.destroy();
  }

  @Monitor('active', 'reducedMotion')
  private synchronize(): void {
    if (!this.canvasReady) { return; }
    if (this.item !== undefined) {
      this.syncAnimation();
    } else if (this.active && this.current()) {
      this.load();
    }
  }

  private load(): void {
    const generation: number = ++this.generation;
    try {
      const data: Record<string, Object> = this.asset.takeData();
      this.startupTimer = setTimeout(() => this.fail(generation), HOME_LETTER_LOTTIE_TIMEOUT_MS);
      this.name = `starward-home-letter-${++animationSequence}`;
      const config: AnimationConfigWithData = { name: this.name, container: this.canvas, animationData: data,
        renderer: 'canvas', contentMode: 'Contain', autoplay: false, loop: this.loop, autoFontSize: false, autoSkip: false };
      const animation: AnimationItem = lottie.loadAnimation(config);
      this.item = animation;
      animation.addEventListener('error', () => this.fail(generation));
      animation.addEventListener('data_failed', () => this.fail(generation));
      animation.addEventListener('DOMLoaded', () => this.ready(generation));
      if (animation.isLoaded) { this.ready(generation); }
    } catch {
      this.fail(generation);
    }
  }

  private ready(generation: number): void {
    if (generation !== this.generation || !this.canvasReady || !this.current() || this.rendered) { return; }
    this.clearStartupTimer();
    try { this.item?.goToAndStop(0, true); } catch { this.fail(generation); return; }
    this.rendered = true;
    this.syncAnimation();
    if (this.rendered) { this.frameReady(); }
  }

  private resize(): void {
    if (!this.canvasReady || this.item === undefined || !this.current()) { return; }
    try { this.item.resize(); } catch { this.fail(this.generation); }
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

  private clearStartupTimer(): void {
    if (this.startupTimer < 0) { return; }
    clearTimeout(this.startupTimer);
    this.startupTimer = -1;
  }

  private fail(generation: number): void {
    if (generation !== this.generation || !this.canvasReady || !this.current()) { return; }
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
    Canvas(this.canvas).id('home-letter-lottie').width('100%').height('100%')
      .opacity(this.rendered || !this.fadeIn ? 1 : 0)
      .animation({ duration: this.fadeIn && !this.reducedMotion ? 220 : 0, curve: Curve.EaseOut })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      .onReady(() => { this.canvasReady = true; this.resize(); this.synchronize(); })
      .onSizeChange(() => this.resize())
  }
}
