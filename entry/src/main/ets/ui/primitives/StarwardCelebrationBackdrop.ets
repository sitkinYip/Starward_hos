import { StarwardGlassBackdrop } from './StarwardGlassBackdrop';
import { animateCelebrationPulse, celebrationMotionAllowed } from './StarwardCelebrationLight';

export type StarwardCelebrationTone = 'none' | 'finale' | 'combination' | 'rank';

@ComponentV2
struct StarwardCelebrationAtmosphere {
  @Require @Param tone: StarwardCelebrationTone;
  @Require @Param ambient: boolean;
  @Local private lifted: boolean = false;

  private play(): void {
    if (this.ambient) { animateCelebrationPulse(this.getUIContext(), 3850, () => { this.lifted = true; }); }
  }

  build() {
    Stack() {
      Column().width('100%').height('100%')
        .radialGradient({ center: [this.tone === 'rank' ? '68%' : '40%', this.tone === 'rank' ? '56%' : '43%'],
          radius: '64%', colors: [[$r('app.color.glow_accent_soft'), 0],
            [$r('app.color.glow_accent_faint'), 0.58], [Color.Transparent, 1]] })
        .opacity(this.lifted ? 0.94 : 0.64)
        .scale({ x: this.lifted ? 1.10 : 0.96, y: this.lifted ? 1.06 : 0.94 })
      if (this.tone === 'finale' || this.tone === 'rank') {
        Column().width('100%').height('100%')
          .radialGradient({ center: [this.tone === 'rank' ? '34%' : '61%', '40%'], radius: '47%',
            colors: [[$r('app.color.reward_glow'), 0], [$r('app.color.reward_soft'), 0.50], [Color.Transparent, 1]] })
          .opacity(this.lifted ? 0.66 : 0.94)
          .scale({ x: this.lifted ? 0.96 : 1.06, y: this.lifted ? 0.94 : 1.10 })
      }
    }.width('100%').height('100%').onAppear(() => this.play())
  }
}

@ComponentV2
export struct StarwardCelebrationBackdrop {
  @Require @Param tone: StarwardCelebrationTone;
  @Param reducedMotion: boolean = true;
  @Local private inView: boolean = true;

  build() {
    Stack() {
      StarwardGlassBackdrop({ nodeId: 'gameplay-celebration-backdrop', tint: $r('app.color.answer_result_mask') })
      ForEach([celebrationMotionAllowed(this.inView, this.reducedMotion)], (ambient: boolean) => {
        StarwardCelebrationAtmosphere({ tone: this.tone, ambient })
      }, (ambient: boolean) => ambient.toString())
    }.width('100%').height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
        [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
      .transition(this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.asymmetric(
        TransitionEffect.opacity(0).animation({ duration: 320, curve: Curve.EaseOut }),
        TransitionEffect.opacity(0).animation({ duration: 240, curve: Curve.EaseIn })))
      .hitTestBehavior(HitTestMode.None)
      .accessibilityLevel('no-hide-descendants')
      .onVisibleAreaChange([0], (_expanding: boolean, ratio: number) => { this.inView = ratio > 0; })
  }
}
