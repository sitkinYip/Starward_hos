import { LengthMetrics } from '@kit.ArkUI';
import { GameplayMinigameConfig, GameplayMinigameMode, GameplayMinigameSubmissionMeta } from '../business/GameplayModels';
import { STARWARD_RADIUS_PANEL } from './StarwardRadii';

@ComponentV2
export struct StarwardMinigameAction {
  @Require @Param label: string;
  @Param primary: boolean = false;
  @Param compact: boolean = false;
  @Param actionEnabled: boolean = true;
  @Param stretch: boolean = false;
  @Param icon: Resource | null = null;
  @Event action: () => void = () => {};

  build() {
    Button({ type: ButtonType.Capsule }) {
      Row({ space: 8 }) {
        if (this.icon !== null && !this.compact) {
          Image(this.icon).width(20).height(20).fillColor(this.ink()).accessibilityLevel('no')
        }
        Text(this.label).fontSize(this.compact ? 14 : 16).fontWeight(600).fontColor(this.ink())
          .fontFeature("'tnum' 1")
        if (this.icon !== null && this.compact) {
          Image(this.icon).width(16).height(16).fillColor(this.ink()).accessibilityLevel('no')
        }
      }.justifyContent(FlexAlign.Center)
    }.width(this.stretch ? '100%' : undefined).constraintSize({ minHeight: this.compact ? 44 : 48 })
      .padding({ left: 16, right: 16 })
      .backgroundColor(this.primary ? $r('app.color.accent') : $r('app.color.glass_floating'))
      .border({ width: this.primary ? 0 : 1, color: $r('app.color.border_strong') })
      .enabled(this.actionEnabled).accessibilityText(this.label).onClick(() => this.action())
  }

  private ink(): ResourceColor { return this.primary ? $r('app.color.on_accent') : $r('app.color.strong'); }
}

@ComponentV2
export struct StarwardMinigameDock {
  @Param config: GameplayMinigameConfig | null = null;
  @Param meta: GameplayMinigameSubmissionMeta | null = null;
  @Param completed: boolean = false;
  @Param launching: boolean = false;
  @Param available: boolean = false;
  @Param canMoveNext: boolean = false;
  @Param cooldownSeconds: number = 0;
  @Param launchError: string = '';
  @Event launch: (mode: GameplayMinigameMode) => void = () => {};
  @Event next: () => void = () => {};

  private launchLabel(): string {
    if (this.launching) { return '正在启动…'; }
    if (this.cooldownSeconds > 0) { return `${this.cooldownSeconds} 秒后可挑战`; }
    return this.config?.actionLabel || '开始挑战';
  }

  private recordDetails(): string {
    const score = this.meta?.score;
    const duration = this.meta?.durationMs;
    const details: string[] = [];
    if (score !== null && score !== undefined) { details.push(`${score} 分`); }
    if (duration !== null && duration !== undefined) { details.push(`${Math.round(duration / 100) / 10} 秒`); }
    return details.join(' · ');
  }

  @Builder
  private record() {
    Column({ space: 4 }) {
      Row({ space: 8 }) {
        Image($r('app.media.icon_check_circle')).width(18).height(18).fillColor($r('app.color.success'))
          .accessibilityLevel('no')
        Text(this.meta?.summary ? `已通关 · ${this.meta.summary}` : '已通关')
          .fontSize(16).fontWeight(600).fontColor($r('app.color.strong')).layoutWeight(1)
      }.width('100%').alignItems(VerticalAlign.Top)
      if (this.recordDetails().length > 0) {
        Text(this.recordDetails()).fontSize(14).fontColor($r('app.color.muted')).fontFeature("'tnum' 1")
      }
    }.width('100%').padding({ left: 8, right: 8 }).alignItems(HorizontalAlign.Start)
  }

  build() {
    Column({ space: 12 }) {
      if (this.completed) {
        this.record()
        if (this.config?.allowReplay || this.canMoveNext) {
          Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(8) } }) {
            if (this.config?.allowReplay) {
              StarwardMinigameAction({ label: this.launching ? '正在启动…' : '再次体验', compact: true,
                actionEnabled: this.available && !this.launching, action: () => this.launch('replay') })
            }
            if (this.canMoveNext) {
              StarwardMinigameAction({ label: '前往下一题', icon: $r('app.media.icon_arrow_right'), primary: true,
                compact: true, action: () => this.next() })
            }
          }.width('100%')
        }
      } else {
        StarwardMinigameAction({ label: this.launchLabel(), primary: true, stretch: true,
          actionEnabled: this.available && !this.launching && this.cooldownSeconds === 0,
          icon: $r('app.media.icon_game_controller'), action: () => this.launch('play') })
      }
      if (this.config === null || this.launchError.length > 0) {
        Text(this.config === null ? '当前挑战暂不可用。' : this.launchError).width('100%')
          .fontSize(14).fontColor($r('app.color.muted')).accessibilityDescription('小游戏启动状态')
      }
    }.id('gameplay-minigame-dock').width('100%').padding(12).alignItems(HorizontalAlign.Start)
      .border({ width: 1, color: $r('app.color.border_strong'), radius: STARWARD_RADIUS_PANEL })
      .borderRadius(STARWARD_RADIUS_PANEL).backgroundColor($r('app.color.glass_card_top'))
  }
}
