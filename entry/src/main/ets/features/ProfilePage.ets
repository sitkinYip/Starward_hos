import { window } from '@kit.ArkUI';
import { AvatarImage, Player } from '../business/Models';
import { InlineError } from '../ui/core/ErrorMessages';
import { SecondaryAction } from '../ui/primitives/SecondaryAction';
import { StarwardModalBackdropState } from '../ui/primitives/StarwardGlassBackdrop';
import { StarwardGlassCard } from '../ui/primitives/StarwardGlassCard';
import { StarwardPageHeading } from '../ui/primitives/StarwardPageHeading';
import { StarwardPassport } from './passport/StarwardPassport';
import { StarwardSheetHeader, StarwardSheetStyle } from '../ui/primitives/StarwardSheet';
import { PassportSummary, summarizePassport } from '../business/PassportSummary';
import { PassportAccountView } from './passport/PassportAccountView';
import { PassportPasswordEditor, PassportProfileEditor } from './ProfileEditors';

type PassportEditor = 'profile' | 'password' | 'theme';

@ComponentV2
struct PassportSettingRow {
  @Require @Param nodeId: string;
  @Require @Param label: string;
  @Param detail: string = '';
  @Param destructive: boolean = false;
  @Param actionEnabled: boolean = true;
  @Event action: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 12 }) {
        Text(this.label).layoutWeight(1).fontSize(15).fontWeight(FontWeight.Medium)
          .fontColor(this.destructive ? $r('app.color.danger_strong') : $r('app.color.strong'))
          .wordBreak(WordBreak.BREAK_WORD)
        if (this.detail.length > 0) {
          Text(this.detail).fontSize(14).fontColor($r('app.color.muted'))
        }
        if (!this.destructive) {
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize('14vp').fontColor([$r('app.color.muted')])
            .accessibilityLevel('no')
        }
      }.width('100%').padding({ left: 18, right: 18, top: 12, bottom: 12 })
    }.id(this.nodeId).width('100%').padding(0).constraintSize({ minHeight: 56 })
      .backgroundColor(Color.Transparent).enabled(this.actionEnabled)
      .accessibilityText(this.detail.length > 0 ? this.label + '，' + this.detail : this.label)
      .onClick(() => this.action())
  }
}

/** Passport editors retain their own native sheet anchor. The root owns the picker, crop, and routes. */
@ComponentV2
export struct ProfilePage {
  @Consumer('starwardModalBackdrop') private modalBackdrop: StarwardModalBackdropState =
    new StarwardModalBackdropState();
  @Require @Param vm: PassportAccountView;
  @Require @Param player: Player;
  @Param rewardsCount: number | null = null;
  @Param active: boolean = false;
  @Param motionEnabled: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param bottomClearance: number = 112;
  @Param pickingAvatar: boolean = false;
  @Param showPrivacyPolicy: boolean = false;
  @Param themeLabel: string = '跟随系统';
  @Param themeError: string = '';
  @Param environmentLabel: string = '';
  @BuilderParam appearanceControls: () => void;
  @Event chooseAvatar: () => void = () => {};
  @Event openMilestones: () => void = () => {};
  @Event openSettings: () => void = () => {};
  @Event openPrivacyPolicy: () => void = () => {};
  @Event logout: () => void = () => {};
  @Env(ReadonlyEnvKey.WINDOW_SIZE) private windowSize: window.SizeInVP;
  @Local private editor: PassportEditor | null = null;
  @Local private editorVisible: boolean = false;
  private readonly editorBackdropOwner: Object = new Object();
  private editorOwner: string = '';
  private editorRevision: number = 0;
  private readonly editorStyle: StarwardSheetStyle = new StarwardSheetStyle();

  @Computed
  get summary(): PassportSummary {
    return summarizePassport(this.vm.lobbyHasList ? this.vm.items : null, this.rewardsCount);
  }

  @Monitor('active', 'player')
  private ownerChanged(): void {
    if (this.editor !== null && (!this.active || this.editorOwner !== this.player.id)) {
      this.resetEditor();
    }
  }

  aboutToDisappear(): void { this.resetEditor(); }

  private resetEditor(): void {
    this.editorRevision++;
    this.modalBackdrop.hide(this.editorBackdropOwner);
    this.editorVisible = false;
    this.editor = null;
    this.editorOwner = '';
  }

  private openEditor(editor: PassportEditor): void {
    if (this.editor !== null || !this.active || this.vm.gate !== 'home' || this.vm.player.id.length === 0 ||
      (editor !== 'theme' && this.vm.securityUnconfirmed)) { return; }
    this.editorRevision++;
    this.editorOwner = this.vm.player.id;
    this.editor = editor;
    this.editorVisible = true;
  }

  private editorTitle(): string {
    if (this.editor === 'profile') { return '修改资料'; }
    return this.editor === 'password' ? '修改密码' : '外观';
  }

  private editorOptions(): SheetOptions {
    const revision: number = this.editorRevision;
    return this.editorStyle.apply({
      height: SheetSize.FIT_CONTENT, preferType: SheetType.BOTTOM,
      keyboardAvoidMode: SheetKeyboardAvoidMode.TRANSLATE_AND_SCROLL,
      maskColor: Color.Transparent,
      onWillAppear: () => {
        if (revision === this.editorRevision && this.editorVisible && this.active &&
          this.editorOwner === this.vm.player.id) {
          this.modalBackdrop.show(this.editorBackdropOwner);
        }
      },
      onWillDismiss: (action: DismissSheetAction) => {
        if (revision !== this.editorRevision) { return; }
        this.editorVisible = false;
        action.dismiss();
      },
      onDisappear: () => { if (revision === this.editorRevision) { this.resetEditor(); } }
    });
  }

  @Builder
  private editorContent() {
    Column() {
      StarwardSheetHeader({ title: this.editorTitle(), titleId: 'passport-editor-title',
        closeId: 'passport-editor-close', closeLabel: '关闭' + this.editorTitle(),
        close: () => { this.editorVisible = false; } })
      Scroll() {
        if (this.editor === 'profile') {
          PassportProfileEditor({ vm: this.vm, pickingAvatar: this.pickingAvatar, reducedMotion: this.reducedMotion,
            chooseAvatar: () => this.chooseAvatar() })
        } else if (this.editor === 'password') {
          PassportPasswordEditor({ vm: this.vm, securitySuccessRevision: this.vm.securitySuccessRevision,
            reducedMotion: this.reducedMotion, logout: () => this.logout() })
        } else if (this.editor === 'theme') {
          Column({ space: 8 }) {
            this.appearanceControls()
            InlineError({ message: this.themeError, fieldId: 'passport-theme-error' })
          }.width('100%')
        }
      }.id(this.editor === 'profile' ? 'passport-profile-sheet' :
        this.editor === 'password' ? 'passport-password-sheet' : 'passport-appearance-sheet')
        .width('100%').height(LayoutPolicy.wrapContent)
        .constraintSize({ maxHeight: Math.max(140, this.windowSize.height * 0.8) })
        .padding({ left: 20, right: 20, top: 12, bottom: 26 }).scrollBar(BarState.Auto)
    }.width('100%')
  }

  @Builder
  private settingDivider() {
    Divider().color($r('app.color.border')).strokeWidth(1)
  }

  @Builder
  private settingRows() {
    Column() {
      PassportSettingRow({ nodeId: 'passport-edit-profile', label: '修改资料',
        actionEnabled: !this.vm.securityUnconfirmed, action: () => this.openEditor('profile') })
      this.settingDivider()
      PassportSettingRow({ nodeId: 'passport-edit-password', label: '修改密码',
        actionEnabled: !this.vm.securityUnconfirmed, action: () => this.openEditor('password') })
      this.settingDivider()
      PassportSettingRow({ nodeId: 'passport-appearance', label: '外观', detail: this.themeLabel,
        action: () => this.openEditor('theme') })
      this.settingDivider()
      PassportSettingRow({ nodeId: 'passport-milestones', label: '纪念日',
        actionEnabled: !this.vm.securityUnconfirmed, action: () => this.openMilestones() })
      this.settingDivider()
      PassportSettingRow({ nodeId: 'passport-settings', label: '设置', action: () => this.openSettings() })
      this.settingDivider()
      PassportSettingRow({ nodeId: this.vm.securityUnconfirmed ? 'profile-unconfirmed-logout' : 'logout',
        label: '退出登录', destructive: true, action: () => this.logout() })
    }.id('passport-settings-group').width('100%')
  }

  @Builder
  private secondaryRoutes() {
    Column({ space: 4 }) {
      if (this.showPrivacyPolicy) {
        SecondaryAction({ label: '隐私政策', nodeId: 'account-privacy-policy', fontSize: 13,
          textColor: $r('app.color.muted'), reducedMotion: this.reducedMotion,
          action: () => this.openPrivacyPolicy() })
      }
      if (this.environmentLabel.length > 0) {
        Text(this.environmentLabel).fontSize(11).fontColor($r('app.color.subtle')).textAlign(TextAlign.Center)
      }
    }.width('100%')
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        StarwardPageHeading({ title: '护照', nodeId: 'passport-heading' }).margin({ bottom: 4 })
        StarwardPassport({ player: this.player, avatar: this.vm.avatarImage,
          active: this.active, reducedMotion: !this.motionEnabled,
          solved: this.summary.solved, sessions: this.summary.sessions, rewards: this.summary.rewards,
          decodeFailed: (avatar: AvatarImage) => this.vm.reportAvatarDecodeFailure(avatar) })
        if (this.vm.securityUnconfirmed) {
          InlineError({ message: this.vm.securityError, fieldId: 'profile-security-unconfirmed' })
        }
        StarwardGlassCard({ strongBorder: true }) {
          this.settingRows()
        }
        this.secondaryRoutes()
      }.width('100%').alignItems(HorizontalAlign.Start)
        .padding({ left: 18, right: 18, top: 16, bottom: this.bottomClearance })
    }.id('profile-scroll').width('100%').height('100%').scrollBar(BarState.Off)
      .bindSheet(this.editorVisible, this.editorContent(), this.editorOptions())
  }
}
