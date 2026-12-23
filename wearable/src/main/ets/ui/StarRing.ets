import { AnimatorResult } from '@kit.ArkUI';
import { WATCH_GOLD, WATCH_INK, WATCH_MUTED, RADAR_PERIOD, WAITING_PERIOD, paintWearMark } from './WearArtwork';

export const ICE = '#8DB4FF';
export const GOLD = WATCH_GOLD;
export const MINT = '#7CD4C0';
export const STRONG = WATCH_INK;
export const MUTED = WATCH_MUTED;

@ComponentV2
export struct StarRing {
  @Param diameter: number = 96;
  @Param tone: string = '';
  @Param icon: string = 'orbit';
  @Param awake: boolean = false;
  @Param motion: boolean = false;
  @Param radar: boolean = false;
  @Local private breath: number = 1;
  private readonly pen = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private animator?: AnimatorResult;

  private start(): void {
    this.stop();
    paintWearMark(this.pen, this.diameter, this.icon, this.tone, 0, this.awake);
    if (!this.motion) { return; }
    const ui = this.getUIContext();
    const animation = ui.createAnimator({
      duration: this.radar ? RADAR_PERIOD : WAITING_PERIOD, begin: 0, end: 1,
      iterations: -1, easing: 'linear', delay: 0, fill: 'none', direction: 'normal'
    });
    this.animator = animation;
    animation.onFrame = (phase: number) => {
      if (this.animator === animation && this.motion) {
        paintWearMark(this.pen, this.diameter, this.icon, this.tone, phase, this.awake);
      }
    };
    animation.setExpectedFrameRateRange({ min: 15, max: 30, expected: this.radar ? 30 : 15 });
    animation.play();
    if (!this.radar) {
      ui.animateTo({ duration: 2000, curve: Curve.EaseInOut, iterations: -1, playMode: PlayMode.Alternate },
        () => { this.breath = 0.65; });
    }
  }

  private stop(): void {
    const animation = this.animator;
    this.animator = undefined;
    animation?.cancel();
  }

  aboutToDisappear(): void { this.stop(); }

  build() {
    Canvas(this.pen).width(this.diameter).height(this.diameter).onReady(() => this.start())
      .opacity(this.breath).accessibilityLevel('no')
  }
}

@ComponentV2
export struct WatchHalo {
  @Param motion: boolean = false;
  @Param finale: boolean = false;
  @Param haloColor: string = GOLD;
  @Local private factor: number = 1;
  @Local private alpha: number = 0.8;

  private start(): void {
    if (!this.motion) { return; }
    if (this.finale) {
      this.getUIContext().animateTo({ duration: 2000, iterations: -1, playMode: PlayMode.Alternate,
        curve: Curve.EaseInOut }, () => { this.alpha = 0.32; });
    } else {
      this.factor = 0.4;
      this.getUIContext().animateTo({ duration: 1050, curve: Curve.EaseOut },
        () => { this.factor = 1; this.alpha = 0.28; });
    }
  }

  build() {
    Circle().width('95%').height('95%').fill(Color.Transparent).stroke(this.finale ? this.haloColor : ICE).strokeWidth(1)
      .opacity(this.alpha).scale({ x: this.factor, y: this.factor }).onAppear(() => this.start())
      .accessibilityLevel('no')
  }
}

@ComponentV2
export struct PulseRays {
  @Param motion: boolean = false;
  @Local private spread: number = 1;
  @Local private fade: number = 1;

  build() {
    Stack() {
      ForEach([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], (i: number) => {
        Column() {
          Line().startPoint([1, 0]).endPoint([1, i % 3 === 0 ? 19 : 9]).width(2).height(20)
            .strokeWidth(1).stroke(i % 3 === 0 ? GOLD : MINT)
        }.width(2).height('100%').rotate({ angle: i * 30 })
      }, (i: number) => i.toString())
    }.width('77%').height('77%').scale({ x: this.spread, y: this.spread }).opacity(this.fade)
      .onAppear(() => {
        if (!this.motion) { return; }
        this.spread = 0.56;
        this.getUIContext().animateTo({ duration: 1250, curve: Curve.EaseOut }, () => {
          this.spread = 1.1;
          this.fade = 0;
        });
      })
  }
}
