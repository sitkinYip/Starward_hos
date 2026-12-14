import { curves, UIUtils } from '@kit.ArkUI';
import { starwardTextShadow } from '../../../ui/core/StarwardLighting';
import { StarwardCelebrationLayout } from '../../../ui/primitives/StarwardCelebrationLayout';
import { celebrationMotionAllowed } from '../../../ui/primitives/StarwardCelebrationLight';
import { StarwardRankCrest } from './StarwardRankCrest';

@ComponentV2
struct RankUpCopy {
  @Require @Param rankName: string;
  @Require @Param detail: string;
  @Require @Param headingSize: number;
  @Require @Param motionEnabled: boolean;
  @Local private revealed: boolean = false;

  private play(): void {
    if (!this.motionEnabled) {
      this.revealed = true;
      return;
    }
    this.getUIContext().animateTo({ delay: 140, duration: 460,
      curve: curves.cubicBezierCurve(0.16, 1, 0.3, 1) },
      () => UIUtils.applySync(() => { this.revealed = true; }));
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 6 }) {
        Polygon().points([[6, 0], [7.6, 4.4], [12, 6], [7.6, 7.6], [6, 12],
          [4.4, 7.6], [0, 6], [4.4, 4.4]]).width(12).height(12)
          .fill($r('app.color.reward')).strokeWidth(0).accessibilityLevel('no')
        Text('等级突破').fontSize(12).fontWeight(FontWeight.Bold).letterSpacing(0.96)
          .fontColor($r('app.color.celebration_gold_text'))
      }.id('gameplay-rank-up-badge').padding({ top: 5, bottom: 5, left: 14, right: 14 })
        .backgroundColor($r('app.color.reward_soft'))
        .border({ width: 1, color: $r('app.color.reward_border'), radius: 999 })
      Text(this.rankName).id('gameplay-rank-up-title').width('100%')
        .fontSize(this.headingSize).fontWeight(FontWeight.Bold).fontColor($r('app.color.strong'))
        .textShadow(starwardTextShadow(this.getUIContext(), { radiusVp: 16, color: $r('app.color.reward_glow') }))
        .textAlign(TextAlign.Center).wordBreak(WordBreak.BREAK_WORD).lineBreakStrategy(LineBreakStrategy.BALANCED)
      Text(this.detail).id('gameplay-rank-up-detail').width('100%')
        .fontSize(15).lineHeight('24fp').fontFeature("'tnum' 1")
        .fontColor($r('app.color.text')).textAlign(TextAlign.Center)
    }.width('100%').alignItems(HorizontalAlign.Center)
      .opacity(this.motionEnabled && !this.revealed ? 0 : 1)
      .translate({ y: this.motionEnabled && !this.revealed ? 14 : 0 })
      .onAppear(() => this.play())
  }
}

@ComponentV2
export struct StarwardRankUpDialog {
  @Require @Param rankOrder: number;
  @Require @Param rankName: string;
  @Require @Param maxHeight: number;
  @Require @Param viewportWidth: number;
  @Param motionEnabled: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event acknowledge: () => void = () => {};

  private compact(): boolean { return this.viewportWidth <= 620; }
  private stageSize(): number { return Math.max(1, Math.min(this.compact() ? 228 : 252, (this.viewportWidth - 32) / 1.32)); }
  private detail(): string { return 'Lv.' + this.rankOrder + ' · 新的冒险等级已经生效'; }

  @Builder
  private stage() {
    StarwardRankCrest({ rankOrder: this.rankOrder, stageSize: this.stageSize(),
      badgeSize: Math.min(this.compact() ? 74 : 82, this.stageSize() * 0.36),
      motionEnabled: celebrationMotionAllowed(this.motionEnabled, this.reducedMotion) })
  }

  @Builder
  private copy() {
    RankUpCopy({ rankName: this.rankName, detail: this.detail(), headingSize: this.compact() ? 32 : 36,
      motionEnabled: celebrationMotionAllowed(this.motionEnabled, this.reducedMotion) })
  }

  build() {
    Column() {
      StarwardCelebrationLayout({ nodeId: 'gameplay-rank-up', actionLabel: '继续冒险', actionWidth: 184,
        viewportWidth: this.viewportWidth, maxHeight: this.maxHeight, reducedMotion: this.reducedMotion,
        announcement: '等级突破。' + this.rankName + '。' + this.detail(),
        stage: () => { this.stage(); }, copy: () => { this.copy(); }, acknowledge: () => this.acknowledge() })
    }.id('gameplay-rank-up').width(this.viewportWidth)
  }
}
