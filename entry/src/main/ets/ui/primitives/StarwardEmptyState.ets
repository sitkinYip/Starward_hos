import { STARWARD_RADIUS_PANEL } from '../core/StarwardRadii';

@ComponentV2
export struct StarwardEmptyState {
  @Require @Param nodeId: string;
  @Require @Param title: string;
  @Require @Param description: string;
  @Require @Param displayFont: string;

  build() {
    Column({ space: 16 }) {
      Image($r('app.media.icon_compass_thin')).width(64).height(64)
        .objectFit(ImageFit.Contain).fillColor($r('app.color.accent_muted')).accessibilityLevel('no')
      Text(this.title).fontFamily(this.displayFont).fontSize(21).lineHeight('31.5fp')
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.strong')).textAlign(TextAlign.Center)
      Text(this.description).fontSize(13).lineHeight('24.7fp')
        .fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
    }.id(this.nodeId).width('100%').constraintSize({ minHeight: 280 })
      .padding({ top: 32, bottom: 32, left: 20, right: 20 }).justifyContent(FlexAlign.Center)
      .backgroundColor($r('app.color.glass_card_top'))
      .border({ width: 1, radius: STARWARD_RADIUS_PANEL, color: $r('app.color.border') })
  }
}
