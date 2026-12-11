import { accessibility } from '@kit.AccessibilityKit';
import { common } from '@kit.AbilityKit';
import { UIUtils } from '@kit.ArkUI';
import { GameplayAnswerToastMessage } from '../GameplayAnswerToastState';
import { StarwardGameplayPill } from './StarwardGameplayPill';

@ComponentV2
export struct StarwardAnswerToast {
  @Require @Param toast: GameplayAnswerToastMessage;
  @Require @Param maxWidth: number;
  @Param reducedMotion: boolean = true;
  @Event dismiss: (id: number) => void = () => {};
  @Local private lightScale: number = 1;
  @Local private bodyWidth: number = 0;

  private spokenMessage(): string { return `验证未通过，${this.toast.message}`; }

  private announce(): void {
    try {
      if (!accessibility.isScreenReaderOpenSync()) { return; }
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
      if (!context) { return; }
      const event = new accessibility.EventInfo('announceForAccessibilityNotInterrupt', context.abilityInfo.bundleName, 'common');
      event.textAnnouncedForAccessibility = this.spokenMessage();
      void accessibility.sendAccessibilityEvent(event).catch(() => {});
    } catch {
      // Active announcements are optional. The capsule remains readable and actionable.
    }
  }

  @Monitor('reducedMotion')
  private syncLight(): void {
    const remaining: number = Math.max(0, Math.min(this.toast.duration, this.toast.expiresAt - Date.now()));
    this.getUIContext().animateTo({ duration: this.reducedMotion ? 0 : remaining, curve: Curve.Linear },
      () => UIUtils.applySync(() => { this.lightScale = this.reducedMotion ? 1 : 0; }));
  }

  @Builder
  private insignia() {
    Stack({ alignContent: Alignment.Center }) {
      Ellipse().width(28).height(12).fill(Color.Transparent).stroke($r('app.color.danger'))
        .strokeWidth(1).opacity(0.7).rotate({ angle: -14 })
      Image($r('app.media.icon_warning_fill')).width(15).height(15).fillColor($r('app.color.danger'))
    }.width(30).height(30).flexShrink(0).accessibilityLevel('no-hide-descendants')
  }

  @Builder
  private lifeline() {
    Column().width(Math.max(0, this.bodyWidth - 32)).height(2).borderRadius(1).backgroundColor($r('app.color.danger'))
      .scale({ x: this.lightScale, y: 1, centerX: '50%' }).opacity(0.7)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }

  build() {
    StarwardGameplayPill({ nodeId: 'gameplay-answer-toast', spokenLabel: `${this.spokenMessage()}，关闭提示`,
      edge: $r('app.color.danger_border'), maxWidth: this.maxWidth, reducedMotion: this.reducedMotion,
      activate: () => this.dismiss(this.toast.id) }) {
      Column() {
        Row({ space: 8 }) {
          this.insignia()
          Text(this.toast.message).id('gameplay-answer-toast-message').flexShrink(1).fontSize(14).lineHeight('20fp')
            .fontWeight(FontWeight.Medium).fontColor($r('app.color.strong'))
        }.width(LayoutPolicy.wrapContent).constraintSize({ maxWidth: this.maxWidth })
          .padding({ top: 6, right: 16, bottom: 4, left: 10 })
          .onAreaChange((_previous: Area, area: Area) => {
            const width: number = Number(area.width);
            if (width > 0 && width !== this.bodyWidth) { this.bodyWidth = width; }
          })
        this.lifeline()
      }.width(LayoutPolicy.wrapContent).padding({ bottom: 2 }).onAppear(() => {
        this.syncLight();
        this.announce();
      })
    }
  }
}
