import { StarwardLoadingStage } from './StarwardLoadingStage';
import { PrimaryAction } from './PrimaryAction';
import { SecondaryAction } from './SecondaryAction';
import { StarwardGlassCard } from './StarwardGlassCard';
import { STARWARD_RADIUS_ROUND } from '../core/StarwardRadii';

@ComponentV2
export struct StarwardAssignmentRequest {
  @Require @Param loadingId: string;
  @Require @Param loadingLabel: string;
  @Param message: string = '';
  @Param displayFont: string = 'serif';
  @Param motionEnabled: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param fullScreen: boolean = false;
  @Param topInset: number = 0;
  @Param bottomInset: number = 0;
  @Param retryable: boolean = false;
  @Event retry: () => void = () => {};
  @Event returnHome: () => void = () => {};

  @Builder
  private loading() {
    StarwardLoadingStage({
      stateId: this.loadingId,
      title: '下一段冒险，正在苏醒',
      status: this.loadingLabel,
      hint: '循着微光，走进故事的另一面。',
      fullScreen: this.fullScreen,
      topInset: this.topInset,
      bottomInset: this.bottomInset,
      motionEnabled: this.motionEnabled
    })
  }

  @Builder
  private failure() {
    Column({ space: 10 }) {
      Stack() {
        Image($r('app.media.icon_warning')).width(22).height(22).fillColor($r('app.color.danger'))
      }.width(38).height(38).borderRadius(STARWARD_RADIUS_ROUND).backgroundColor($r('app.color.danger_surface'))
        .accessibilityLevel('no-hide-descendants')
      Text('暂时无法打开旅程').fontFamily(this.displayFont).fontSize(20).lineHeight('28fp')
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.strong')).textAlign(TextAlign.Center)
        .lineBreakStrategy(LineBreakStrategy.BALANCED)
      Text(this.message).id('error-message').fontSize(14).lineHeight('24fp')
        .fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
      Column({ space: 4 }) {
        if (this.retryable) {
          PrimaryAction({ label: '重新尝试', nodeId: 'request-retry', minHeight: 46, fontSize: 14,
            weight: 500, reducedMotion: this.reducedMotion, action: () => this.retry() })
        }
        SecondaryAction({ label: '回到首页', nodeId: 'error-return-home', fullWidth: true,
          reducedMotion: this.reducedMotion, action: () => this.returnHome() })
      }.width('100%').constraintSize({ maxWidth: 224 }).margin({ top: 6 })
    }.width('100%').padding({ left: 19, right: 19, top: 21, bottom: 13 })
  }

  build() {
    Column() {
      if (this.message.length > 0) {
        Column() {
          StarwardGlassCard({ tone: 'danger', clipContent: false }) { this.failure() }
        }.width('100%').constraintSize({ maxWidth: 360 })
      } else {
        this.loading()
      }
    }.id('assignment-request-state').width('100%')
      .height(this.fullScreen && this.message.length === 0 ? '100%' : undefined).alignItems(HorizontalAlign.Center)
  }
}
