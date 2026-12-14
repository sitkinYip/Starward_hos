import { common } from '@kit.AbilityKit';
import { accessibility } from '@kit.AccessibilityKit';
import { PrimaryAction } from './PrimaryAction';

/** Native dialogs provide the modal behavior. This layout provides the floating ceremony. */
@ComponentV2
export struct StarwardCelebrationLayout {
  @Require @Param nodeId: string;
  @Require @Param actionLabel: string;
  @Require @Param actionWidth: number;
  @Require @Param viewportWidth: number;
  @Require @Param maxHeight: number;
  @Require @Param announcement: string;
  @Param reducedMotion: boolean = true;
  @BuilderParam stage: () => void;
  @BuilderParam copy: () => void;
  @Event acknowledge: () => void = () => {};

  private announce(): void {
    try {
      if (!accessibility.isScreenReaderOpenSync()) { return; }
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
      if (!context) { return; }
      const event = new accessibility.EventInfo('announceForAccessibilityNotInterrupt', context.abilityInfo.bundleName, 'common');
      event.textAnnouncedForAccessibility = this.announcement;
      void accessibility.sendAccessibilityEvent(event).catch(() => {});
    } catch {
      // The native modal still exposes its text and its focused button.
    }
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        this.stage()
        Stack() {
          this.copy()
        }.width('100%').constraintSize({ maxWidth: 384 })
          .padding({ top: 12, bottom: 12, left: 16, right: 16 })
          .radialGradient({ center: ['50%', '50%'], radius: '58%',
            colors: [[$r('app.color.burst_glow_card'), 0], [$r('app.color.burst_glow_card_clear'), 1]] })
        PrimaryAction({ label: this.actionLabel, nodeId: this.nodeId + '-ack', fullWidth: false,
          minWidth: Math.min(this.actionWidth, Math.max(1, this.viewportWidth - 32)), maxWidth: '100%',
          minHeight: 48, horizontalInset: 28, weight: 700, reducedMotion: this.reducedMotion,
          initialFocus: true, action: () => this.acknowledge() })
      }.width('100%').alignItems(HorizontalAlign.Center).padding({ top: 34, bottom: 32, left: 16, right: 16 })
    }.id(this.nodeId + '-scroll').width(this.viewportWidth).constraintSize({ maxHeight: Math.max(1, this.maxHeight) })
      .align(Alignment.Top).scrollBar(BarState.Auto).onAppear(() => this.announce())
  }
}
