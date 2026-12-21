import { starwardPress, starwardShadow, StarwardTopEdgeHighlight } from '../../../ui/core/StarwardLighting';
import { StarwardMaterial } from '../../../ui/core/StarwardMaterial';
import { starwardPageReveal } from '../../../ui/core/StarwardMotion';

const GAMEPLAY_PILL_RADIUS: number = 22;

@ComponentV2
export struct StarwardGameplayPill {
  @Require @Param nodeId: string;
  @Require @Param spokenLabel: string;
  @Require @Param edge: ResourceColor;
  @Require @Param maxWidth: number;
  @Param reducedMotion: boolean = true;
  @Event activate: () => void = () => {};
  @BuilderParam content: () => void;
  @Local private pillWidth: number = 0;
  @Local private blurAllowed: boolean = false;

  aboutToAppear(): void { this.blurAllowed = StarwardMaterial.backgroundBlurAllowed(); }

  @Builder
  private highlight() {
    if (this.pillWidth > 0) {
      StarwardTopEdgeHighlight({ radius: GAMEPLAY_PILL_RADIUS, lineWidth: this.pillWidth })
    }
  }

  build() {
    Stack() {
      Stack() {
        Button({ type: ButtonType.Normal, stateEffect: false }) {
          this.content()
        }.id(this.nodeId).width(LayoutPolicy.wrapContent).height(LayoutPolicy.wrapContent)
          .constraintSize({ maxWidth: this.maxWidth, minHeight: 44 }).padding(0)
          .backgroundColor(Color.Transparent)
          .border({ width: 1, radius: GAMEPLAY_PILL_RADIUS, color: this.edge })
          .stateStyles({
            normal: { .opacity(1) },
            pressed: { .opacity(this.reducedMotion ? 0.76 : 1) }
          })
          .clickEffect(starwardPress(this.reducedMotion))
          .focusOnTouch(false).accessibilityText(this.spokenLabel)
          .onClick(() => this.activate())
      }.width(LayoutPolicy.wrapContent).height(LayoutPolicy.wrapContent)
        .borderRadius(GAMEPLAY_PILL_RADIUS).clip(true)
        .backgroundColor(this.blurAllowed ? Color.Transparent : $r('app.color.raised'))
        .backgroundEffect(this.blurAllowed ? {
          radius: 24, saturation: 1.35, brightness: 1.0, color: $r('app.color.toast_aurora_bg'),
          policy: BlurStyleActivePolicy.FOLLOWS_WINDOW_ACTIVE_STATE, inactiveColor: $r('app.color.raised')
        } : undefined)
        .overlay(this.highlight(), { align: Alignment.Top })
        .onAreaChange((_previous: Area, area: Area) => {
          const width: number = Number(area.width);
          if (width > 0 && width !== this.pillWidth) { this.pillWidth = width; }
        })
    }.width(LayoutPolicy.wrapContent).height(LayoutPolicy.wrapContent)
      .borderRadius(GAMEPLAY_PILL_RADIUS)
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: 12, offsetYVp: 4, color: $r('app.color.shadow') }))
      .transition(starwardPageReveal(this.reducedMotion, -8))
  }
}
