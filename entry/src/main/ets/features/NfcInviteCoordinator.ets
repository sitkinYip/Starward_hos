import { isLaunchOnlyInvite, NfcInvite } from '../platform/routing/NfcInviteParser';
import { HostedPrivacyState } from '../platform/network/HostedPrivacy';
import { LaunchRoutes } from '../platform/routing/LaunchRoutes';
import { Player } from '../business/Models';
import { AppSessionViewModel } from './AppSessionViewModel';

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
  private hasInitialPassword: boolean = false;
  private submitting: InviteLoginAttempt | null = null;
  private submittedPassword: string = '';
  private loginFilled: boolean = false;
  private edited: boolean = false;
  private controlledExit: boolean = false;

  receive(invite: NfcInvite, authInProgress: boolean, hasDraft: boolean = false): 'accepted' | 'duplicate' | 'busy' {
    if (isLaunchOnlyInvite(invite)) { return 'accepted'; }
    const hasPassword: boolean = invite.initialPassword.length > 0;
    if (this.active()) {
      const sameCard: boolean = this.account === invite.account && this.assignmentId === invite.assignmentId &&
        this.hasInitialPassword === hasPassword && (!this.password || this.password === invite.initialPassword);
      return sameCard ? 'duplicate' : 'busy';
    }
    // A target can wait through authentication. Password-bearing cards require an untouched form.
    if (invite.account.length > 0 && (authInProgress || (hasDraft && hasPassword))) { return 'busy'; }
    this.revision++;
    this.account = invite.account;
    this.assignmentId = invite.assignmentId;
    this.password = invite.initialPassword;
    this.hasInitialPassword = hasPassword;
    this.stage = 'waitingPrivacy';
    return 'accepted';
  }

  active(): boolean { return this.stage !== 'idle'; }

  hasAccount(): boolean { return this.account.length > 0; }

  receiveLaunch(inProgress: boolean, hasDraft: boolean = false): 'none' | 'accepted' | 'duplicate' | 'busy' {
    const incoming: NfcInvite | null = LaunchRoutes.takeInvite();
    if (incoming === null) {
      if (this.active()) { LaunchRoutes.clearPending(); }
      return 'none';
    }
    const result = this.receive(incoming, inProgress, hasDraft);
    return LaunchRoutes.takeInviteConflict() ? 'busy' : result;
  }

  cancel(): void {
    this.revision++;
    this.stage = 'idle';
    this.account = '';
    this.assignmentId = '';
    this.password = '';
    this.hasInitialPassword = false;
    this.submitting = null;
    this.submittedPassword = '';
    this.loginFilled = false;
    this.edited = false;
    this.controlledExit = false;
  }

  editAccount(value: string): boolean {
    if (!this.hasAccount()) { return false; }
    if (!this.acceptsAccount(value)) {
      this.cancel();
      return true;
    }
    this.edited = true;
    return false;
  }

  editForm(): void { if (this.hasAccount()) { this.edited = true; } }

  isCardPassword(value: string): boolean {
    return this.active() && value.length > 0 && this.password === value;
  }

  private beginLogin(account: string, password: string): InviteLoginAttempt | null {
    // A target-only invitation follows ordinary login without owning its credentials.
    if (!this.hasAccount() || this.submitting !== null) { return null; }
    if (!this.acceptsAccount(account)) {
      this.cancel();
      return null;
    }
    const attempt: InviteLoginAttempt = { revision: this.revision, account: this.account };
    this.submitting = attempt;
    this.submittedPassword = this.hasInitialPassword ? password : '';
    return attempt;
  }

  /** Called only by the existing login button. The ticket never contains a secret. */
  async submitLogin(vm: AppSessionViewModel, account: string, password: string, save: () => void): Promise<void> {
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

  changePassword(vm: AppSessionViewModel, oldPassword: string, newPassword: string, confirmation: string): Promise<void> {
    if (!this.active()) { return vm.changePassword(oldPassword, newPassword, confirmation); }
    const revision: number = this.revision;
    const account: string = vm.player.account;
    return vm.changePassword(oldPassword, newPassword, confirmation, () => {
      if (this.revision === revision) { this.recoverPassword(account); }
    });
  }

  recoverPassword(account: string): void {
    if (!this.active() || !this.acceptsAccount(account)) { this.cancel(); return; }
    this.revision++;
    this.password = '';
    this.submittedPassword = '';
    this.submitting = null;
    this.edited = false;
    this.loginFilled = false;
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
    this.edited = false;
    this.stage = 'waitingPrivacy';
  }

  private acceptsAccount(account: string): boolean {
    return !this.hasAccount() || account.trim().toLowerCase() === this.account;
  }

  private matchesPlayer(vm: AppSessionViewModel): boolean {
    return vm.player.id.length > 0 && this.acceptsAccount(vm.player.account);
  }

  advance(vm: AppSessionViewModel, privacyAllowed: boolean, foreground: boolean, restorePending: boolean,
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
      if (this.assignmentId.length === 0) { this.cancel(); return; }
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
      if (this.hasAccount() && !this.loginFilled && !this.edited) {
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
      if (this.password.length > 0) {
        const password: string = this.password;
        this.password = '';
        actions.fillOldPassword(password);
      }
      return;
    }
  }
}
