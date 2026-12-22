import { isLaunchOnlyInvite, NfcInvite } from '../platform/routing/NfcInviteParser';
import { HostedPrivacyState } from '../platform/network/HostedPrivacy';
import { LaunchRoutes } from '../platform/routing/LaunchRoutes';
import { GameFailure, Player } from '../business/Models';
import { acceptsInvitePassword, InvitationTargets, ResolvedInvitation, resolveInviteTargets } from '../business/Invitation';
import { ReadCancellation } from '../business/ReadCancellation';
import { AppSessionViewModel } from './AppSessionViewModel';

export type InviteStage = 'idle' | 'waitingPrivacy' | 'waitingRestore' | 'resolvingCode' | 'switching' |
  'readyToFill' | 'awaitingLogin' | 'awaitingPassword' | 'readyToNavigate';

export interface InviteActions {
  fillLogin: (account: string, password: string) => void;
  fillOldPassword: (password: string) => void;
  signOut: () => void;
  openAssignment: (id: string) => void;
  openLetter: (id: string, assignmentId: string) => void;
  resume: () => void;
  feedback: (message: string) => void;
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
  private code: string = '';
  private loginRevision: number = 0;
  private original: InvitationTargets = { account: '', assignmentId: '', letterId: '' };
  private resolved: boolean = false;
  private letterId: string = '';
  private resolving?: ReadCancellation;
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
      const sameCard: boolean = this.code === invite.code && this.loginRevision === invite.loginRevision &&
        this.original.account === invite.account && this.original.assignmentId === invite.assignmentId &&
        this.original.letterId === invite.letterId && this.hasInitialPassword === hasPassword && (!this.password || this.password === invite.initialPassword);
      if (sameCard) { return 'duplicate'; }
      if (this.stage !== 'resolvingCode') { return 'busy'; }
      this.cancel();
    }
    // A target can wait through authentication. Password-bearing cards require an untouched form.
    if ((invite.account || invite.code) && (authInProgress || (hasDraft && (hasPassword || !!invite.code)))) { return 'busy'; }
    this.revision++;
    this.code = invite.code;
    this.loginRevision = invite.loginRevision;
    this.original = { account: invite.account, assignmentId: invite.assignmentId, letterId: invite.letterId };
    this.letterId = invite.letterId;
    this.account = invite.account;
    this.assignmentId = invite.assignmentId;
    this.password = invite.initialPassword;
    this.hasInitialPassword = hasPassword;
    this.stage = 'waitingPrivacy';
    return 'accepted';
  }

  active(): boolean { return this.stage !== 'idle'; }

  hasAccount(): boolean { return (!this.code || this.resolved) && this.account.length > 0; }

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
    this.resolving?.cancel();
    this.resolving = undefined;
    this.code = '';
    this.loginRevision = 0;
    this.original = { account: '', assignmentId: '', letterId: '' };
    this.letterId = '';
    this.resolved = false;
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
    if (this.code && !this.resolved) { this.cancel(); return false; }
    if (!this.hasAccount()) { return false; }
    if (!this.acceptsAccount(value)) {
      this.cancel();
      return true;
    }
    this.edited = true;
    return false;
  }

  editForm(): void {
    if (this.code && !this.resolved) { this.cancel(); }
    if (this.hasAccount()) { this.edited = true; }
  }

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
    if (this.code && !this.resolved) { this.cancel(); }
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
    this.resolving?.cancel();
    this.resolving = undefined;
    this.revision++;
    this.submitting = null;
    this.submittedPassword = '';
    if (this.edited) { this.password = ''; }
    this.loginFilled = false;
    this.edited = false;
    this.stage = 'waitingPrivacy';
  }

  pauseResolution(): void {
    if (!this.resolving) { return; }
    this.revision++;
    this.resolving.cancel();
    this.resolving = undefined;
    this.stage = 'waitingPrivacy';
  }

  private async resolveCode(vm: AppSessionViewModel, actions: InviteActions): Promise<void> {
    const revision: number = this.revision;
    const read: ReadCancellation = new ReadCancellation();
    this.resolving = read;
    this.stage = 'resolvingCode';
    try {
      const current: ResolvedInvitation = await vm.resolveInvitation(this.code, read);
      if (read.cancelled || this.revision !== revision) { return; }
      const target: InvitationTargets = resolveInviteTargets(this.original, current);
      if (!acceptsInvitePassword(this.original.account, target.account, this.loginRevision, current.loginRevision)) {
        this.password = '';
      }
      this.account = target.account;
      this.assignmentId = target.assignmentId;
      this.letterId = target.letterId;
      this.resolved = true;
      this.resolving = undefined;
      this.stage = 'waitingRestore';
    } catch (error) {
      if (read.cancelled || this.revision !== revision) { return; }
      this.cancel();
      if (error instanceof GameFailure && (error.code === 'VALIDATION_ERROR' || error.code === 'CONTRACT_ERROR')) {
        actions.feedback('邀请卡配置已变更或无效，请重新获取链接');
      } else {
        actions.feedback(error instanceof GameFailure && error.status === 404 ? '这张邀请卡已失效或已停用' :
          '暂时无法读取邀请卡，请联网后再碰一次');
      }
      return;
    }
    actions.resume();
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
    if (this.code && !this.resolved) {
      if (!this.resolving) { void this.resolveCode(vm, actions); }
      return;
    }
    if (vm.gate === 'home' && !vm.player.mustChangePassword && this.matchesPlayer(vm)) {
      this.password = '';
      if (!this.assignmentId && !this.letterId) { this.cancel(); return; }
      this.stage = 'readyToNavigate';
      if (!vm.securityBusy && !vm.securityUnconfirmed) {
        const target: string = this.assignmentId;
        const letter: string = this.letterId;
        this.cancel();
        if (letter) { actions.openLetter(letter, target); } else { actions.openAssignment(target); }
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
