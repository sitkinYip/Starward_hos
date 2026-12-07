import { GameplayMinigameSubmissionMeta } from '../business/GameplayModels';

@ComponentV2
export struct StarwardMinigameAction {
  @Require @Param label: string;
  @Param primary: boolean = false;
  @Param compact: boolean = false;
  @Event action: () => void = () => {};

  build() {
    Button(this.label, { type: ButtonType.Capsule }).constraintSize({ minHeight: this.compact ? 44 : 48 })
      .fontSize(this.compact ? 14 : 16).fontWeight(600)
      .fontColor(this.primary ? $r('app.color.on_accent') : $r('app.color.strong'))
      .padding({ left: 16, right: 16 })
      .backgroundColor(this.primary ? $r('app.color.accent') : $r('app.color.glass_floating'))
      .border({ width: this.primary ? 0 : 1, color: $r('app.color.border_strong') })
      .accessibilityText(this.label).onClick(() => this.action())
  }
}

@ComponentV2
export struct StarwardMinigameRecord {
  @Param meta: GameplayMinigameSubmissionMeta | null = null;

  private recordDetails(): string {
    const score = this.meta?.score;
    const duration = this.meta?.durationMs;
    const details: string[] = [];
    if (score !== null && score !== undefined) { details.push(`${score} 分`); }
    if (duration !== null && duration !== undefined) { details.push(`${Math.round(duration / 100) / 10} 秒`); }
    return details.join(' · ');
  }

  build() {
    Column({ space: 4 }) {
      Row({ space: 8 }) {
        Image($r('app.media.icon_check_circle')).width(18).height(18).fillColor($r('app.color.success'))
          .accessibilityLevel('no')
        Text(this.meta?.summary ? `已通关 · ${this.meta.summary}` : '已通关')
          .fontSize(16).fontWeight(600).fontColor($r('app.color.strong')).fontFeature("'tnum' 1").layoutWeight(1)
      }.width('100%').alignItems(VerticalAlign.Top)
      if (this.recordDetails().length > 0) {
        Text(this.recordDetails()).fontSize(14).fontColor($r('app.color.muted')).fontFeature("'tnum' 1")
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
