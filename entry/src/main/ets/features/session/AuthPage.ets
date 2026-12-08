import { autoFillManager } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { AppPreferencesState } from '../../app/AppPreferencesState';
import { environmentLabel } from '../../app/AppShellServices';
import { AppEnvironment } from '../../platform/AppEnvironment';
import { LaunchRoutes } from '../../platform/routing/LaunchRoutes';
import { InlineError } from '../../ui/core/ErrorMessages';
import { LabeledInput } from '../../ui/primitives/LabeledInput';
import { PrimaryAction } from '../../ui/primitives/PrimaryAction';
import { SecondaryAction } from '../../ui/primitives/SecondaryAction';
import { StarwardAccountSheet } from '../../ui/primitives/StarwardAccountSheet';
import { StarwardGlassCard } from '../../ui/primitives/StarwardGlassCard';
import { StarwardTitleSurface } from '../../ui/core/StarwardMaterial';
import { StarwardSessionStatus } from './StarwardSessionStatus';
import { StarwardStarRingEmblem } from '../../ui/primitives/StarwardStarRingEmblem';
import { StarwardThemePicker } from '../../ui/primitives/StarwardThemePicker';
import { NfcInviteCoordinator } from '../NfcInviteCoordinator';
import { AppSessionViewModel } from '../AppSessionViewModel';
import { AuthFormState } from './AuthFormState';

export const AUTH_TITLE_HEIGHT: number = 92;

export function authTitleVisible(gate: string): boolean { return gate === 'login' || gate === 'password'; }

@Builder
export function starwardAuthBrand() {
  Row({ space: 8 }) {
    Image($r('app.media.starward_mark')).width(34).height(34).objectFit(ImageFit.Contain).accessibilityLevel('no')
    Text('赴星之约').fontSize(16).lineHeight('24fp').fontWeight(FontWeight.Bold)
      .fontColor($r('app.color.strong')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
  }.accessibilityText('赴星之约')
}

@ComponentV2
export struct AuthTitle {
  @Require @Param preferences: AppPreferencesState;
  @Require @Param mode: string;
  @Require @Param topInset: number;
  @Require @Param leftInset: number;
  @Require @Param rightInset: number;
  @Param reducedMotion: boolean = true;

  @Builder
  private authHeader() {
    Row() {
      starwardAuthBrand()
      Blank()
      StarwardThemePicker({ preferences: this.preferences })
      if (AppEnvironment.showEnvironmentDiagnostics) {
        Text(environmentLabel(this.mode)).id('environment-badge')
          .fontSize(8).lineHeight('10fp').fontColor($r('app.color.subtle')).position({ x: 0, y: 77 })
      }
    }.width('100%').height(92).padding({ left: this.leftInset, right: this.rightInset })
  }

  build() {
    StarwardTitleSurface({ titleHeight: AUTH_TITLE_HEIGHT, horizontalGutter: 18, topInset: this.topInset,
      reducedMotion: this.reducedMotion, titleContent: () => { this.authHeader() } })
  }
}

@ComponentV2
struct AuthStory {
  @Require @Param topInset: number;
  @Require @Param bottomInset: number;
  @Param motionEnabled: boolean = false;
  @Env(ReadonlyEnvKey.WINDOW_SIZE) private windowSize: window.SizeInVP;

  build() {
    Column({ space: 12 }) {
      StarwardStarRingEmblem({ diameter: this.authEmblemDiameter(), motionEnabled: this.motionEnabled,
        slowOrbit: true })
      Text('赴星之约').fontSize(30).lineHeight('36fp').fontWeight(FontWeight.Bold).letterSpacing(2.4)
        .fontColor($r('app.color.strong')).textAlign(TextAlign.Center)
    }.id('auth-star-ring-hero').width('100%')
  }

  private authEmblemDiameter(): number {
    // 星环使用键盘避让前的窗口高度，输入时保持原尺寸。
    const contentHeight = this.windowSize.height - this.topInset - this.bottomInset - AUTH_TITLE_HEIGHT;
    return Math.min(140, Math.max(56, contentHeight * 0.22));
  }
}

@ComponentV2
export struct AuthPrivacyBackdrop {
  @Require @Param topInset: number;
  @Require @Param bottomInset: number;
  @Require @Param leftInset: number;
  @Require @Param rightInset: number;
  @Param foreground: boolean = false;
  @Param reducedMotion: boolean = true;

  @Builder
  private privacyBrand() {
    starwardAuthBrand()
  }

  build() {
    Column() {
      StarwardTitleSurface({ titleHeight: 92, topInset: this.topInset, reducedMotion: this.reducedMotion,
        titleContent: () => { this.privacyBrand() } })
      Column() {
        AuthStory({ topInset: this.topInset, bottomInset: this.bottomInset, motionEnabled: this.foreground && !this.reducedMotion })
      }.width('100%').constraintSize({ maxWidth: 440 })
        .padding({ left: 20 + this.leftInset, right: 20 + this.rightInset })
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }
}

@ComponentV2
export struct AuthSessionStatus {
  @Require @Param vm: AppSessionViewModel;
  @Require @Param invite: NfcInviteCoordinator;
  @Require @Param topInset: number;
  @Require @Param bottomInset: number;
  @Param foreground: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event cancelInvite: () => void = () => {};
  @Event signOut: () => void = () => {};
  @Env(ReadonlyEnvKey.WINDOW_SIZE) private windowSize: window.SizeInVP;

  build() {
    StarwardSessionStatus({
      restoring: this.vm.gate === 'restoring' || this.vm.gate === 'restore-error',
      message: this.vm.gate === 'restore-error' || this.vm.gate === 'signout-error' ? this.vm.error : '',
      hasInvite: this.invite.active(), cancelInvite: () => this.cancelInvite(),
      displayFont: 'sans-serif', viewport: this.windowSize.height, safeTop: this.topInset,
      safeBottom: this.bottomInset, motionEnabled: this.foreground && !this.reducedMotion,
      reducedMotion: this.reducedMotion,
      retry: () => {
        if (this.vm.gate === 'restore-error') { void this.vm.restoreSession(); }
        else if (this.vm.gate === 'signout-error') { this.signOut(); }
      }, useLogin: () => this.signOut()
    })
  }
}

@ComponentV2
export struct AuthPage {
  @Require @Param vm: AppSessionViewModel;
  @Require @Param form: AuthFormState;
  @Require @Param invite: NfcInviteCoordinator;
  @Require @Param preferences: AppPreferencesState;
  @Require @Param topInset: number;
  @Require @Param bottomInset: number;
  @Require @Param leftInset: number;
  @Require @Param rightInset: number;
  @Param foreground: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param keyboardVisible: boolean = false;
  @Event loginAllowed: () => boolean = () => false;
  @Event passwordSaveAllowed: () => boolean = () => false;
  @Event authForegroundAllowed: () => boolean = () => false;
  @Event advanceInvite: () => void = () => {};
  @Event cancelInvite: () => void = () => {};
  @Event signOut: () => void = () => {};
  @Event logout: () => void = () => {};
  @Event openPrivacyPolicy: () => void = () => {};
  @Env(ReadonlyEnvKey.WINDOW_SIZE) private windowSize: window.SizeInVP;

  private async submitLogin(): Promise<void> {
    if (this.vm.busy || this.vm.gate !== 'login' || !this.loginAllowed()) { return; }
    const epoch: number = this.form.beginLoginFeedback();
    LaunchRoutes.deferred.supersede();
    await this.invite.submitLogin(this.vm, this.form.account, this.form.password, () => {
      if (AppEnvironment.production && this.passwordSaveAllowed()) {
        // 登录回调同步读取输入节点，必须早于登录表单卸载。
        autoFillManager.requestAutoSave(this.getUIContext());
      }
    });
    this.advanceInvite();
    if (this.authForegroundAllowed() && this.vm.gate === 'login' && this.vm.loginNetworkError) {
      this.form.showLoginError(epoch, () => this.getUIContext(), this.vm.error, this.bottomInset);
    }
  }

  @Builder
  login() {
    Column() {
      Column({ space: 16 }) {
        LabeledInput({ label: '登录账号', placeholder: '你的冒险者账号', fieldId: 'account',
          inputType: AppEnvironment.production ? InputType.USER_NAME : InputType.Normal,
          enableAutoFill: AppEnvironment.production && this.foreground && !this.invite.isCardPassword(this.form.password),
          value: this.form.account, disabled: this.vm.busy,
          changed: (value: string) => this.form.editAccount(this.vm, this.invite, value) })
        LabeledInput({ label: '密码', placeholder: '输入通行密语', fieldId: 'password', value: this.form.password,
          inputType: InputType.Password,
          enableAutoFill: AppEnvironment.production && this.foreground && !this.invite.isCardPassword(this.form.password),
          disabled: this.vm.busy, changed: (value: string) => this.form.editPassword(this.vm, this.invite, value) })
        if (!this.vm.loginNetworkError) {
          InlineError({ message: this.vm.error, fieldId: 'error-message' })
        }
        PrimaryAction({ label: this.vm.busy ? '正在打开故事…' : '进入冒险', arrow: true, letterSpacing: 0.96,
          reducedMotion: this.reducedMotion,
          actionEnabled: !this.vm.busy && this.vm.mode !== 'unavailable',
          action: () => { void this.submitLogin(); } })
      }.width('100%')
      StarwardAccountSheet({ visible: this.form.showHelp, $visible: (visible: boolean) => { this.form.showHelp = visible; },
        title: '还没有账号，或忘记了密码？', sheetHeight: SheetSize.FIT_CONTENT, preferType: SheetType.BOTTOM,
        closeId: 'login-help-close', leftInset: this.leftInset, rightInset: this.rightInset,
        anchor: () => { this.loginHelpLink() }, content: () => { this.loginHelpContent() }
      }).width('100%').margin({ top: 12 })
      if (this.form.showRetapHint && !this.invite.active()) {
        Text('安装完成后，请再次碰一下邀请卡').id('invite-retap').fontSize(13).fontColor($r('app.color.muted'))
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private loginHelpLink() {
    SecondaryAction({ label: '还没有账号，或忘记了密码？', nodeId: 'login-help', fullWidth: true, fontSize: 12,
      textColor: $r('app.color.muted'), reducedMotion: this.reducedMotion, action: () => { this.form.showHelp = true; } })
  }

  @Builder
  private loginHelpContent() {
    Column() {
      Text('账号由游戏管理员提供，暂不开放注册。忘记密码时，请联系游戏管理员重置。')
        .fontSize(15).lineHeight('24fp').fontColor($r('app.color.text')).width('100%')
      Text('如若是含账号的邀请卡进入,且首次安装,安装完成后，请再次碰一下邀请卡').fontSize(15).lineHeight('24fp').fontColor($r('app.color.text')).width('100%')
    }.id('login-help-sheet').width('100%').padding({ top: 8, left: 24 + this.leftInset,
      right: 24 + this.rightInset, bottom: 24 })
  }

  @Builder
  changePassword() {
    Column() {
      Row({ space: 12 }) {
        Image($r('app.media.icon_key')).width(24).height(24).fillColor($r('app.color.accent'))
          .objectFit(ImageFit.Contain).accessibilityLevel('no')
        Text('首次登录，请先修改密码').fontSize(24).fontWeight(FontWeight.Medium)
          .lineHeight('36fp').fontColor($r('app.color.strong')).layoutWeight(1)
      }.width('100%').alignItems(VerticalAlign.Center)
      Text('使用 10—71 个字符。')
        .fontSize(13).lineHeight('23.4fp').fontColor($r('app.color.muted')).width('100%')
        .margin({ top: 12, bottom: 24 })
      Column({ space: 16 }) {
        LabeledInput({ label: '当前密码', fieldId: 'old-password', value: this.form.oldPassword,
          inputType: InputType.Password, disabled: this.vm.busy || this.vm.securityUnconfirmed,
          changed: (value: string) => { this.form.oldPassword = value; this.invite.editForm(); } })
        LabeledInput({ label: '新密码', fieldId: 'new-password', value: this.form.newPassword,
          inputType: InputType.Password, disabled: this.vm.busy || this.vm.securityUnconfirmed,
          changed: (value: string) => { this.form.newPassword = value; this.invite.editForm(); } })
        LabeledInput({ label: '确认新密码', fieldId: 'confirm-password', value: this.form.confirmation,
          inputType: InputType.Password, disabled: this.vm.busy || this.vm.securityUnconfirmed,
          changed: (value: string) => { this.form.confirmation = value; this.invite.editForm(); } })
        InlineError({ message: this.vm.error, fieldId: 'error-message' })
        if (this.vm.securityUnconfirmed) {
          PrimaryAction({ label: '重新登录', letterSpacing: 0.96, reducedMotion: this.reducedMotion, action: () => {
            this.invite.recoverPassword(this.vm.player.account);
            this.signOut();
          } })
        } else {
          PrimaryAction({ label: this.vm.busy ? '正在保存…' : '保存新密码', letterSpacing: 0.96,
            reducedMotion: this.reducedMotion,
            actionEnabled: !this.vm.busy && this.vm.mode !== 'unavailable',
            action: () => {
              void this.invite.changePassword(this.vm, this.form.oldPassword, this.form.newPassword, this.form.confirmation);
            } })
        }
        SecondaryAction({ label: '退出登录', nodeId: 'forced-logout', fullWidth: true,
          textColor: $r('app.color.muted'), reducedMotion: this.reducedMotion, action: () => this.logout() })
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  privacyPolicyLink(nodeId: string) {
    SecondaryAction({ label: '隐私政策', nodeId: nodeId, horizontalInset: 10, fontSize: 13,
      reducedMotion: this.reducedMotion, action: () => this.openPrivacyPolicy() })
  }

  @Builder
  private authEntry() {
    Column() {
      StarwardGlassCard({ strongBorder: true, clipContent: false }) {
        Column() {
          InlineError({ message: this.preferences.themeError, fieldId: 'theme-error-message' })
          if (this.vm.gate === 'login') {
            this.login()
          } else {
            this.changePassword()
          }
          if (this.invite.active()) {
            SecondaryAction({ label: '取消邀请', nodeId: 'invite-cancel', textColor: $r('app.color.muted'),
              reducedMotion: this.reducedMotion, action: () => this.cancelInvite() })
          }
        }.id('auth-form-card').width('100%').padding({ left: 20, right: 20, top: 24, bottom: 24 })
      }
      if (AppEnvironment.hostedPrivacy) {
        this.privacyPolicyLink('login-privacy-policy')
      }
      if (AppEnvironment.showEnvironmentDiagnostics) {
        Text(this.vm.mode === 'mock' ? '演示环境 · 数据仅保留在本次运行中' : environmentLabel(this.vm.mode))
          .id('auth-environment-note').fontSize(10).fontColor($r('app.color.subtle')).margin({ top: 12 })
      }
    }.id('auth-entry').width('100%')
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        AuthStory({ topInset: this.topInset, bottomInset: this.bottomInset, motionEnabled: this.foreground && !this.reducedMotion })
        this.authEntry()
      }.width('100%').constraintSize({ maxWidth: 446, minHeight: this.form.viewportHeight > 0 ?
        this.form.viewportHeight : Math.max(0, this.windowSize.height - this.topInset - AUTH_TITLE_HEIGHT) })
        .justifyContent(FlexAlign.SpaceBetween)
        .padding({ left: 18 + this.leftInset, right: 18 + this.rightInset,
          top: 16, bottom: 16 + (this.keyboardVisible ? 0 : this.bottomInset) })
    }.id('auth-scroll').height('100%').width('100%').align(Alignment.Top).scrollBar(BarState.Off)
      .onAreaChange((_old: Area, current: Area) => {
        const height = Number(current.height);
        if (Number.isFinite(height) && height > 0 && height !== this.form.viewportHeight) {
          this.form.viewportHeight = height;
        }
      })
  }
}
