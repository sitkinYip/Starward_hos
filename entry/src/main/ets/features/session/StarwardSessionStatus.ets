import { StarwardLoadingStage } from '../../ui/primitives/StarwardLoadingStage';
import { PrimaryAction } from '../../ui/primitives/PrimaryAction';
import { SecondaryAction } from '../../ui/primitives/SecondaryAction';

@ComponentV2
export struct StarwardSessionStatus {
  @Param restoring: boolean = true;
  @Param message: string = '';
  @Param displayFont: string = 'serif';
  @Param viewport: number = 640;
  @Param safeTop: number = 0;
  @Param safeBottom: number = 0;
  @Param motionEnabled: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param hasInvite: boolean = false;
  @Event cancelInvite: () => void = () => {};
  @Event retry: () => void = () => {};
  @Event useLogin: () => void = () => {};

  @Builder
  private recoveryActions() {
    Column({ space: 8 }) {
      PrimaryAction({ label: '重新尝试', nodeId: this.restoring ? 'session-restore-retry' : 'session-signout-retry',
        minHeight: 48, fontSize: 14, reducedMotion: this.reducedMotion, action: () => this.retry() })
      if (this.restoring) {
        SecondaryAction({ label: '重新登录', nodeId: 'session-use-login', fullWidth: true,
          reducedMotion: this.reducedMotion, action: () => this.useLogin() })
      }
      if (this.hasInvite) {
        SecondaryAction({ label: '取消邀请', nodeId: 'session-invite-cancel', fullWidth: true,
          textColor: $r('app.color.muted'), reducedMotion: this.reducedMotion, action: () => this.cancelInvite() })
      }
    }.width('100%').constraintSize({ maxWidth: 280 }).margin({ top: 4 })
  }

  build() {
    Stack() {
      if (this.restoring && this.message.length === 0) {
        StarwardLoadingStage({
          stateId: 'session-restoring',
          title: '拾起你的冒险足迹',
          status: '正在读取冒险者资料…',
          hint: '每一段走过的路，都有星光记得。',
          motionEnabled: this.motionEnabled,
          topInset: this.safeTop,
          bottomInset: this.safeBottom
        })
      } else {
        Scroll() {
          Column({ space: 16 }) {
            Text(this.restoring ? '暂时无法恢复登录' :
              (this.message.length === 0 ? '正在退出登录…' : '暂时无法退出登录'))
              .fontFamily(this.displayFont).fontSize(24).lineHeight('34.8fp').fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.strong')).textAlign(TextAlign.Center)
              .lineBreakStrategy(LineBreakStrategy.BALANCED)
            if (this.message.length > 0) {
              Text(this.message).fontSize(14).lineHeight('23.8fp')
                .fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
              this.recoveryActions()
            }
          }.id(this.restoring ? 'session-restore-error' :
            (this.message.length === 0 ? 'session-signout' : 'session-signout-error'))
            .width('100%').constraintSize({ minHeight: this.viewport, maxWidth: 440 })
            .justifyContent(FlexAlign.Center)
            .padding({ top: 24, bottom: 24 + this.safeBottom, left: 20, right: 20 })
        }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
      }
    }.width('100%').height('100%')
  }
}
