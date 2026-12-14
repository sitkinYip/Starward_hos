import { starwardTextShadow } from '../core/StarwardLighting';
import { StarwardCelebrationLayout } from './StarwardCelebrationLayout';
import { celebrationMotionAllowed } from './StarwardCelebrationLight';
import { StarwardCompletionStage } from './StarwardCompletionStage';

@ComponentV2
export struct StarwardCombinationNotice {
  @Require @Param completedCount: number;
  @Require @Param hasResults: boolean;
  @Require @Param maxHeight: number;
  @Require @Param viewportWidth: number;
  @Param finale: boolean = false;
  @Param motionEnabled: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event acknowledge: () => void = () => {};

  private nodeId(): string { return this.finale ? 'gameplay-finale-notice' : 'gameplay-combination-notice'; }
  private title(): string { return this.finale ? '所有迷雾已经消散' : '组合谜题全部破解'; }
  private detail(): string {
    return this.finale ? '最终契约已经达成。接下来将依次揭示通关线索与旅程出口。' :
      `你已完成本次组合中的 ${this.completedCount} 道谜题。`;
  }

  @Builder
  private stage() {
    StarwardCompletionStage({ stageWidth: Math.max(1, Math.min(268, this.viewportWidth - 32)), nodeId: this.nodeId(),
      count: this.completedCount, finale: this.finale,
      motionEnabled: celebrationMotionAllowed(this.motionEnabled, this.reducedMotion) })
  }

  @Builder
  private copy() {
    Column({ space: 8 }) {
      Text(this.title()).id(this.nodeId() + '-title').width('100%')
        .fontSize(this.viewportWidth <= 360 ? 30 : 32).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.strong')).textAlign(TextAlign.Center).lineBreakStrategy(LineBreakStrategy.BALANCED)
        .textShadow(this.finale ? starwardTextShadow(this.getUIContext(),
          { radiusVp: 14, color: $r('app.color.reward_glow') }) : undefined)
      Text(this.detail()).id(this.nodeId() + '-detail').constraintSize({ maxWidth: 320 })
        .fontSize(15).lineHeight('24fp').fontColor($r('app.color.text')).textAlign(TextAlign.Center)
    }.width('100%').alignItems(HorizontalAlign.Center)
  }

  build() {
    Column() {
      StarwardCelebrationLayout({ nodeId: this.nodeId(),
        actionLabel: this.finale ? '揭示最终线索' : this.hasResults ? '查看组合结果' : '知晓了', actionWidth: 168,
        viewportWidth: this.viewportWidth, maxHeight: this.maxHeight, reducedMotion: this.reducedMotion,
        announcement: this.title() + '。' + this.detail(),
        stage: () => { this.stage(); }, copy: () => { this.copy(); }, acknowledge: () => this.acknowledge() })
    }.id(this.nodeId()).width(this.viewportWidth)
  }
}
