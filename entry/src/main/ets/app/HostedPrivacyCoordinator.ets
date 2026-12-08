import { common } from '@kit.AbilityKit';
import { UIContext } from '@kit.ArkUI';
import { endsInviteForPrivacy, NfcInviteCoordinator } from '../features/NfcInviteCoordinator';
import { AppEnvironment } from '../platform/AppEnvironment';
import { HostedPrivacy, HostedPrivacyRequestResult, HostedPrivacyState } from '../platform/network/HostedPrivacy';
import { LaunchRoutes } from '../platform/routing/LaunchRoutes';
import { StarwardFeedback } from '../ui/core/StarwardFeedback';

export interface HostedPrivacyActions {
  isForeground: () => boolean;
  cancelInvite: () => void;
  showRetapHint: () => void;
  restoreIfReady: () => void;
  revokeSession: () => void;
  suspendSession: () => void;
}

@ObservedV2
export class HostedPrivacyCoordinator {
  @Trace allowed: boolean = !AppEnvironment.hostedPrivacy;
  @Trace busy: boolean = false;
  @Trace error: string = '';
  @Trace restorePending: boolean = true;
  @Trace active: boolean = false;
  private ownerRevision: number = 0;
  private revocationHandled: boolean = false;
  private lastConfirmedAllowed: boolean = false;
  private unsubscribe: (() => void) | null = null;
  private readonly invite: NfcInviteCoordinator;
  private readonly actions: HostedPrivacyActions;

  constructor(invite: NfcInviteCoordinator, actions: HostedPrivacyActions) {
    this.invite = invite;
    this.actions = actions;
  }

  start(): void { this.active = true; }

  subscribe(): void {
    if (!AppEnvironment.hostedPrivacy) { return; }
    this.unsubscribe = HostedPrivacy.subscribe(() => { this.checkHostedPrivacy(); });
    this.checkHostedPrivacy();
  }

  stop(): void {
    this.active = false;
    this.ownerRevision++;
    this.busy = false;
    this.error = '';
    this.unsubscribe?.();
    this.unsubscribe = null;
  }

  checkHostedPrivacy(declined: boolean = false): boolean {
    if (!this.active) { return false; }
    const state: HostedPrivacyState = HostedPrivacy.getState();
    if (endsInviteForPrivacy(state, this.lastConfirmedAllowed, declined)) { this.actions.cancelInvite(); }
    if (state === HostedPrivacyState.ALLOWED) {
      this.lastConfirmedAllowed = true;
      this.allowed = true;
      this.revocationHandled = false;
      this.actions.restoreIfReady();
      if (this.actions.isForeground()) { this.readDeferredInvite(); }
      return true;
    }
    if (state === HostedPrivacyState.CONFIRMED_NOT_ALLOWED || state === HostedPrivacyState.NEEDS_CONSENT) {
      this.lastConfirmedAllowed = false;
      this.allowed = false;
      this.restorePending = true;
      if (!this.revocationHandled) {
        this.revocationHandled = true;
        this.actions.revokeSession();
      }
    } else if (this.allowed) {
      this.actions.suspendSession();
    }
    return false;
  }

  private readDeferredInvite(): void {
    const inviteRevision: number = this.invite.revision;
    // 延迟链接返回时重新确认托管协议及邀请代次。
    void LaunchRoutes.deferred.read(() => this.active && this.allowed &&
      HostedPrivacy.getState() === HostedPrivacyState.ALLOWED,
      (uri: string): boolean => LaunchRoutes.receiveInvite(uri)).then((retap: boolean) => {
      if (retap && this.active && this.allowed && this.invite.revision === inviteRevision) {
        this.actions.showRetapHint();
      }
    });
  }

  async requestHostedPrivacy(uiContext: UIContext): Promise<void> {
    if (!this.active || !this.actions.isForeground() || this.busy || this.checkHostedPrivacy()) { return; }
    const context = uiContext.getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined) {
      this.error = '暂时无法打开隐私确认，请重试。';
      return;
    }
    const revision: number = this.ownerRevision;
    const inviteRevision: number = this.invite.revision;
    this.error = '';
    this.busy = true;
    const result: HostedPrivacyRequestResult = await HostedPrivacy.requestConsent(context);
    if (!this.active || revision !== this.ownerRevision) { return; }
    this.busy = false;
    if (!this.checkHostedPrivacy(result === HostedPrivacyRequestResult.DECLINED_OR_CANCELLED &&
      inviteRevision === this.invite.revision) && result === HostedPrivacyRequestResult.LAUNCH_FAILED) {
      this.error = '暂时无法打开隐私确认，请重试。';
    }
  }

  async openHostedPrivacyPolicy(uiContext: UIContext): Promise<void> {
    if (!this.active || !this.actions.isForeground()) { return; }
    const revision: number = this.ownerRevision;
    const context = uiContext.getHostContext() as common.UIAbilityContext | undefined;
    const opened: boolean = context !== undefined && await HostedPrivacy.openPolicy(context);
    if (!opened && this.active && this.actions.isForeground() && revision === this.ownerRevision) {
      StarwardFeedback.toast(uiContext, '暂时无法打开隐私政策，请稍后重试。');
    }
  }
}
