import { curves, UIUtils } from '@kit.ArkUI';
import { starwardShadow } from '../../../ui/core/StarwardLighting';
import { STARWARD_RADIUS_CONTROL, STARWARD_RADIUS_ROUND } from '../../../ui/core/StarwardRadii';
import { GameplayAnswerBlockKind } from '../../../business/GameplayRules';

interface FeedbackPalette {
  ink: Resource;
  orb: Resource;
  glow: Resource;
  start: Resource;
  end: Resource;
}

const SUCCESS_PALETTE: FeedbackPalette = {
  ink: $r('app.color.success'), orb: $r('app.color.success_surface'), glow: $r('app.color.glow_success'),
  start: $r('app.color.feedback_success_start'), end: $r('app.color.feedback_success_end')
};
const ACCENT_PALETTE: FeedbackPalette = {
  ink: $r('app.color.accent'), orb: $r('app.color.accent_soft'), glow: $r('app.color.glow_accent'),
  start: $r('app.color.feedback_accent_start'), end: $r('app.color.feedback_accent_end')
};
const FROST_PALETTE: FeedbackPalette = {
  ink: $r('app.color.accent_text'), orb: $r('app.color.accent_soft'), glow: $r('app.color.glow_frost'),
  start: $r('app.color.frost_veil'), end: $r('app.color.feedback_accent_end')
};
const SEAL_PALETTE: FeedbackPalette = {
  ink: $r('app.color.danger'), orb: $r('app.color.danger_surface'), glow: $r('app.color.glow_seal'),
  start: $r('app.color.seal_rose'), end: $r('app.color.seal_aurora')
};

export function questionBlockIcon(kind: GameplayAnswerBlockKind): Resource {
  if (kind === 'locked') { return $r('app.media.icon_lock'); }
  if (kind === 'cooldown') { return $r('app.media.icon_timer'); }
  return $r('app.media.icon_info_bold');
}

@ComponentV2
export struct StarwardQuestFeedback {
  @Require @Param message: string;
  @Require @Param messageId: string;
  @Param nodeId: string = '';
  @Param blockKind: GameplayAnswerBlockKind | null = null;
  @Param motionEnabled: boolean = false;
  @Local private feedbackOpacity: number = 1;
  @Local private offsetY: number = 0;

  private get palette(): FeedbackPalette {
    if (this.blockKind === 'cooldown') { return FROST_PALETTE; }
    if (this.blockKind === 'locked') { return SEAL_PALETTE; }
    return this.blockKind === null ? SUCCESS_PALETTE : ACCENT_PALETTE;
  }

  aboutToAppear(): void {
    if (this.motionEnabled && this.blockKind === null) {
      this.feedbackOpacity = 0;
      this.offsetY = 6;
    }
  }

  private start(): void {
    if (!this.motionEnabled || this.blockKind !== null) { return; }
    this.getUIContext().animateTo({ duration: 260, curve: curves.cubicBezierCurve(0.22, 0.9, 0.24, 1) }, () =>
      UIUtils.applySync(() => { this.feedbackOpacity = 1; this.offsetY = 0; }));
  }

  @Monitor('motionEnabled')
  private motionPolicyChanged(): void {
    if (this.motionEnabled) { return; }
    this.getUIContext().animateTo({ duration: 0 }, () => UIUtils.applySync(() => {
      this.feedbackOpacity = 1;
      this.offsetY = 0;
    }));
  }

  private spokenMessage(): string {
    return this.blockKind === null ? `验证通过，${this.message}` : this.message;
  }

  build() {
    Row({ space: 10 }) {
      Column().width(3).height(22).borderRadius(2).flexShrink(0)
        .backgroundColor(this.palette.ink)
        .shadow(starwardShadow(this.getUIContext(), { radiusVp: 4, color: this.palette.glow }))
        .accessibilityLevel('no')
      Stack({ alignContent: Alignment.Center }) {
        Image(this.blockKind === null ? $r('app.media.icon_check_bold') : questionBlockIcon(this.blockKind))
          .width(this.blockKind === null ? 14 : 15).height(this.blockKind === null ? 14 : 15)
          .fillColor(this.palette.ink)
      }.width(26).height(26).borderRadius(STARWARD_RADIUS_ROUND).flexShrink(0)
        .backgroundColor(this.palette.orb).accessibilityLevel('no-hide-descendants')
      Text(this.message).id(this.messageId).layoutWeight(1).fontSize(14).lineHeight('21fp')
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.strong')).fontFeature("'tnum' 1")
        .accessibilityText(this.spokenMessage())
    }.id(this.nodeId).width('100%').constraintSize({ minHeight: 44 })
      .padding({ top: 10, bottom: 10, left: 8, right: 14 }).alignItems(VerticalAlign.Center)
      .margin({ top: 14 }).borderRadius(STARWARD_RADIUS_CONTROL).clip(true)
      .linearGradient({ direction: GradientDirection.Right,
        colors: [[this.palette.start, 0], [this.palette.end, 0.76], [$r('app.color.feedback_clear'), 1]] })
      .opacity(this.feedbackOpacity).translate({ y: this.offsetY })
      .onAppear(() => this.start())
  }
}
