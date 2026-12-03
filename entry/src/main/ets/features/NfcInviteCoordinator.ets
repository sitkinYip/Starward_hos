import { NfcInvite } from '../platform/NfcInviteParser';
import { HostedPrivacyState } from '../platform/HostedPrivacy';
import { LaunchRoutes } from '../platform/LaunchRoutes';
import { Player } from '../business/models';
import { SliceViewModel } from './SliceViewModel';

export type InviteStage = 'idle' | 'waitingPrivacy' | 'waitingRestore' | 'switching' |
  'readyToFill' | 'awaitingLogin' | 'awaitingPassword' | 'readyToNavigate';

export interface InviteActions {
  fillLogin: (account: string, password: string) => void;
  fillOldPassword: (password: string) => void;
  signOut: () => void;
  openAssignment: (id: string) => void;
}

interface InviteLoginAttempt {
  revision: number;
  account: string;
}

/** An absent first-launch decision may wait. A completed refusal or withdrawal ends this invitation. */
export function endsInviteForPrivacy(state: HostedPrivacyState, previouslyAllowed: boolean, declined: boolean): boolean {
  return declined || state === HostedPrivacyState.CONFIRMED_NOT_ALLOWED ||
    (previouslyAllowed && state === HostedPrivacyState.NEEDS_CONSENT);
}

/** The page owns one flow. Only user submission calls the authentication ViewModel. */
@ObservedV2
export class NfcInviteCoordinator {
  @Trace stage: InviteStage = 'idle';
  revision: number = 0;
  private account: string = '';
  private assignmentId: string = '';
  private password: string = '';
  private submitting: InviteLoginAttempt | null = null;
  private submittedPassword: string = '';
  private loginFilled: boolean = false;
  private oldPasswordFilled: boolean = false;
  private edited: boolean = false;
  private controlledExit: boolean = false;

  receive(invite: NfcInvite, authInProgress: boolean): 'accepted' | 'duplicate' | 'busy' {
    if (this.active()) {
      return this.account === invite.account && this.assignmentId === invite.assignmentId &&
        (!this.password || this.password === invite.initialPassword) ? 'duplicate' : 'busy';
    }
    if (authInProgress) { return 'busy'; }
    this.revision++;
    this.account = invite.account;
    this.assignmentId = invite.assignmentId;
    this.password = invite.initialPassword;
    this.stage = 'waitingPrivacy';
    return 'accepted';
  }

  active(): boolean { return this.stage !== 'idle'; }

  receiveLaunch(inProgress: boolean): 'none' | 'accepted' | 'duplicate' | 'busy' {
    const incoming: NfcInvite | null = LaunchRoutes.takeInvite();
    if (incoming === null) {
      if (this.active()) { LaunchRoutes.clearPending(); }
      return 'none';
    }
    const result = this.receive(incoming, inProgress);
    return LaunchRoutes.takeInviteConflict() ? 'busy' : result;
  }

  cancel(): void {
    this.revision++;
    this.stage = 'idle';
    this.account = '';
    this.assignmentId = '';
    this.password = '';
    this.submitting = null;
    this.submittedPassword = '';
    this.loginFilled = false;
    this.oldPasswordFilled = false;
    this.edited = false;
    this.controlledExit = false;
  }

  editAccount(value: string): boolean {
    if (!this.active()) { return false; }
    if (value.trim().toLowerCase() !== this.account) {
      this.cancel();
      return true;
    }
    this.edited = true;
    return false;
  }

  editForm(): void { if (this.active()) { this.edited = true; } }

  isCardPassword(value: string): boolean {
    return this.active() && value.length > 0 && this.password === value;
  }

  private beginLogin(account: string, password: string): InviteLoginAttempt | null {
    if (!this.active() || this.submitting !== null) { return null; }
    if (account.trim().toLowerCase() !== this.account) {
      this.cancel();
      return null;
    }
    const attempt: InviteLoginAttempt = { revision: this.revision, account: this.account };
    this.submitting = attempt;
    this.submittedPassword = password;
    return attempt;
  }

  /** Called only by the existing login button. The ticket never contains a secret. */
  async submitLogin(vm: SliceViewModel, account: string, password: string, save: () => void): Promise<void> {
    if (vm.busy || vm.gate !== 'login') { return; }
    const skipAutoSave: boolean = this.isCardPassword(password);
    const attempt: InviteLoginAttempt | null = this.beginLogin(account, password);
    await vm.login(account, password, (player: Player) => {
      if (!skipAutoSave && (attempt === null || (this.submitting === attempt &&
        player.account.trim().toLowerCase() === attempt.account))) { save(); }
    });
    if (attempt === null || this.submitting !== attempt || attempt.revision !== this.revision ||
      attempt.account !== this.account) { return; }
    this.submitting = null;
    if (vm.errorCode === 'CREDENTIAL_CLEAR_ERROR') {
      this.recoverPassword(attempt.account);
      return;
    }
    if (['password', 'home'].includes(vm.gate)) {
      if (!this.matchesPlayer(vm)) { this.cancel(); return; }
      this.password = vm.player.mustChangePassword ? this.submittedPassword : '';
    }
    this.submittedPassword = '';
  }

  changePassword(vm: SliceViewModel, oldPassword: string, newPassword: string, confirmation: string): Promise<void> {
    if (!this.active()) { return vm.changePassword(oldPassword, newPassword, confirmation); }
    const revision: number = this.revision;
    const account: string = vm.player.account;
    return vm.changePassword(oldPassword, newPassword, confirmation, () => {
      if (this.revision === revision) { this.recoverPassword(account); }
    });
  }

  recoverPassword(account: string): void {
    if (!this.active() || account.trim().toLowerCase() !== this.account) { this.cancel(); return; }
    this.revision++;
    this.password = '';
    this.submittedPassword = '';
    this.submitting = null;
    this.edited = false;
    this.loginFilled = false;
    this.oldPasswordFilled = false;
    this.controlledExit = true;
    this.stage = 'switching';
  }

  pauseForPrivacy(): void {
    if (!this.active()) { return; }
    this.revision++;
    this.submitting = null;
    this.submittedPassword = '';
    if (this.edited) { this.password = ''; }
    this.loginFilled = false;
    this.oldPasswordFilled = false;
    this.edited = false;
    this.stage = 'waitingPrivacy';
  }

  private matchesPlayer(vm: SliceViewModel): boolean {
    return vm.player.id.length > 0 && vm.player.account.trim().toLowerCase() === this.account;
  }

  advance(vm: SliceViewModel, privacyAllowed: boolean, foreground: boolean, restorePending: boolean,
    actions: InviteActions): void {
    if (!this.active() || !foreground || !privacyAllowed) { return; }
    if (restorePending || vm.gate === 'restoring' || vm.gate === 'restore-error') {
      this.stage = 'waitingRestore';
      return;
    }
    if (vm.gate === 'signout' || vm.gate === 'signout-error') {
      if (!this.controlledExit && (this.stage === 'awaitingPassword' || this.stage === 'readyToNavigate')) { this.cancel(); }
      return;
    }
    if (vm.busy || this.submitting !== null) { return; }
    if (vm.gate === 'home' && !vm.player.mustChangePassword && this.matchesPlayer(vm)) {
      this.password = '';
      this.stage = 'readyToNavigate';
      if (!vm.securityBusy && !vm.securityUnconfirmed) {
        const target: string = this.assignmentId;
        this.cancel();
        actions.openAssignment(target);
      }
      return;
    }
    if (vm.securityBusy || vm.securityUnconfirmed) { return; }
    if (vm.gate === 'login') {
      if (!this.controlledExit && (this.stage === 'awaitingPassword' || this.stage === 'readyToNavigate')) {
        this.cancel();
        return;
      }
      this.controlledExit = false;
      if (!this.loginFilled && !this.edited) {
        this.stage = 'readyToFill';
        this.loginFilled = true;
        actions.fillLogin(this.account, this.password);
      }
      this.stage = 'awaitingLogin';
      return;
    }
    if (vm.player.id.length === 0 || (vm.gate !== 'password' && vm.gate !== 'home')) { return; }
    if (!this.matchesPlayer(vm)) {
      if (!this.controlledExit) {
        this.controlledExit = true;
        this.stage = 'switching';
        actions.signOut();
      }
      return;
    }
    if (vm.gate === 'password' && vm.player.mustChangePassword) {
      this.stage = 'awaitingPassword';
      if (!this.oldPasswordFilled) {
        this.oldPasswordFilled = true;
        actions.fillOldPassword(this.password);
        this.password = '';
      }
      return;
    }
  }
}
