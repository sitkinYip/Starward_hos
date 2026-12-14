import { curves, UIUtils } from '@kit.ArkUI';

export function celebrationMotionAllowed(active: boolean, reducedMotion: boolean): boolean {
  return active && !reducedMotion;
}

// The animated subtree is keyed by this mode so removing it also stops native loops and emitters.
export function celebrationMotionMode(enabled: boolean, inView: boolean, opening: boolean): number {
  if (!enabled || !inView) { return 0; }
  return opening ? 2 : 1;
}

export function animateCelebrationPulse(context: UIContext, duration: number, change: () => void, delay: number = 0): void {
  context.animateTo({ duration, delay, curve: Curve.EaseInOut, iterations: -1, playMode: PlayMode.Alternate },
    () => UIUtils.applySync(change));
}

@ComponentV2
export struct StarwardCelebrationShockwave {
  @Require @Param diameter: number;
  @Param gold: boolean = false;
  @Local private expansion: number = 0.28;
  @Local private strength: number = 0.82;

  private play(): void {
    const curve = curves.cubicBezierCurve(0.16, 1, 0.3, 1);
    const delay = this.gold ? 140 : 0;
    this.getUIContext().animateTo({ delay, duration: 960, curve }, () => UIUtils.applySync(() => {
      this.expansion = 1.45;
      this.strength = 0;
    }));
  }

  build() {
    Stack() {
      Circle().width(this.diameter).height(this.diameter).fill(Color.Transparent).strokeWidth(12)
        .stroke(this.gold ? $r('app.color.reward_glow') : $r('app.color.glow_accent_soft')).blur(5)
      Circle().width(this.diameter).height(this.diameter).fill(Color.Transparent).strokeWidth(2)
        .stroke(this.gold ? $r('app.color.reward') : $r('app.color.accent_strong'))
    }.width(this.diameter).height(this.diameter)
      .opacity(this.strength).scale({ x: this.expansion, y: this.expansion }).onAppear(() => this.play())
  }
}

@ComponentV2
export struct StarwardCelebrationDust {
  @Require @Param dustWidth: number;
  @Require @Param dustHeight: number;
  @Param gold: boolean = false;

  private emitter(tint: ResourceColor, radius: number, emitRate: number):
    ParticleOptions<ParticleType.POINT, ParticleUpdater.NONE, ParticleUpdater.CURVE, ParticleUpdater.NONE,
      ParticleUpdater.NONE, ParticleUpdater.NONE, ParticleUpdater.NONE> {
    return {
      emitter: {
        particle: { type: ParticleType.POINT, config: { radius }, count: -1, lifetime: 3200, lifetimeRange: 320 },
        emitRate, shape: ParticleEmitterShape.CIRCLE, position: ['50%', '50%'], size: [42, 42]
      },
      color: { range: [tint, tint] },
      opacity: { range: [0, 0], updater: { type: ParticleUpdater.CURVE, config: [
        { from: 0, to: 0.82, startMillis: 0, endMillis: 460, curve: Curve.EaseOut },
        { from: 0.82, to: 0, startMillis: 460, endMillis: 2880, curve: Curve.EaseIn }
      ] } },
      velocity: { speed: [22, 43], angle: [0, 360] }
    };
  }

  build() {
    Particle({ particles: this.gold ?
      [this.emitter($r('app.color.accent_strong'), 1.35, 4), this.emitter($r('app.color.reward'), 1.55, 4)] :
      [this.emitter($r('app.color.accent_strong'), 1.45, 7)] })
      .width(this.dustWidth).height(this.dustHeight)
  }
}

@ComponentV2
export struct StarwardCelebrationArc {
  @Require @Param diameter: number;
  @Require @Param gold: boolean;
  @Param clockwise: boolean = true;
  @Param ambient: boolean = false;
  @Param dashed: boolean = false;
  @Param beadSize: number = 4;
  @Param duration: number = 6000;
  @Local private angle: number = 0;

  @Builder
  private bead(size: number, tint: ResourceColor, x: number, y: number) {
    Stack() {
      Column().width(size * 3).height(size * 3)
        .radialGradient({ center: ['50%', '50%'], radius: '50%', colors: [[tint, 0], [Color.Transparent, 1]] })
        .opacity(0.55)
      Circle().width(size).height(size).fill(tint)
    }.width(size * 3).height(size * 3).position({ x: x - 1.5 * size, y: y - 1.5 * size })
  }

  @Builder
  private tail(strokeWidth: number, tint: ResourceColor) {
    Circle().width(this.diameter).height(this.diameter).fill(Color.Transparent)
      .stroke(tint).strokeWidth(strokeWidth).strokeLineCap(LineCapStyle.Round)
      .strokeDashArray([this.diameter * 0.65, this.diameter * 2.5]).rotate({ angle: -127 })
  }

  private play(): void {
    if (!this.ambient) { return; }
    this.getUIContext().animateTo({ duration: this.duration, iterations: -1, curve: Curve.Linear },
      () => UIUtils.applySync(() => { this.angle = this.clockwise ? 360 : -360; }));
  }

  build() {
    Stack() {
      Circle().width(this.diameter).height(this.diameter).fill(Color.Transparent).strokeWidth(1)
        .stroke(this.gold ? $r('app.color.reward_border') : $r('app.color.accent_border'))
        .strokeDashArray(this.dashed ? [3, 7] : [])
      if (!this.dashed) {
        this.tail(7, this.gold ? $r('app.color.reward_glow') : $r('app.color.glow_accent_soft'))
        this.tail(1.8, this.gold ? $r('app.color.reward') : $r('app.color.accent_strong'))
      }
      this.bead(this.beadSize, this.gold ? $r('app.color.reward') : $r('app.color.accent_strong'), 0, this.diameter / 2)
      this.bead(this.beadSize * 0.58, this.gold || this.dashed ? $r('app.color.reward_highlight') :
        $r('app.color.star_mid'), this.diameter, this.diameter / 2)
    }.width(this.diameter).height(this.diameter).rotate({ angle: this.angle }).onAppear(() => this.play())
  }
}
