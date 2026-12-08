import { GameplayMinigameSubmissionMeta } from '../../../business/GameplayModels';
import { PrimaryAction } from '../../../ui/primitives/PrimaryAction';
import { SecondaryAction } from '../../../ui/primitives/SecondaryAction';

@ComponentV2
export struct StarwardMinigameAction {
  @Require @Param label: string;
  @Param primary: boolean = false;
  @Param compact: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event action: () => void = () => {};

  build() {
    if (this.primary) {
      PrimaryAction({ label: this.label, nodeId: '', fullWidth: false, minHeight: this.compact ? 44 : 48,
        fontSize: this.compact ? 14 : 16, reducedMotion: this.reducedMotion, action: () => this.action() })
    } else {
      SecondaryAction({ label: this.label, tone: 'outlined', minHeight: this.compact ? 44 : 48,
        fontSize: this.compact ? 14 : 16, weight: 600, textColor: $r('app.color.strong'), horizontalInset: 16,
        reducedMotion: this.reducedMotion, action: () => this.action() })
    }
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
