import { starwardAccentGradient, starwardPress, starwardShadow, StarwardTopEdgeHighlight } from '../core/StarwardLighting';
import { STARWARD_RADIUS_ROUND } from '../core/StarwardRadii';

@ComponentV2
export struct PrimaryAction {
  @Param label: string = '';
  @Param nodeId: string = 'primary-action';
  @Param actionEnabled: boolean = true;
  @Param arrow: boolean = false;
  @Param fullWidth: boolean = true;
  @Param minHeight: number = 52;
  @Param minWidth: number = 0;
  @Param maxWidth: Length | undefined = undefined;
  @Param horizontalInset: number = 16;
  @Param fontSize: number = 16;
  @Param weight: number = 600;
  @Param letterSpacing: number = 0;
  @Param initialFocus: boolean = false;
  @Param description: string = '';
  @Param reducedMotion: boolean = true;
  @Event action: () => void = () => {};

  @Builder
  private highlight() {
    StarwardTopEdgeHighlight({ radius: this.minHeight / 2, color: $r('app.color.btn_highlight') })
  }

  build() {
    Button({ type: ButtonType.Capsule, stateEffect: false }) {
      Row({ space: this.minHeight === 44 ? 12 : 16 }) {
        Text(this.label).textAlign(TextAlign.Center).fontSize(this.fontSize).fontWeight(this.weight)
          .letterSpacing(this.letterSpacing)
          .fontColor($r('app.color.on_accent'))
        if (this.arrow) {
          Image($r('app.media.icon_arrow_right')).width(this.minHeight === 44 ? 18 : 20)
            .height(this.minHeight === 44 ? 18 : 20).fillColor($r('app.color.on_accent'))
            .objectFit(ImageFit.Contain).accessibilityLevel('no').flexShrink(0)
        }
      }.justifyContent(FlexAlign.Center)
    }.id(this.nodeId).width(this.fullWidth ? '100%' : LayoutPolicy.wrapContent)
      .constraintSize({ minHeight: this.minHeight, minWidth: this.minWidth, maxWidth: this.maxWidth })
      .padding({ left: this.horizontalInset, right: this.horizontalInset, top: 8, bottom: 8 })
      .borderRadius(STARWARD_RADIUS_ROUND).backgroundColor(Color.Transparent)
      .linearGradient(starwardAccentGradient()).overlay(this.highlight(), { align: Alignment.Top })
      .shadow(this.actionEnabled ? starwardShadow(this.getUIContext(),
        { radiusVp: 20, offsetYVp: 6, color: $r('app.color.glow_accent'), fill: true }) : undefined)
      .opacity(this.actionEnabled ? 1 : 0.52).clickEffect(starwardPress(this.reducedMotion, this.actionEnabled))
      .enabled(this.actionEnabled).defaultFocus(this.initialFocus).accessibilityText(this.label)
      .accessibilityDescription(this.description)
      .onClick(() => this.action())
  }
}
