import { curves, PathShape, UIUtils } from '@kit.ArkUI';
import { STARWARD_BURST_CORE_PATH, STARWARD_BURST_RAY_ANGLES } from '../core/StarwardLighting';
import { animateCelebrationPulse, celebrationMotionMode, StarwardCelebrationArc, StarwardCelebrationDust,
  StarwardCelebrationShockwave } from './StarwardCelebrationLight';

const FINALE_RAYS: number[] = [0, 30, 60, 90, 120, 150, 180, 210, 240, 270, 300, 330];
const RESTING_RAYS: number[] = [0, 60, 120, 180, 240, 300];
const SPARK_ANGLES: number[] = [22, 62, 98, 142, 175, 213, 250, 289, 320, 350];

@ComponentV2
struct CompletionArtwork {
  @Require @Param stageSize: number;
  @Require @Param nodeId: string;
  @Require @Param count: number;
  @Require @Param finale: boolean;
  @Require @Param mode: number;
  @Local private entrance: number = 1;
  @Local private ripple: boolean = false;
  @Local private shimmer: boolean = false;
  @Local private shadowAngle: number = 45;
  @Local private rayDistance: number = 32;
  @Local private rayOpacity: number = 0;

  aboutToAppear(): void { if (this.mode === 2) { this.entrance = 0.58; } }

  private play(): void {
    const context = this.getUIContext();
    if (this.mode === 2) {
      context.animateTo({ duration: 850, curve: curves.springMotion(0.36, 0.52) },
        () => UIUtils.applySync(() => { this.entrance = 1; }));
      const impact = curves.cubicBezierCurve(0.16, 1, 0.3, 1);
      context.keyframeAnimateTo({ delay: 85, iterations: 1 }, [
        { duration: 130, curve: impact, event: () => UIUtils.applySync(() => {
          this.rayOpacity = 0.92;
          this.rayDistance = 57;
        }) },
        { duration: 620, curve: impact, event: () => UIUtils.applySync(() => {
          this.rayOpacity = 0;
          this.rayDistance = 121;
        }) }
      ]);
    }
    if (this.mode > 0) {
      animateCelebrationPulse(context, 2750, () => { this.ripple = true; });
      animateCelebrationPulse(context, 1760, () => { this.shimmer = true; }, -650);
      if (this.finale) {
        context.animateTo({ duration: 16000, iterations: -1, curve: Curve.Linear },
          () => UIUtils.applySync(() => { this.shadowAngle = 405; }));
      }
    }
  }

  private vp(value: number): number { return value * this.stageSize / 268; }
  private pulse(lower: number, upper: number): number { return this.ripple ? upper : lower; }
  private starPath(): string {
    return STARWARD_BURST_CORE_PATH.replace(/\d+/g, (coordinate: string): string =>
      this.getUIContext().vp2px(Number(coordinate) * this.vp(116) / 120).toFixed(3));
  }

  @Builder
  private halo(width: number, height: number, gold: boolean) {
    Column().width(this.vp(width)).height(this.vp(height))
      .radialGradient({ center: ['50%', '50%'], radius: '56%', colors: [
        [gold ? $r('app.color.reward_glow') : $r('app.color.glow_accent_strong'), 0],
        [gold ? $r('app.color.reward_glow') : $r('app.color.glow_accent_soft'), 0.36],
        [Color.Transparent, 1]
      ] }).opacity(this.mode > 0 ? this.pulse(0.65, 1) : 0.82)
      .scale({ x: this.pulse(0.88, 1.18), y: this.pulse(0.88, 1.18) })
  }

  @Builder
  private slantedOrbit(width: number, height: number, angle: number, gold: boolean) {
    Stack() {
      Ellipse().width(this.vp(width)).height(this.vp(height)).fill(Color.Transparent).strokeWidth(8)
        .stroke(gold ? $r('app.color.reward_glow') : $r('app.color.glow_accent_soft')).blur(4)
      Ellipse().width(this.vp(width)).height(this.vp(height)).fill(Color.Transparent)
        .stroke(gold ? $r('app.color.reward') : $r('app.color.accent_strong')).strokeWidth(gold ? 2.2 : 1.4)
    }.width(this.vp(width)).height(this.vp(height))
      .opacity(gold ? 0.78 : 0.62)
      .rotate({ angle: angle + (this.mode > 0 ? this.pulse(-3.5, 3.5) * Math.sign(angle) : 0) })
      .scale({ x: this.entrance * this.pulse(0.98, 1.045), y: this.entrance * this.pulse(0.98, 1.045) })
  }

  @Builder
  private rays(angles: number[], resting: boolean) {
    ForEach(angles, (angle: number, index: number) => {
      Stack() {
        Column().width(this.vp(resting ? 38 : 30)).height(resting ? 1 : 2)
          .linearGradient({ direction: GradientDirection.Right,
            colors: [[this.finale && index % 2 === 0 ? $r('app.color.reward') : $r('app.color.accent_strong'), 0],
              [Color.Transparent, 1]] })
          .translate({ x: this.vp(resting ? 83 : this.rayDistance) })
      }.width(this.stageSize).height(this.stageSize).rotate({ angle })
    }, (angle: number) => angle.toString())
  }

  @Builder
  private twinkles() {
    ForEach(SPARK_ANGLES, (angle: number, index: number) => {
      Stack() {
        Circle().width(this.vp(index % 3 === 0 ? 4.5 : 2.7)).height(this.vp(index % 3 === 0 ? 4.5 : 2.7))
          .fill(index % 2 === 0 ? $r('app.color.reward') : $r('app.color.accent_strong'))
          .opacity(this.mode === 0 ? 0.48 : ((index % 2 === 0) === this.shimmer ? 0.96 : 0.32))
          .translate({ x: this.vp(103 + index % 3 * 9) })
      }.width(this.stageSize).height(this.stageSize).rotate({ angle })
    }, (angle: number) => angle.toString())
  }

  @Builder
  private flare(width: number, angle: number, bright: boolean) {
    Column().width(this.vp(width)).height(1.35)
      .linearGradient({ direction: GradientDirection.Right, colors: [[Color.Transparent, 0],
        [$r('app.color.reward_highlight'), 0.39], [$r('app.color.glass_highlight'), 0.5],
        [$r('app.color.reward_highlight'), 0.61], [Color.Transparent, 1]] })
      .rotate({ angle })
      .opacity(this.mode === 0 ? 0.55 : bright ? 1 : 0.48)
      .scale({ x: bright ? 1.10 : 0.84, y: bright ? 1.35 : 1 })
  }

  @Builder
  private finaleCore() {
    Stack() {
      Stack() {
        Shape() {
          Path().commands(STARWARD_BURST_CORE_PATH).fill($r('app.color.star_mid')).strokeWidth(0)
        }.width(this.vp(124)).height(this.vp(124)).viewPort({ x: 0, y: 0, width: '120px', height: '120px' })
      }.width(this.vp(124)).height(this.vp(124)).rotate({ angle: this.shadowAngle })
        .scale({ x: this.pulse(0.88, 1.12), y: this.pulse(0.88, 1.12) }).opacity(0.78)
      Shape() {
        Path().commands(STARWARD_BURST_CORE_PATH).fill($r('app.color.reward_glow')).strokeWidth(0)
      }.width(this.vp(158)).height(this.vp(158)).viewPort({ x: 0, y: 0, width: '120px', height: '120px' }).blur(11)
      Stack() {
        Column().width(this.vp(116)).height(this.vp(116))
          .radialGradient({ center: ['48%', '45%'], radius: '68%',
            colors: [[$r('app.color.celebration_gold_core'), 0], [$r('app.color.celebration_gold_core'), 0.22],
              [$r('app.color.reward'), 0.74], [$r('app.color.reward'), 1]] })
          .clipShape(new PathShape({ commands: this.starPath() }))
        Shape() {
          Path().commands(STARWARD_BURST_CORE_PATH).fill(Color.Transparent).stroke($r('app.color.reward')).strokeWidth(1)
        }.width(this.vp(116)).height(this.vp(116)).viewPort({ x: 0, y: 0, width: '120px', height: '120px' })
      }.width(this.vp(116)).height(this.vp(116))
      this.flare(138, 0, this.shimmer)
      this.flare(105, 90, !this.shimmer)
    }.id(this.nodeId + '-count').width(this.vp(116)).height(this.vp(116))
  }

  @Builder
  private combinationCore() {
    Stack() {
      Column().width(this.vp(138)).height(this.vp(138))
        .radialGradient({ center: ['50%', '50%'], radius: '50%',
          colors: [[$r('app.color.glow_accent_strong'), 0], [$r('app.color.glow_accent_soft'), 0.62],
            [Color.Transparent, 1]] })
      Text(this.count.toString()).id(this.nodeId + '-count').width(this.vp(84)).height(this.vp(84))
        .fontSize(this.vp(34)).fontWeight(FontWeight.Bold).fontFeature("'tnum' 1")
        .fontColor($r('app.color.accent_strong')).textAlign(TextAlign.Center)
        .radialGradient({ center: ['50%', '44%'], radius: '75%',
          colors: [[$r('app.color.burst_glow_card'), 0], [$r('app.color.glow_accent_soft'), 1]] })
        .border({ width: 1, radius: 999, color: $r('app.color.accent_border') })
      StarwardCelebrationArc({ diameter: this.vp(94), gold: false, ambient: this.mode > 0, duration: 3600,
        clockwise: false, beadSize: this.vp(3.3) })
    }.width(this.vp(94)).height(this.vp(94))
  }

  build() {
    Stack() {
      this.halo(256, 228, false)
      if (this.finale) { this.halo(221, 208, true) }
      if (this.mode === 2) {
        StarwardCelebrationShockwave({ diameter: this.vp(182) })
        if (this.finale) { StarwardCelebrationShockwave({ diameter: this.vp(182), gold: true }) }
        Stack() { this.rays(this.finale ? FINALE_RAYS : STARWARD_BURST_RAY_ANGLES, false) }
          .width(this.stageSize).height(this.stageSize).opacity(this.rayOpacity)
      }
      if (this.finale) {
        Stack() { this.rays(RESTING_RAYS, true) }
          .width(this.stageSize).height(this.stageSize).opacity(this.mode > 0 ? this.pulse(0.26, 0.47) : 0.33)
        StarwardCelebrationArc({ diameter: this.vp(170), gold: false, dashed: true, clockwise: false,
          ambient: this.mode > 0, duration: 12000, beadSize: this.vp(4.8) })
      }
      StarwardCelebrationArc({ diameter: this.vp(this.finale ? 228 : 206), gold: this.finale,
        ambient: this.mode > 0, beadSize: this.vp(7) })
      this.slantedOrbit(251, 82, -14, this.finale)
      this.slantedOrbit(205, 60, this.finale ? 14 : 12, false)
      if (this.mode > 0) { StarwardCelebrationDust({ dustWidth: this.stageSize, dustHeight: this.stageSize, gold: this.finale }) }
      if (this.finale) { this.twinkles() }
      Stack() {
        if (this.finale) { this.finaleCore() } else { this.combinationCore() }
      }.scale({ x: this.entrance * this.pulse(1, this.finale ? 1.07 : 1.05),
        y: this.entrance * this.pulse(1, this.finale ? 1.07 : 1.05) })
        .translate({ y: this.ripple ? -this.vp(this.finale ? 6 : 5) : 0 })
        .rotate({ angle: this.finale && this.mode > 0 ? this.pulse(-3, 3) : 0 })
    }.width(this.stageSize).height(this.stageSize).clip(false).onAppear(() => this.play())
  }
}

@ComponentV2
export struct StarwardCompletionStage {
  @Require @Param stageWidth: number;
  @Require @Param nodeId: string;
  @Require @Param count: number;
  @Require @Param finale: boolean;
  @Require @Param motionEnabled: boolean;
  @Local private inView: boolean = true;
  @Local private opening: boolean = false;

  aboutToAppear(): void { this.opening = this.motionEnabled; }

  @Monitor('motionEnabled')
  private motionChanged(): void { if (!this.motionEnabled) { this.opening = false; } }

  build() {
    Stack() {
      ForEach([celebrationMotionMode(this.motionEnabled, this.inView, this.opening)], (mode: number) => {
        CompletionArtwork({ stageSize: this.stageWidth, nodeId: this.nodeId, count: this.count, finale: this.finale, mode })
      }, (mode: number) => mode.toString())
    }.id(this.nodeId + '-stage').width(this.stageWidth).height(this.stageWidth).clip(false)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
      .onVisibleAreaChange([0], (_expanding: boolean, ratio: number) => {
        this.inView = ratio > 0;
        if (!this.inView) { this.opening = false; }
      })
  }
}
