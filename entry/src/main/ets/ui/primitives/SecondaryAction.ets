import { starwardPress } from '../core/StarwardLighting';
import { STARWARD_RADIUS_ROUND } from '../core/StarwardRadii';

export type StarwardSecondaryTone = 'soft' | 'outlined' | 'ghost';

@ComponentV2
export struct SecondaryAction {
  @Require @Param label: string;
  @Param tone: StarwardSecondaryTone = 'ghost';
  @Param nodeId: string = '';
  @Param fullWidth: boolean = false;
  @Param minHeight: number = 44;
  @Param minWidth: number = 0;
  @Param horizontalInset: number = 12;
  @Param fontSize: number = 14;
  @Param weight: number = 500;
  @Param textColor: ResourceColor = $r('app.color.accent_text');
  @Param leadingIcon: Resource | undefined = undefined;
  @Param accessibilityLabel: string = '';
  @Param description: string = '';
  @Param actionEnabled: boolean = true;
  @Param reducedMotion: boolean = true;
  @Event action: () => void = () => {};

  build() {
    Button({ type: ButtonType.Capsule, stateEffect: false }) {
      Row({ space: 8 }) {
        if (this.leadingIcon !== undefined) {
          Image(this.leadingIcon).width(16).height(16).fillColor(this.textColor).flexShrink(0)
            .objectFit(ImageFit.Contain).accessibilityLevel('no')
        }
        Text(this.label).fontSize(this.fontSize).fontWeight(this.weight).fontColor(this.textColor)
          .textAlign(TextAlign.Center)
      }.justifyContent(FlexAlign.Center)
    }.id(this.nodeId).width(this.fullWidth ? '100%' : LayoutPolicy.wrapContent)
      .constraintSize({ minHeight: Math.max(44, this.minHeight), minWidth: this.minWidth })
      .padding({ left: this.horizontalInset, right: this.horizontalInset, top: 6, bottom: 6 })
      .backgroundColor(this.tone === 'soft' ? $r('app.color.accent_faint') : Color.Transparent)
      .border({ width: this.tone === 'ghost' ? 0 : 1, radius: STARWARD_RADIUS_ROUND,
        color: this.tone === 'outlined' ? $r('app.color.accent_border') : $r('app.color.border_strong') })
      .stateStyles({
        normal: { .opacity(this.actionEnabled ? 1 : 0.52) },
        pressed: { .opacity(this.reducedMotion ? 0.76 : 1) },
        disabled: { .opacity(0.52) }
      }).enabled(this.actionEnabled)
      .clickEffect(starwardPress(this.reducedMotion, this.actionEnabled))
      .accessibilityText(this.accessibilityLabel || this.label).accessibilityDescription(this.description)
      .onClick(() => this.action())
  }
}
