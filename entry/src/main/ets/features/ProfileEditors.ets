import { AvatarImage } from '../business/Models';
import { InlineError } from '../ui/core/ErrorMessages';
import { LabeledInput } from '../ui/primitives/LabeledInput';
import { PrimaryAction } from '../ui/primitives/PrimaryAction';
import { SecondaryAction } from '../ui/primitives/SecondaryAction';
import { StarwardPlayerAvatar } from '../ui/media/StarwardPlayerAvatar';
import { STARWARD_RADIUS_CONTROL } from '../ui/core/StarwardRadii';
import { PassportAccountView } from './passport/PassportAccountView';

@ComponentV2
export struct PassportProfileEditor {
  @Require @Param vm: PassportAccountView;
  @Param pickingAvatar: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event chooseAvatar: () => void = () => {};

  private editorDisabled(): boolean {
    return this.vm.profileBusy || this.vm.securityBusy || this.vm.securityUnconfirmed;
  }

  build() {
    Column({ space: 16 }) {
      Row({ space: 16 }) {
        StarwardPlayerAvatar({ name: this.vm.profileName || this.vm.player.displayName,
          avatar: this.vm.profilePreview || this.vm.avatarImage, avatarSize: 64,
          decodeFailed: (avatar: AvatarImage) => this.vm.reportAvatarDecodeFailure(avatar) })
        Column({ space: 6 }) {
          SecondaryAction({ label: this.pickingAvatar ? '正在准备照片…' : '更换头像', nodeId: 'profile-avatar-pick',
            tone: 'soft', reducedMotion: this.reducedMotion, actionEnabled: !this.editorDisabled() && !this.pickingAvatar,
            action: () => this.chooseAvatar() })
          Text('JPG / PNG / WebP · 原图最大 50 MB，裁剪后自动压缩')
            .fontSize(12).lineHeight('18fp').fontColor($r('app.color.muted'))
          if (this.vm.profileUpload !== null) {
            Text('已选择：avatar.jpg').id('profile-avatar-pending').fontSize(12).fontColor($r('app.color.muted'))
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').alignItems(VerticalAlign.Center)
      if (this.vm.avatarError.length > 0) {
        InlineError({ message: this.vm.avatarError, fieldId: 'avatar-error' })
        SecondaryAction({ label: '重新尝试', nodeId: 'avatar-retry', tone: 'soft', fontSize: 16,
          actionEnabled: !this.vm.avatarBusy, reducedMotion: this.reducedMotion,
          action: () => this.vm.loadAvatar(true) })
      }
      LabeledInput({ label: '显示昵称', fieldId: 'profile-name', value: this.vm.profileName, fieldLimit: 40,
        disabled: this.editorDisabled(), changed: (value: string) => this.vm.editProfileName(value) })
      Row({ space: 12 }) {
        Text('登录账号').fontSize(13).fontColor($r('app.color.muted'))
        Text(this.vm.player.account).id('profile-account').layoutWeight(1).fontSize(14)
          .fontColor($r('app.color.text')).fontWeight(FontWeight.Medium).fontFeature("'tnum' 1")
          .textAlign(TextAlign.End).wordBreak(WordBreak.BREAK_WORD)
      }.width('100%').padding(12).backgroundColor($r('app.color.accent_faint')).borderRadius(STARWARD_RADIUS_CONTROL)
      InlineError({ message: this.vm.profileError, fieldId: 'profile-error' })
      if (this.vm.profileSaved) {
        Text('资料已保存。新的名片，新的出发。').id('profile-saved').fontSize(13).lineHeight('22fp')
          .fontColor($r('app.color.accent_text'))
      }
      PrimaryAction({ label: this.vm.profileBusy ? '正在保存…' : '保存资料', nodeId: 'profile-save',
        reducedMotion: this.reducedMotion, actionEnabled: !this.editorDisabled() && !this.pickingAvatar,
        action: () => this.vm.saveProfile() })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}

@ComponentV2
export struct PassportPasswordEditor {
  @Require @Param vm: PassportAccountView;
  @Param securitySuccessRevision: number = 0;
  @Param reducedMotion: boolean = true;
  @Event logout: () => void = () => {};
  @Local private oldPassword: string = '';
  @Local private newPassword: string = '';
  @Local private confirmation: string = '';

  @Monitor('securitySuccessRevision')
  private clearPasswords(): void {
    this.oldPassword = '';
    this.newPassword = '';
    this.confirmation = '';
  }

  aboutToDisappear(): void { this.clearPasswords(); }

  private editorDisabled(): boolean {
    return this.vm.securityBusy || this.vm.profileBusy || this.vm.securityUnconfirmed;
  }

  build() {
    Column({ space: 16 }) {
      LabeledInput({ label: '当前密码', fieldId: 'security-old-password',
        inputType: InputType.Password, value: this.oldPassword, disabled: this.editorDisabled(),
        changed: (value: string) => { this.oldPassword = value; this.vm.clearSecurityFeedback(); } })
      LabeledInput({ label: '新密码', fieldId: 'security-new-password',
        inputType: InputType.Password, value: this.newPassword, fieldLimit: 71, disabled: this.editorDisabled(),
        changed: (value: string) => { this.newPassword = value; this.vm.clearSecurityFeedback(); } })
      LabeledInput({ label: '确认新密码', fieldId: 'security-confirm-password',
        inputType: InputType.Password, value: this.confirmation, fieldLimit: 71, disabled: this.editorDisabled(),
        changed: (value: string) => { this.confirmation = value; this.vm.clearSecurityFeedback(); } })
      InlineError({ message: this.vm.securityError, fieldId: 'security-error' })
      if (this.vm.securitySaved) {
        Text('密码已更新。你的冒险记录，安心留在这里。').id('security-saved')
          .fontSize(13).lineHeight('22fp').fontColor($r('app.color.accent_text'))
      }
      PrimaryAction({ label: this.vm.securityBusy ? '正在保存…' : '保存新密码', nodeId: 'security-save',
        reducedMotion: this.reducedMotion, actionEnabled: !this.editorDisabled(),
        action: () => this.vm.changeAccountPassword(this.oldPassword, this.newPassword, this.confirmation) })
      if (this.vm.securityUnconfirmed) {
        SecondaryAction({ label: '退出登录', nodeId: 'security-unconfirmed-logout', fullWidth: true, tone: 'outlined',
          fontSize: 16, reducedMotion: this.reducedMotion, action: () => this.logout() })
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
