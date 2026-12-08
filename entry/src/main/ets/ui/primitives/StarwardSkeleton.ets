import { curves, UIContext, UIUtils } from '@kit.ArkUI';
import { STARWARD_RADIUS_CONTROL, STARWARD_RADIUS_PANEL } from '../core/StarwardRadii';

@ObservedV2
export class StarwardSkeletonPulse {
  @Trace private pulsed: boolean = false;

  opacity(animated: boolean): number {
    return animated ? (this.pulsed ? 0.85 : 0.4) : 1;
  }

  update(context: UIContext, animated: boolean, curve: ICurve = curves.cubicBezierCurve(0.32, 0.72, 0, 1)): void {
    context.animateTo({ duration: animated ? 1000 : 0, iterations: animated ? -1 : 1,
      playMode: PlayMode.Alternate, curve }, () => {
      try { UIUtils.applySync(() => { this.pulsed = animated; }); } catch { this.pulsed = animated; }
    });
  }
}

@ComponentV2
export struct StarwardSkeletonCard {
  @Param animated: boolean = false;
  @Param surface: Resource = $r('app.color.glass_card_top');
  @Param lineHeight: number = 47;
  @Local private pulse: StarwardSkeletonPulse = new StarwardSkeletonPulse();

  build() {
    Row({ space: 16 }) {
      Column().width(70).height(110).borderRadius(STARWARD_RADIUS_CONTROL).backgroundColor($r('app.color.accent_soft'))
      Column({ space: 16 }) {
        Column().width('100%').height(this.lineHeight).borderRadius(STARWARD_RADIUS_CONTROL)
          .backgroundColor($r('app.color.accent_soft'))
        Column().width('65%').height(this.lineHeight).borderRadius(STARWARD_RADIUS_CONTROL)
          .backgroundColor($r('app.color.accent_soft'))
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').constraintSize({ minHeight: 160 }).padding(24).alignItems(VerticalAlign.Center)
      .backgroundColor(this.surface)
      .border({ width: 1, color: $r('app.color.border'), radius: STARWARD_RADIUS_PANEL })
      .opacity(this.pulse.opacity(this.animated)).accessibilityLevel('no-hide-descendants')
      .onAppear(() => { if (this.animated) { this.pulse.update(this.getUIContext(), true); } })
  }
}

@ComponentV2
export struct StarwardStackedSkeleton {
  @Require @Param nodeId: string;
  @Require @Param accessibilityLabel: string;
  @Param animated: boolean = false;

  build() {
    Column({ space: 16 }) {
      if (this.animated) {
        StarwardSkeletonCard({ animated: true })
        StarwardSkeletonCard({ animated: true })
      } else {
        StarwardSkeletonCard()
        StarwardSkeletonCard()
      }
    }.id(this.nodeId).width('100%').accessibilityText(this.accessibilityLabel)
  }
}
