import { InlineError } from '../core/ErrorMessages';
import { PrimaryAction } from './PrimaryAction';
import { SecondaryAction } from './SecondaryAction';
import { StarwardModalBackdropState } from './StarwardGlassBackdrop';
import { STARWARD_SHEET_HEADER_MIN_HEIGHT, StarwardSheetHeader, StarwardSheetStyle } from './StarwardSheet';

/** This drawer introduces the hosted agreement; the platform owns consent. */
@ComponentV2
export struct StarwardPrivacySheet {
  @Consumer('starwardModalBackdrop') private modalBackdrop: StarwardModalBackdropState =
    new StarwardModalBackdropState();
  @Param visible: boolean = false;
  @Param busy: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param hasInvite: boolean = false;
  @Event cancelInvite: () => void = () => {};
  @Param cleanupFailed: boolean = false;
  @Event retryCleanup: () => void = () => {};
  @Param error: string = '';
  @Param viewportHeight: number = 640;
  @Param leftInset: number = 0;
  @Param rightInset: number = 0;
  @Param bottomInset: number = 0;
  @Event continueConsent: () => void = () => {};
  @Event openPolicy: () => void = () => {};
  @BuilderParam anchor: () => void;
  private readonly sheetStyle: StarwardSheetStyle = new StarwardSheetStyle();
  private readonly backdropOwner: Object = new Object();
  private active: boolean = false;

  aboutToAppear(): void { this.active = true; }

  aboutToDisappear(): void {
    this.active = false;
    this.modalBackdrop.hide(this.backdropOwner);
  }

  private bodyHeightLimit(): number {
    const height = Number.isFinite(this.viewportHeight) && this.viewportHeight > 0 ? this.viewportHeight : 640;
    return Math.max(60, height * 0.76 - STARWARD_SHEET_HEADER_MIN_HEIGHT);
  }

  @Builder
  private consentControls() {
    Column({ space: 12 }) {
      Text('请阅读《赴星之约隐私政策》，并在系统提示中完成选择。同意后即可登录。')
        .fontSize(15).lineHeight('25.5fp').fontColor($r('app.color.muted')).width('100%')
      InlineError({ message: this.error, fieldId: 'privacy-gate-error' })
      if (this.cleanupFailed) {
        SecondaryAction({ label: '重试清理登录状态', nodeId: 'privacy-cleanup-retry',
          reducedMotion: this.reducedMotion, action: () => this.retryCleanup() })
      }
      Row({ space: 12 }) {
        SecondaryAction({ label: '隐私政策', nodeId: 'privacy-gate-policy', tone: 'soft', fullWidth: true,
          minHeight: 48, horizontalInset: 8, actionEnabled: !this.busy, reducedMotion: this.reducedMotion,
          action: () => this.openPolicy() }).layoutWeight(4)
        PrimaryAction({ label: this.busy ? '正在打开…' : '继续', nodeId: 'privacy-continue', minHeight: 48,
          horizontalInset: 8, fontSize: 15, weight: 500, actionEnabled: !this.busy, reducedMotion: this.reducedMotion,
          action: () => this.continueConsent() }).layoutWeight(5)
      }.width('100%').margin({ top: 4 })
      if (this.hasInvite) {
        SecondaryAction({ label: '取消邀请', nodeId: 'privacy-invite-cancel', textColor: $r('app.color.muted'),
          reducedMotion: this.reducedMotion, action: () => this.cancelInvite() })
      }
    }.width('100%').constraintSize({ maxWidth: 440 }).alignItems(HorizontalAlign.Start)
      .padding({ top: 16, left: 24 + this.leftInset, right: 24 + this.rightInset, bottom: 26 + this.bottomInset })
  }

  @Builder
  private body() {
    Column() {
      StarwardSheetHeader({ title: '隐私保护', titleId: 'privacy-gate-heading', dismissible: false,
        leftInset: this.leftInset, rightInset: this.rightInset })
      Scroll() {
        this.consentControls()
      }.width('100%').height(LayoutPolicy.wrapContent).constraintSize({ maxHeight: this.bodyHeightLimit() })
        .align(Alignment.Top).scrollBar(BarState.Auto)
    }.id('privacy-gate-sheet').width('100%')
  }

  build() {
    Stack() {
      this.anchor()
    }.width('100%').height('100%').bindSheet(this.visible, this.body, this.sheetStyle.apply({
      height: SheetSize.FIT_CONTENT, preferType: SheetType.BOTTOM,
      maskColor: Color.Transparent, enableOutsideInteractive: false,
      onWillAppear: () => {
        if (this.active && this.visible) { this.modalBackdrop.show(this.backdropOwner); }
      },
      onWillDismiss: (action: DismissSheetAction): void => {
        // A mask tap, swipe, or Back cannot bypass the agreement. The owner closes it after verification.
        if (!this.visible) { action.dismiss(); }
      },
      onDisappear: () => this.modalBackdrop.hide(this.backdropOwner)
    }))
  }
}
