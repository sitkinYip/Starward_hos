import { GameRepository } from '../../business/GameRepository';
import { GameFailure, Player, errorMessage, isPlayerSessionFailure, validatePasswordChange } from '../../business/Models';
import { SESSION_REQUEST_FAILURE_MESSAGE } from '../session/SessionFailures';

export interface AccountSecurityState {
  readonly gate: string;
  readonly profileBusy: boolean;
  busy: boolean;
  error: string;
  errorCode: string;
  securityBusy: boolean;
  securityError: string;
  securitySaved: boolean;
  securityUnconfirmed: boolean;
  securitySuccessRevision: number;
}

export interface AccountSecurityActions {
  generation: () => number;
  interruptReads: () => void;
  cancelAssignmentRead: () => void;
  resumeReads: () => void;
  rotateSession: (player: Player, forced: boolean) => number;
  refreshHome: () => Promise<void>;
  clearWidgets: () => Promise<void>;
  logout: (waitForCleanup?: boolean) => void;
}

export class AccountSecurityCoordinator {
  private readonly repository: GameRepository;
  private readonly state: AccountSecurityState;
  private readonly actions: AccountSecurityActions;

  constructor(repository: GameRepository, state: AccountSecurityState, actions: AccountSecurityActions) {
    this.repository = repository;
    this.state = state;
    this.actions = actions;
  }

  clearFeedback(): void {
    if (!this.state.securityBusy) {
      this.state.securitySaved = false;
      if (!this.state.securityUnconfirmed) { this.state.securityError = ''; }
    }
  }

  reset(): void {
    this.state.securityBusy = false;
    this.state.securityError = '';
    this.state.securitySaved = false;
    this.state.securityUnconfirmed = false;
  }

  async changeAccountPassword(oldPassword: string, password: string, confirmation: string): Promise<void> {
    if (this.state.gate !== 'home' || this.state.profileBusy || this.state.securityBusy ||
      this.state.securityUnconfirmed) { return; }
    const validation: string = validatePasswordChange(oldPassword, password, confirmation);
    if (validation.length > 0) {
      this.state.securityError = validation;
      this.state.securitySaved = false;
      return;
    }
    let generation: number = this.actions.generation();
    this.actions.interruptReads();
    this.state.securityBusy = true;
    this.actions.cancelAssignmentRead();
    this.state.securityError = '';
    this.state.securitySaved = false;
    try {
      const player: Player = await this.repository.changePassword(oldPassword, password, confirmation);
      if (generation !== this.actions.generation()) { return; }
      generation = this.actions.rotateSession(player, false);
      this.state.securitySaved = true;
      this.state.securitySuccessRevision++;
    } catch (error) {
      if (generation === this.actions.generation()) { this.handlePasswordFailure(error as Object, false); }
    } finally {
      if (generation === this.actions.generation()) {
        this.state.securityBusy = false;
        this.actions.resumeReads();
      }
    }
  }

  async changeForcedPassword(oldPassword: string, password: string, confirmation: string,
    beforeCredentialRecovery?: () => void): Promise<void> {
    if (this.state.busy || this.state.securityUnconfirmed || this.state.gate !== 'password') { return; }
    const validation: string = validatePasswordChange(oldPassword, password, confirmation);
    if (validation.length > 0) {
      this.state.error = validation;
      this.state.errorCode = 'VALIDATION_ERROR';
      return;
    }
    let generation: number = this.actions.generation();
    this.state.busy = true;
    this.state.error = '';
    this.state.errorCode = '';
    try {
      const player: Player = await this.repository.changePassword(oldPassword, password, confirmation);
      if (generation !== this.actions.generation()) { return; }
      generation = this.actions.rotateSession(player, true);
      if (!player.mustChangePassword) { await this.actions.refreshHome(); }
    } catch (error) {
      if (generation === this.actions.generation()) {
        this.handlePasswordFailure(error as Object, true, beforeCredentialRecovery);
      }
    } finally {
      if (generation === this.actions.generation()) { this.state.busy = false; }
    }
  }

  private handlePasswordFailure(error: Object, forced: boolean, beforeLogout?: () => void): void {
    if (this.handlePasswordStorageFailure(error, beforeLogout)) { return; }
    const unconfirmed: boolean = this.passwordResultUnconfirmed(error);
    const message: string = this.passwordMessage(error, unconfirmed);
    const expired: boolean = isPlayerSessionFailure(error);
    if (expired) {
      this.actions.logout();
    } else {
      this.state.securityUnconfirmed = unconfirmed;
      if (unconfirmed) { void this.actions.clearWidgets().catch(() => {}); }
    }
    if (forced) {
      this.state.error = message;
      this.state.errorCode = error instanceof GameFailure ? error.code : 'UNKNOWN_ERROR';
    } else if (expired) {
      this.state.error = message;
    } else {
      this.state.securityError = message;
    }
  }

  private handlePasswordStorageFailure(error: Object, beforeLogout?: () => void): boolean {
    if (!(error instanceof GameFailure) || (error.code !== 'PASSWORD_CHANGED_SESSION_NOT_SAVED' &&
      error.code !== 'CREDENTIAL_CLEAR_ERROR')) { return false; }
    beforeLogout?.();
    this.actions.logout(beforeLogout !== undefined);
    this.state.error = error.message;
    this.state.errorCode = error.code;
    return true;
  }

  private passwordResultUnconfirmed(error: Object): boolean {
    return error instanceof GameFailure && (error.code === 'NETWORK_ERROR' ||
      error.code === 'TIMEOUT' || error.code === 'CONTRACT_ERROR' || error.status >= 500);
  }

  private passwordMessage(error: Object, unconfirmed: boolean): string {
    return unconfirmed ? '密码修改结果尚未确认。请退出登录，尝试使用新密码登录确认结果。' :
      errorMessage(error, SESSION_REQUEST_FAILURE_MESSAGE);
  }
}
