import { GameplayAnswerBlock } from '../../../business/GameplayRules';
import { StarwardGameplayPill } from './StarwardGameplayPill';
import { questionBlockIcon } from './StarwardQuestFeedback';

@ComponentV2
export struct StarwardPenaltyPill {
  @Require @Param notice: GameplayAnswerBlock;
  @Require @Param maxWidth: number;
  @Param reducedMotion: boolean = true;
  @Event returnToQuestion: () => void = () => {};

  build() {
    StarwardGameplayPill({ nodeId: 'gameplay-penalty-sticky',
      spokenLabel: `${this.notice.message}，返回题卡顶部`,
      edge: this.notice.kind === 'cooldown' ? $r('app.color.frost_border') : $r('app.color.seal_border'),
      maxWidth: this.maxWidth, reducedMotion: this.reducedMotion, activate: () => this.returnToQuestion() }) {
      Row({ space: 8 }) {
        Image(questionBlockIcon(this.notice.kind)).width(16).height(16).flexShrink(0)
          .fillColor(this.notice.kind === 'cooldown' ? $r('app.color.accent_text') : $r('app.color.danger'))
          .accessibilityLevel('no')
        Text(this.notice.message).id('gameplay-penalty-sticky-message').flexShrink(1).fontSize(13).lineHeight('19fp')
          .fontFeature("'tnum' 1").fontWeight(FontWeight.Medium).fontColor($r('app.color.strong'))
      }.constraintSize({ minHeight: 42, maxWidth: this.maxWidth })
        .padding({ top: 6, right: 14, bottom: 6, left: 14 })
    }
  }
}
