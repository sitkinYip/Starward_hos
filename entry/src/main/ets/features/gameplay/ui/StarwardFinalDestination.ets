import { LengthMetrics } from '@kit.ArkUI';
import { PrimaryAction } from '../../../ui/primitives/PrimaryAction';
import { SecondaryAction } from '../../../ui/primitives/SecondaryAction';
import { starwardShadow } from '../../../ui/core/StarwardLighting';
import { starwardPageReveal } from '../../../ui/core/StarwardMotion';
import { STARWARD_RADIUS_PANEL } from '../../../ui/core/StarwardRadii';

/** The nonmodal passage prompt uses the same inset and actions as the mobile Web. */
@ComponentV2
export struct StarwardFinalDestination {
  @Require @Param panelWidth: number;
  @Param displayFont: string = 'serif';
  @Param launching: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event later: () => void = () => {};
  @Event proceed: () => void = () => {};

  build() {
    Column({ space: 24 }) {
      Column({ space: 6 }) {
        Text('最终旅程入口已经开启').id('gameplay-final-destination-title').fontFamily(this.displayFont)
          .fontWeight(700).fontSize(18).lineHeight('26fp').fontColor($r('app.color.strong'))
      }.width('100%').alignItems(HorizontalAlign.Start)
      Flex({ justifyContent: FlexAlign.End, alignItems: ItemAlign.Center, wrap: FlexWrap.Wrap,
        space: { main: LengthMetrics.vp(10), cross: LengthMetrics.vp(4) } }) {
        SecondaryAction({ label: '稍后前往', nodeId: 'gameplay-final-destination-later', minHeight: 46,
          horizontalInset: 20, fontSize: 16, textColor: $r('app.color.muted'), reducedMotion: this.reducedMotion,
          action: () => this.later() })
        PrimaryAction({ label: '继续旅程', nodeId: 'gameplay-final-destination-continue', minHeight: 46,
          fullWidth: false, horizontalInset: 20, reducedMotion: this.reducedMotion, actionEnabled: !this.launching,
          action: () => this.proceed() })
      }.width('100%')
    }.id('gameplay-final-destination').width(this.panelWidth).padding({ top: 18, bottom: 26, left: 20, right: 20 })
      .alignItems(HorizontalAlign.Start).backgroundColor($r('app.color.raised'))
      .border({ width: 1, color: $r('app.color.accent_border'), radius: STARWARD_RADIUS_PANEL })
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: 36, offsetYVp: 12, color: $r('app.color.choice_shadow') }))
      .transition(starwardPageReveal(this.reducedMotion, 8))
  }
}
