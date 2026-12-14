import { PathShape, UIUtils } from '@kit.ArkUI';

const MEDAL_SIZE = 48;
const MEDAL_STAR = 'M24 8c1.6 9.5 3.8 12.2 11 15.5-7.2 2.7-9.4 6.1-11 15.5-1.6-9.4-3.8-12.8-11-15.5' +
  'C20.2 20.2 22.4 17.5 24 8Z';
const SKY_STARS = 'M139 12q0.8 4.2 5 5-4.2 0.8-5 5-0.8-4.2-5-5 4.2-0.8 5-5Z' +
  'M65 36q0.5 2.8 3.5 3.5-3 0.7-3.5 3.5-0.5-2.8-3.5-3.5 3-0.7 3.5-3.5Z' +
  'M167 49q0.6 3.4 4 4-3.4 0.6-4 4-0.6-3.4-4-4 3.4-0.6 4-4Z';

// ArkUI Path 命令使用物理像素，图形布局及描边使用 vp。
function drawablePath(commands: string, pixelsPerUnit: number): string {
  return commands.replace(/\d+(?:\.\d+)?/g, (value: string) => (Number(value) * pixelsPerUnit).toFixed(3));
}

@ComponentV2
struct MinigameMedalOrbit {
  @Require @Param animated: boolean;
  @Local private angle: number = 0;

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Circle().width(42.8).height(42.8).fill(Color.Transparent).stroke($r('app.color.reward'))
        .strokeWidth(1.15).strokeDashArray([31, 104]).strokeLineCap(LineCapStyle.Round)
        .rotate({ angle: -143 }).position({ x: 2.6, y: 2.6 })
      Circle().width(6.2).height(6.2).fill($r('app.color.reward_glow')).position({ x: 31.9, y: 2.9 })
      Circle().width(2.9).height(2.9).fill($r('app.color.celebration_gold_core')).position({ x: 33.55, y: 4.55 })
    }.width(MEDAL_SIZE).height(MEDAL_SIZE).rotate({ angle: this.angle })
      .onAppear(() => {
        if (this.animated) {
          this.getUIContext().animateTo({ duration: 18000, curve: Curve.Linear, iterations: -1 },
            () => UIUtils.applySync(() => { this.angle = 360; }));
        }
      })
  }
}

@ComponentV2
export struct MinigameRecordMedal {
  @Require @Param animated: boolean;

  private path(commands: string): string { return drawablePath(commands, this.getUIContext().vp2px(1)); }

  build() {
    Stack() {
      Column().width(MEDAL_SIZE).height(MEDAL_SIZE).radialGradient({
        center: ['50%', '50%'], radius: 24, colors: [[$r('app.color.reward_glow'), 0], [Color.Transparent, 1]]
      })
      Column().width(38).height(38).borderRadius(19).radialGradient({
        center: ['44%', '37%'], radius: 25,
        colors: [[$r('app.color.minigame_medal_core'), 0], [$r('app.color.minigame_medal_edge'), 1]]
      })
      Circle().width(42).height(42).fill(Color.Transparent).stroke($r('app.color.reward_border')).strokeWidth(0.65)
      Ellipse().width(45).height(15).fill(Color.Transparent).stroke($r('app.color.glow_accent_soft'))
        .strokeWidth(2.5).rotate({ angle: -16 })
      Ellipse().width(45).height(15).fill(Color.Transparent).stroke($r('app.color.accent'))
        .strokeWidth(0.75).opacity(0.72).rotate({ angle: -16 })
      Column().width(MEDAL_SIZE).height(MEDAL_SIZE).linearGradient({
        direction: GradientDirection.Bottom,
        colors: [[$r('app.color.celebration_gold_core'), 0], [$r('app.color.reward'), 0.67]]
      }).clipShape(new PathShape({ commands: this.path(MEDAL_STAR) }))
      Path({ width: MEDAL_SIZE, height: MEDAL_SIZE }).commands(this.path(MEDAL_STAR)).fill(Color.Transparent)
        .stroke($r('app.color.celebration_gold_core')).strokeWidth(0.5)
      Path({ width: MEDAL_SIZE, height: MEDAL_SIZE }).commands(this.path('M2.5 27C10 31 33 25 44 18'))
        .fill(Color.Transparent).stroke($r('app.color.accent')).strokeWidth(0.65).opacity(0.68)
      // 两个状态分别挂载轨道，卸载动态子树即停止原生无限动画。
      if (this.animated) {
        MinigameMedalOrbit({ animated: true })
      } else {
        MinigameMedalOrbit({ animated: false })
      }
      Circle().width(13.2).height(13.2).fill($r('app.color.minigame_seal')).stroke($r('app.color.success'))
        .strokeWidth(0.85).position({ x: 31.4, y: 30.9 })
      Path({ width: MEDAL_SIZE, height: MEDAL_SIZE }).commands(this.path('M35 37.6l2 2 3.9-4.3'))
        .fill(Color.Transparent).stroke($r('app.color.minigame_status_text')).strokeWidth(1.3)
        .strokeLineCap(LineCapStyle.Round).strokeLineJoin(LineJoinStyle.Round)
    }.width(MEDAL_SIZE).height(MEDAL_SIZE).flexShrink(0)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct MinigameRecordSky {
  @Require @Param inkWidth: number;

  private unit(value: number): number { return value * this.inkWidth / 182; }

  private path(commands: string): string { return drawablePath(commands, this.getUIContext().vp2px(this.unit(1))); }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Stack({ alignContent: Alignment.TopStart }) {
        Ellipse().width(this.unit(136)).height(this.unit(44)).fill(Color.Transparent)
          .stroke($r('app.color.minigame_sky')).strokeWidth(this.unit(0.65))
          .position({ x: this.unit(42), y: this.unit(14) })
        Path({ width: this.inkWidth, height: this.unit(82) }).commands(this.path('M30 34C33 14 67 5 110 5s77 9 80 29'))
          .fill(Color.Transparent).stroke($r('app.color.minigame_sky')).strokeWidth(this.unit(0.7))
          .strokeDashArray([this.unit(2), this.unit(4)])
      }.width(this.inkWidth).height(this.unit(82))
        .rotate({ angle: -16, centerX: this.unit(110), centerY: this.unit(36) })
      Path({ width: this.inkWidth, height: this.unit(82) }).commands(this.path(SKY_STARS))
        .fill($r('app.color.minigame_sky')).strokeWidth(0)
    }.width(this.inkWidth).height(this.unit(82)).position({ top: -7, right: -13 })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

// Motion Prompt #022 · MIT License (c) 2026 Shohei Ohtaki · https://showheyohtaki.github.io/motion-prompt/#022
@ComponentV2
export struct MinigameRecordSweep {
  @Require @Param bandWidth: number;
  @Require @Param bandHeight: number;
  @Local private travel: number = -1.4;
  @Local private strength: number = 0;

  private play(): void {
    this.getUIContext().keyframeAnimateTo({ delay: 240 }, [
      { duration: 288, event: () => {} },
      { duration: 64, curve: Curve.Linear, event: () => UIUtils.applySync(() => { this.travel = -0.79; this.strength = 1; }) },
      { duration: 480, curve: Curve.Linear, event: () => UIUtils.applySync(() => { this.travel = 3.8; }) },
      { duration: 64, curve: Curve.Linear, event: () => UIUtils.applySync(() => { this.strength = 0; }) },
      { duration: 704, event: () => {} }
    ]);
  }

  build() {
    Column().width(this.bandWidth * 0.46).height(this.bandHeight * 3)
      .position({ x: 0, y: -this.bandHeight }).rotate({ angle: 24 })
      .translate({ x: this.travel * this.bandWidth * 0.46 }).opacity(this.strength)
      .linearGradient({ direction: GradientDirection.Right, colors: [
        [$r('app.color.reward_sweep_clear'), 0], [$r('app.color.reward_sweep_soft'), 0.38],
        [$r('app.color.reward_sweep'), 0.52], [$r('app.color.reward_sweep_clear'), 0.72]
      ] }).hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants').onAppear(() => this.play())
  }
}
