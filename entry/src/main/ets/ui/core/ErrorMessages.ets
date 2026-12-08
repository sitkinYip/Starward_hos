import { SecondaryAction } from '../primitives/SecondaryAction';
import { StarwardGlassCard } from '../primitives/StarwardGlassCard';
import { STARWARD_RADIUS_CONTROL } from './StarwardRadii';

/** Reactive error presentation: @Param keeps empty-to-error and retry updates observable. */
@ComponentV2
export struct InlineError {
  @Param message: string = '';
  @Param fieldId: string = 'validation-message';

  build() {
    if (this.message.length > 0) {
      Text(this.message).id(this.fieldId).fontSize(13).lineHeight('22.1fp')
        .fontColor($r('app.color.danger_strong')).width('100%').accessibilityText(this.message)
    }
  }
}

@ComponentV2
export struct ErrorNotice {
  @Param message: string = '';
  @Param messageId: string = 'error-message';
  @Param retryable: boolean = false;
  @Param topMargin: number = 0;
  @Param showReturn: boolean = false;
  @Param returnLabel: string = '回到首页';
  @Param reducedMotion: boolean = true;
  @Event retry: () => void = () => {};
  @Event returnHome: () => void = () => {};

  build() {
    if (this.message.length > 0) {
      Column({ space: 4 }) {
        Text(this.message).id(this.messageId).fontSize(14).lineHeight('23.8fp')
          .fontColor($r('app.color.danger_strong')).width('100%').accessibilityText(this.message)
        if (this.retryable || this.showReturn) {
          Row({ space: 8 }) {
            if (this.retryable) {
              SecondaryAction({ label: '重新尝试', nodeId: 'request-retry', horizontalInset: 10,
                reducedMotion: this.reducedMotion, action: () => this.retry() })
            }
            if (this.showReturn) {
              SecondaryAction({ label: this.returnLabel, nodeId: 'error-return-home', horizontalInset: 10,
                textColor: $r('app.color.muted'), reducedMotion: this.reducedMotion, action: () => this.returnHome() })
            }
          }.width('100%')
        }
      }.width('100%').alignItems(HorizontalAlign.Start).margin({ top: this.topMargin })
    }
  }
}

/** A page or section has no usable result from its primary read. */
@ComponentV2
export struct ReadFailureCard {
  @Require @Param message: string;
  @Param nodeId: string = 'read-error';
  @Param messageId: string = 'error-message';
  @Param retryId: string = 'request-retry';
  @Param retryable: boolean = true;
  @Param showReturn: boolean = false;
  @Param returnLabel: string = '回到首页';
  @Param reducedMotion: boolean = true;
  @Event retry: () => void = () => {};
  @Event returnHome: () => void = () => {};

  @Builder
  private content() {
    Column({ space: 12 }) {
      Text(this.message).id(this.messageId).fontSize(14).lineHeight('23.8fp')
        .fontColor($r('app.color.danger_strong')).width('100%')
      if (this.retryable || this.showReturn) {
        Row({ space: 8 }) {
          if (this.retryable) {
            SecondaryAction({ label: '重新尝试', nodeId: this.retryId, tone: 'outlined', fontSize: 13,
              horizontalInset: 14, reducedMotion: this.reducedMotion, action: () => this.retry() })
          }
          if (this.showReturn) {
            SecondaryAction({ label: this.returnLabel, nodeId: 'error-return-home', fontSize: 13, horizontalInset: 14,
              textColor: $r('app.color.muted'), reducedMotion: this.reducedMotion, action: () => this.returnHome() })
          }
        }.width('100%')
      }
    }.id(this.nodeId).width('100%').alignItems(HorizontalAlign.Start).padding(15)
  }

  build() {
    if (this.message.length > 0) {
      StarwardGlassCard({ tone: 'danger', radius: STARWARD_RADIUS_CONTROL }) { this.content() }
    }
  }
}
