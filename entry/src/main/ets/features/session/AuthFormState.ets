import { UIContext } from '@kit.ArkUI';
import { NfcInviteCoordinator } from '../NfcInviteCoordinator';
import { AppSessionViewModel } from '../AppSessionViewModel';
import { StarwardErrorToast } from '../../ui/primitives/StarwardErrorToast';

@ObservedV2
export class AuthFormState {
  @Trace account: string = '';
  @Trace password: string = '';
  @Trace oldPassword: string = '';
  @Trace newPassword: string = '';
  @Trace confirmation: string = '';
  @Trace showHelp: boolean = false;
  @Trace showRetapHint: boolean = false;
  @Trace viewportHeight: number = 0;
  private formGate: string = 'login';
  private loginDraftEdited: boolean = false;
  private readonly authToast: StarwardErrorToast = new StarwardErrorToast();
  private feedbackEpoch: number = 0;

  readyForGate(gate: string): boolean { return this.formGate === gate; }

  resetForGate(gate: string): void {
    // 其他监听器可能先看到新门禁，清空旧密码后才解锁邀请预填。
    this.clearPasswords();
    this.formGate = gate;
    this.loginDraftEdited = false;
  }

  hasDraft(gate: string): boolean {
    return (gate === 'password' && (this.oldPassword.length > 0 || this.newPassword.length > 0 ||
      this.confirmation.length > 0)) ||
      (gate === 'login' && this.loginDraftEdited && (this.account.length > 0 || this.password.length > 0));
  }

  fillLogin(vm: AppSessionViewModel, account: string, password: string): void {
    this.account = account;
    this.password = password;
    this.loginDraftEdited = false;
    vm.clearLoginInputError();
  }

  fillOldPassword(password: string): void { this.oldPassword = password; }

  editAccount(vm: AppSessionViewModel, invite: NfcInviteCoordinator, value: string): void {
    if (value !== this.account) {
      vm.clearLoginInputError();
      this.loginDraftEdited = true;
      const cardPassword: boolean = invite.isCardPassword(this.password);
      if (invite.editAccount(value) && cardPassword) { this.password = ''; }
    }
    this.account = value;
  }

  editPassword(vm: AppSessionViewModel, invite: NfcInviteCoordinator, value: string): void {
    if (value !== this.password) {
      vm.clearLoginInputError();
      this.loginDraftEdited = true;
      invite.editForm();
    }
    this.password = value;
  }

  discardInviteDraft(): void {
    this.loginDraftEdited = false;
    this.account = '';
    this.clearPasswords();
  }

  clearPasswords(): void {
    this.password = '';
    this.oldPassword = '';
    this.newPassword = '';
    this.confirmation = '';
  }

  clearToast(): void {
    this.feedbackEpoch++;
    this.authToast.dismiss();
  }

  beginLoginFeedback(): number {
    this.clearToast();
    return this.feedbackEpoch;
  }

  showLoginError(epoch: number, context: () => UIContext, message: string, bottomInset: number): void {
    if (epoch === this.feedbackEpoch) { this.authToast.show(context(), message, bottomInset); }
  }
}
