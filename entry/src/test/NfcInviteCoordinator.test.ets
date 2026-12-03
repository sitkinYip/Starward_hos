import { describe, expect, it } from '@ohos/hypium';
import { SavedSession } from '../main/ets/business/CredentialStore';
import { GameFailure } from '../main/ets/business/models';
import { WidgetSnapshot } from '../main/ets/business/WidgetSnapshot';
import { HttpsGameRepository } from '../main/ets/data/HttpsGameRepository';
import { endsInviteForPrivacy, InviteActions, NfcInviteCoordinator } from '../main/ets/features/NfcInviteCoordinator';
import { SliceViewModel } from '../main/ets/features/SliceViewModel';
import { DeferredInviteLink } from '../main/ets/platform/DeferredInviteLink';
import { HostedPrivacyState } from '../main/ets/platform/HostedPrivacy';
import { LaunchRoutes, PUSH_OPEN_ACTION } from '../main/ets/platform/LaunchRoutes';
import { NfcInvite } from '../main/ets/platform/NfcInviteParser';
import { PLAYER_JSON } from './Contract.test';
import { StubTransport, TestCredentialStore } from './Repository.test';

const HOME_PLAYER: string = PLAYER_JSON.replace('"mustChangePassword":true', '"mustChangePassword":false');
const LIST: string = '{"items":[]}';
const TEMP: string = 'Virtual+Invite2026';
const NEW: string = 'VirtualUserChoice2026';

function card(account: string = 'alice', target: string = 'assignment1'): NfcInvite {
  return { account: account, initialPassword: TEMP, assignmentId: target };
}

function link(target: string = 'assignment1'): string {
  return 'https://starward.sitkin.top/nfc/invite?v=1&account=alice&initialPassword=' +
    encodeURIComponent(TEMP) + '&assignmentId=' + target;
}

function turn(): Promise<void> { return new Promise<void>((resolve: () => void) => { setTimeout(resolve, 0); }); }

class InviteFlow {
  readonly transport: StubTransport = new StubTransport();
  readonly store: TestCredentialStore = new TestCredentialStore();
  readonly vm: SliceViewModel = new SliceViewModel(new HttpsGameRepository('https://isolated.example',
    this.transport, false, this.store));
  readonly invite: NfcInviteCoordinator = new NfcInviteCoordinator();
  account: string = '';
  password: string = '';
  oldPassword: string = '';
  fills: number = 0;
  oldFills: number = 0;
  signouts: number = 0;
  saves: number = 0;
  targets: string[] = [];
  readonly actions: InviteActions = {
    fillLogin: (account: string, password: string) => { this.fills++; this.account = account; this.password = password; },
    fillOldPassword: (password: string) => { this.oldFills++; this.oldPassword = password; },
    signOut: () => { this.signouts++; this.vm.logout(true); },
    openAssignment: (target: string) => { this.targets.push(target); }
  };

  step(allowed: boolean = true, foreground: boolean = true, pendingRestore: boolean = false): void {
    this.invite.advance(this.vm, allowed, foreground, pendingRestore, this.actions);
  }

  receive(value: NfcInvite = card()): void { this.invite.receive(value, false); }

  saved(): void { this.store.saved = new SavedSession('synthetic-session', 'playeralice'); }

  async restore(player: string = PLAYER_JSON): Promise<void> {
    this.saved();
    this.transport.reply(200, player);
    if (player.includes('"mustChangePassword":false')) { this.transport.reply(200, LIST); }
    await this.vm.restoreSession();
  }

  replyLogin(player: string = PLAYER_JSON): void {
    this.transport.reply(200, '{"record":{"id":"playeralice"},"token":"synthetic-session"}');
    this.transport.reply(200, player);
    if (player.includes('"mustChangePassword":false')) {
      this.transport.reply(200, player);
      this.transport.reply(200, LIST);
    }
  }

  login(): Promise<void> {
    return this.invite.submitLogin(this.vm, this.account, this.password, () => { this.saves++; });
  }

  posts(): number { return this.transport.requests.filter(request => request.method === 'POST').length; }
}

export default function nfcInviteCoordinatorTests(): void {
  describe('NfcInviteCoordinator', () => {
    it('A01FirstPrivacyCleanupDoesNotConsumeOrAuthenticate', 0, async () => {
      LaunchRoutes.clear();
      const f = new InviteFlow();
      expect(LaunchRoutes.receiveInvite(link())).assertTrue();
      expect(f.invite.receiveLaunch(false)).assertEqual('accepted');
      f.step(false);
      f.vm.logout(true);
      LaunchRoutes.clear();
      await turn();
      f.step(false);
      expect(f.invite.stage).assertEqual('waitingPrivacy');
      expect(f.transport.requests.length + f.fills).assertEqual(0);
      f.step(true, true, true);
      expect(f.invite.stage).assertEqual('waitingRestore');
      await f.vm.restoreSession();
      f.step(true, false);
      expect(f.fills).assertEqual(0);
      f.step();
      expect(f.fills).assertEqual(1);
      expect(f.posts()).assertEqual(0);
    });

    it('A01RefusalWithdrawalAndCancellationDropThePendingFlow', 0, () => {
      expect(endsInviteForPrivacy(HostedPrivacyState.NEEDS_CONSENT, false, false)).assertFalse();
      expect(endsInviteForPrivacy(HostedPrivacyState.UNAVAILABLE, false, false)).assertFalse();
      expect(endsInviteForPrivacy(HostedPrivacyState.UNAVAILABLE, true, false)).assertFalse();
      expect(endsInviteForPrivacy(HostedPrivacyState.UNAVAILABLE, false, true)).assertTrue();
      expect(endsInviteForPrivacy(HostedPrivacyState.NEEDS_CONSENT, false, true)).assertTrue();
      expect(endsInviteForPrivacy(HostedPrivacyState.NEEDS_CONSENT, true, false)).assertTrue();
      expect(endsInviteForPrivacy(HostedPrivacyState.CONFIRMED_NOT_ALLOWED, false, false)).assertTrue();
      expect(endsInviteForPrivacy(HostedPrivacyState.ALLOWED, false, false)).assertFalse();
      expect(endsInviteForPrivacy(HostedPrivacyState.ALLOWED, false, true)).assertTrue();
      const f = new InviteFlow();
      f.receive();
      f.step(false);
      f.invite.cancel();
      f.step();
      expect(f.fills + f.targets.length + f.posts()).assertEqual(0);
      f.receive();
      f.step();
      f.invite.cancel();
      f.step(false);
      f.step();
      expect(f.invite.active()).assertFalse();
      expect(f.fills).assertEqual(1);
    });

    it('A01ReportedAgreementStillWaitsForConfirmedStateAfterTemporaryFailure', 0, () => {
      const f = new InviteFlow();
      f.receive();
      expect(endsInviteForPrivacy(HostedPrivacyState.UNAVAILABLE, false, false)).assertFalse();
      f.step(false);
      expect(f.fills + f.posts()).assertEqual(0);
      f.step();
      f.password = NEW;
      f.invite.editForm();
      f.invite.pauseForPrivacy();
      f.step(false);
      expect(f.fills).assertEqual(1);
      f.step(true);
      expect(f.fills).assertEqual(2);
      expect(f.account === 'alice' && f.password === '').assertTrue();
      expect(f.posts()).assertEqual(0);
    });

    it('A02ColdRestoreWaitsForVerifiedPlayerAndCompletion', 0, async () => {
      const f = new InviteFlow();
      f.saved();
      const reply = f.transport.deferTextReply();
      const restoring = f.vm.restoreSession();
      f.receive();
      f.step();
      await turn();
      expect(f.invite.stage).assertEqual('waitingRestore');
      expect(f.signouts + f.fills + f.posts()).assertEqual(0);
      f.transport.reply(200, LIST);
      reply(200, HOME_PLAYER);
      await restoring;
      f.step();
      expect(f.targets.join()).assertEqual('assignment1');
      expect(f.posts()).assertEqual(0);
    });

    it('A03PrefillOnceAndSubmitOnlyOnClickWithVaultSuppressed', 0, async () => {
      const f = new InviteFlow();
      f.receive();
      f.step();
      f.step();
      expect(f.account === 'alice' && f.password === TEMP).assertTrue();
      expect(f.fills).assertEqual(1);
      expect(f.posts()).assertEqual(0);
      f.replyLogin(HOME_PLAYER);
      await f.login();
      f.step();
      expect(f.saves).assertEqual(0);
      expect(f.posts()).assertEqual(1);
      expect(f.targets.join()).assertEqual('assignment1');
    });

    it('A02RestoreErrorAllowsExplicitFallbackToLogin', 0, async () => {
      const f = new InviteFlow();
      f.saved();
      f.transport.failure = new GameFailure('NETWORK_ERROR', '模拟恢复失败');
      f.receive();
      await f.vm.restoreSession();
      f.step();
      expect(f.vm.gate).assertEqual('restore-error');
      expect(f.fills + f.posts()).assertEqual(0);
      f.vm.logout(true);
      await turn();
      f.step();
      expect(f.account === 'alice' && f.password === TEMP).assertTrue();
    });

    it('A04RepeatedCardFocusesExistingAssignmentInNavigationStack', 0, async () => {
      const f = new InviteFlow();
      await f.restore(HOME_PLAYER);
      const paths = new NavPathStack();
      let current: string = '';
      let opens: number = 0;
      f.actions.openAssignment = (target: string): void => {
        if (LaunchRoutes.focusInviteAssignment(paths, current, target, false)) { return; }
        current = target;
        opens++;
        paths.pushPath({ name: 'assignment' }, false);
      };
      f.receive();
      f.step();
      paths.pushPath({ name: 'settings' }, false);
      f.receive();
      f.step();
      f.receive();
      f.step();
      expect(opens).assertEqual(1);
      expect(paths.getAllPathName().join()).assertEqual('assignment');
    });

    it('A04SameAccountWaitsForForegroundAndSecurityThenConsumesOnce', 0, async () => {
      const f = new InviteFlow();
      await f.restore(HOME_PLAYER);
      f.receive();
      f.step(true, false);
      f.vm.securityBusy = true;
      f.step();
      expect(f.invite.isCardPassword(TEMP)).assertFalse();
      f.vm.securityBusy = false;
      f.vm.securityUnconfirmed = true;
      f.step();
      expect(f.targets.length).assertEqual(0);
      f.vm.securityUnconfirmed = false;
      f.step();
      f.step();
      expect(f.targets.join()).assertEqual('assignment1');
      expect(f.fills + f.oldFills + f.posts() + f.signouts).assertEqual(0);
      expect(f.invite.isCardPassword(TEMP)).assertFalse();
    });

    it('A05OtherOwnerWaitsForBothWidgetAndCredentialDeletion', 0, async () => {
      const f = new InviteFlow();
      await f.restore();
      let releaseWidget: () => void = () => {};
      const widget = new Promise<void>((resolve: () => void) => { releaseWidget = resolve; });
      let widgetClears: number = 0;
      f.vm.attachWidgets((id: string) => id, async (snapshot: WidgetSnapshot | null) => {
        if (snapshot === null) { widgetClears++; await widget; }
      });
      f.store.deferClear();
      f.receive(card('another_guest'));
      f.step();
      f.step();
      expect(f.vm.gate).assertEqual('signout');
      f.store.releaseClear();
      await turn();
      f.step();
      expect(f.fills).assertEqual(0);
      expect(widgetClears).assertEqual(1);
      releaseWidget();
      await turn();
      f.step();
      expect(f.vm.gate).assertEqual('login');
      expect(f.store.saved === null).assertTrue();
      expect(f.account === 'another_guest' && f.password === TEMP).assertTrue();
      expect(f.signouts).assertEqual(1);
      expect(f.posts()).assertEqual(0);
      f.vm.detachWidgets();
    });

    for (const code of ['WIDGET_CLEAR_ERROR', 'CREDENTIAL_CLEAR_ERROR']) {
      it('A06StopsAt' + code, 0, async () => {
        const f = new InviteFlow();
        await f.restore();
        let fail: boolean = true;
        if (code === 'WIDGET_CLEAR_ERROR') {
          f.vm.attachWidgets((id: string) => id, async () => { if (fail) { throw new Error('Fixture unavailable'); } });
        } else { f.store.failClear = true; }
        f.receive(card('another_guest'));
        f.step();
        await turn();
        expect(f.vm.gate).assertEqual('signout-error');
        expect(f.vm.errorCode).assertEqual(code);
        f.step();
        f.step();
        expect(f.fills + f.posts()).assertEqual(0);
        expect(f.signouts).assertEqual(1);
        fail = false;
        f.store.failClear = false;
        f.vm.logout(true); // explicit retry on the existing error page
        await turn();
        f.step();
        expect(f.account).assertEqual('another_guest');
        f.vm.detachWidgets();
      });
    }

    it('A07ForcedFormUsesTheActualSuccessfulSubmission', 0, async () => {
      const f = new InviteFlow();
      f.receive();
      f.step();
      f.password = 'TypedVirtualCurrent';
      f.invite.editForm();
      f.replyLogin();
      await f.login();
      expect(f.vm.gate).assertEqual('password');
      f.oldPassword = ''; // the gate monitor resets the form before advancing
      f.step();
      expect(f.oldPassword === f.password).assertTrue();
      expect(f.saves).assertEqual(0);
      expect(f.posts()).assertEqual(1);
    });

    it('A06LoginCredentialCleanupFailurePreservesAccountOnExplicitRetry', 0, async () => {
      const f = new InviteFlow();
      f.receive();
      f.step();
      f.store.failClear = true;
      await f.login();
      expect(f.vm.gate).assertEqual('signout-error');
      expect(f.vm.errorCode).assertEqual('CREDENTIAL_CLEAR_ERROR');
      f.step();
      expect(f.posts()).assertEqual(0);
      f.store.failClear = false;
      f.vm.logout(true);
      await turn();
      f.step();
      expect(f.account === 'alice' && f.password === '' && f.fills === 2).assertTrue();
      f.password = NEW;
      f.replyLogin(HOME_PLAYER);
      await f.login();
      f.step();
      expect(f.targets.join()).assertEqual('assignment1');
    });

    it('A07bRestoredForcedSessionUsesOneEditableCandidateWithoutLogin', 0, async () => {
      const f = new InviteFlow();
      await f.restore();
      f.receive();
      f.step();
      expect(f.oldPassword === TEMP).assertTrue();
      expect(f.posts()).assertEqual(0);
      f.transport.reply(400, '{"error":{"code":"INVALID_PASSWORD","message":"当前密码不正确"}}');
      await f.invite.changePassword(f.vm, f.oldPassword, NEW, NEW);
      expect(f.vm.errorCode).assertEqual('INVALID_PASSWORD');
      f.oldPassword = 'CorrectedVirtualCurrent';
      f.invite.editForm();
      f.receive();
      f.step();
      expect(f.oldPassword === 'CorrectedVirtualCurrent').assertTrue();
      expect(f.oldFills).assertEqual(1);
      expect(f.posts()).assertEqual(1);
    });

    it('A08PasswordRotationKeepsTokenAndOpensTargetOnce', 0, async () => {
      const f = new InviteFlow();
      await f.restore();
      f.receive();
      f.step();
      f.transport.reply(200, '{"token":"synthetic-rotated","player":' + HOME_PLAYER + '}');
      f.transport.reply(200, HOME_PLAYER);
      f.transport.reply(200, LIST);
      await f.invite.changePassword(f.vm, f.oldPassword, NEW, NEW);
      f.step();
      f.step();
      expect(f.vm.gate).assertEqual('home');
      expect(f.store.saved?.token === 'synthetic-rotated').assertTrue();
      expect(f.targets.join()).assertEqual('assignment1');
      expect(f.invite.active()).assertFalse();
      expect(f.posts()).assertEqual(1);
    });

    it('A09FailureRefocusAndRetapPreserveTypedPassword', 0, async () => {
      const f = new InviteFlow();
      f.receive();
      f.step();
      f.transport.reply(400, '{"message":"登录凭据无效"}');
      await f.login();
      expect(f.vm.error.length > 0 && f.vm.gate === 'login').assertTrue();
      f.password = NEW;
      f.invite.editForm();
      f.step(true, false);
      f.receive();
      f.step();
      expect(f.fills).assertEqual(1);
      expect(f.password === NEW).assertTrue();
      expect(f.posts()).assertEqual(1);
      f.replyLogin(HOME_PLAYER);
      await f.login();
      f.step();
      expect(f.targets.join()).assertEqual('assignment1');
      expect(f.saves).assertEqual(1);
    });

    it('A10LostPasswordReplyRecoversOnlyAccountAndTarget', 0, async () => {
      const f = new InviteFlow();
      await f.restore();
      f.receive();
      f.step();
      f.transport.failure = new GameFailure('TIMEOUT', '模拟响应丢失');
      await f.invite.changePassword(f.vm, f.oldPassword, NEW, NEW);
      expect(f.vm.securityUnconfirmed).assertTrue();
      f.step();
      await f.invite.changePassword(f.vm, f.oldPassword, NEW, NEW);
      expect(f.posts()).assertEqual(1);
      f.invite.recoverPassword(f.vm.player.account);
      f.store.deferClear();
      f.vm.logout(true);
      f.step();
      expect(f.fills).assertEqual(0);
      expect(f.invite.isCardPassword(TEMP)).assertFalse();
      f.store.releaseClear();
      await turn();
      f.step();
      expect(f.account === 'alice' && f.password === '').assertTrue();
      f.receive();
      f.step();
      expect(f.password === '').assertTrue();
      f.transport.failure = null;
      f.password = NEW;
      f.replyLogin(HOME_PLAYER);
      await f.login();
      f.step();
      expect(f.targets.join()).assertEqual('assignment1');
      expect(f.posts()).assertEqual(2);
    });

    it('A10ConfirmedRotationWithFailedCredentialSaveAlsoRecoversWithoutTheCardPassword', 0, async () => {
      const f = new InviteFlow();
      await f.restore();
      f.receive();
      f.step();
      f.store.failSave = true;
      f.transport.reply(200, '{"token":"synthetic-rotated","player":' + HOME_PLAYER + '}');
      await f.invite.changePassword(f.vm, f.oldPassword, NEW, NEW);
      await turn();
      f.step();
      expect(f.vm.gate).assertEqual('login');
      expect(f.account === 'alice' && f.password === '' && f.fills === 1).assertTrue();
      expect(f.targets.length).assertEqual(0);
    });

    it('A11ChangingAccountCancelsAndAllowsOrdinaryLogin', 0, async () => {
      const f = new InviteFlow();
      f.receive(card('another_guest'));
      f.step();
      expect(f.invite.editAccount(' ANOTHER_GUEST ')).assertFalse();
      expect(f.invite.editAccount('alice')).assertTrue();
      f.account = 'alice';
      f.password = NEW;
      f.replyLogin(HOME_PLAYER);
      await f.login();
      f.step();
      expect(f.saves).assertEqual(1);
      expect(f.targets.length + f.signouts).assertEqual(0);
    });

    it('A11ChangedSubmissionCannotSaveAnUneditedCardPassword', 0, async () => {
      const f = new InviteFlow();
      f.receive(card('another_guest'));
      f.step();
      f.account = 'alice';
      f.replyLogin(HOME_PLAYER);
      await f.login();
      f.step();
      expect(f.vm.gate).assertEqual('home');
      expect(f.targets.length + f.saves).assertEqual(0);
    });

    it('A12ConflictingCardsAndStaleLoginCannotChangeNewFlow', 0, async () => {
      const f = new InviteFlow();
      f.receive();
      f.step();
      const reply = f.transport.deferTextReply();
      const pending = f.login();
      await turn();
      expect(f.invite.receive(card(), true)).assertEqual('duplicate');
      expect(f.invite.receive(card('other'), true)).assertEqual('busy');
      f.invite.cancel();
      f.vm.logout(true);
      await turn();
      expect(f.invite.receive(card('other', 'new_goal'), false)).assertEqual('accepted');
      f.step();
      reply(200, '{"token":"stale-fixture","record":{"id":"playeralice"}}');
      await pending;
      f.step();
      expect(f.account).assertEqual('other');
      expect(f.targets.length + f.oldFills + f.signouts).assertEqual(0);
      expect(f.fills).assertEqual(2);
      expect(f.vm.gate).assertEqual('login');
      expect(f.invite.stage).assertEqual('awaitingLogin');
    });

    it('A12MismatchedVerifiedAccountDropsTarget', 0, async () => {
      const f = new InviteFlow();
      f.receive();
      f.step();
      f.replyLogin(PLAYER_JSON.replace('"account":"alice"', '"account":"other"'));
      await f.login();
      f.step();
      expect(f.invite.active()).assertFalse();
      expect(f.oldFills + f.signouts + f.targets.length).assertEqual(0);
    });

    it('A12OtherLaunchesLeaveActivePasswordDraftAndTargetIntact', 0, async () => {
      LaunchRoutes.clear();
      const f = new InviteFlow();
      await f.restore();
      LaunchRoutes.receiveInvite(link());
      expect(f.invite.receiveLaunch(false)).assertEqual('accepted');
      f.step();
      f.oldPassword = NEW;
      f.invite.editForm();
      LaunchRoutes.receive('starward://assignment/legacy');
      expect(f.invite.receiveLaunch(true)).assertEqual('none');
      expect(LaunchRoutes.take()).assertEqual('');
      LaunchRoutes.receiveInvite(link('later'));
      expect(f.invite.receiveLaunch(true)).assertEqual('busy');
      f.step();
      expect(f.oldPassword === NEW && f.oldFills === 1).assertTrue();
      expect(f.invite.stage).assertEqual('awaitingPassword');
      f.invite.cancel();
      LaunchRoutes.receiveInvite(link());
      expect(f.invite.receiveLaunch(true)).assertEqual('busy');
      expect(f.invite.active()).assertFalse();
    });

    it('A13UnavailableAssignmentUsesExistingReadAndError', 0, async () => {
      const f = new InviteFlow();
      await f.restore(HOME_PLAYER);
      f.receive();
      f.step();
      f.transport.reply(403, '{"error":{"code":"FORBIDDEN","message":"无权查看此场次"}}');
      await f.vm.openAssignment(f.targets[0]);
      expect(f.vm.detail.id).assertEqual('');
      expect(f.vm.detailError).assertContain('无权查看此场次');
      expect(f.vm.gate).assertEqual('home');
      expect(f.posts()).assertEqual(0);
      f.step();
      expect(f.targets.length).assertEqual(1);
    });

    it('A14ValidInviteReplacesAllPendingKindsInvalidInputDoesNot', 0, () => {
      LaunchRoutes.clear();
      const params: Record<string, Object> = { 'starwardPushVersion': '1', 'starwardPushKind': 'inbox',
        'starwardPushEventId': 'event1', 'starwardPushProfileId': 'opaque-profile-first' };
      expect(LaunchRoutes.receive('starward://assignment/legacy')).assertTrue();
      expect(LaunchRoutes.receiveInvite(link() + '#')).assertFalse();
      expect(LaunchRoutes.pending).assertEqual('legacy');
      expect(LaunchRoutes.receiveInvite(link())).assertTrue();
      expect(LaunchRoutes.take()).assertEqual('');
      expect(LaunchRoutes.takeInvite()?.assignmentId).assertEqual('assignment1');
      expect(LaunchRoutes.receivePush(PUSH_OPEN_ACTION, params)).assertTrue();
      LaunchRoutes.receiveInvite(link());
      expect(LaunchRoutes.nextPush()).assertNull();
      LaunchRoutes.takeInvite();
      expect(LaunchRoutes.receiveWidget('12345', '{"starwardWidgetVersion":"1","intent":"journey"}')).assertTrue();
      LaunchRoutes.receiveInvite(link());
      expect(LaunchRoutes.nextWidget()).assertNull();
      LaunchRoutes.receiveInvite(link('different'));
      expect(LaunchRoutes.takeInviteConflict()).assertTrue();
      expect(LaunchRoutes.takeInvite()?.assignmentId).assertEqual('assignment1');
      expect(LaunchRoutes.receive('starward://assignment/legacy')).assertTrue();
      expect(LaunchRoutes.take()).assertEqual('legacy');
      LaunchRoutes.clear();
    });

    it('L04DeferredReadOnceAfterConsentAndDirectWantWinsRace', 0, async () => {
      const reader = new DeferredInviteLink();
      let resolveLink: (value: string) => void = () => {};
      let reads: number = 0;
      let deliveries: number = 0;
      const pop = (): Promise<string> => {
        reads++;
        return new Promise<string>((resolve: (value: string) => void) => { resolveLink = resolve; });
      };
      const deliver = (_uri: string): boolean => { deliveries++; return true; };
      await reader.read(() => false, deliver, pop);
      expect(reads).assertEqual(0);
      const pending = reader.read(() => true, deliver, pop);
      await reader.read(() => true, deliver, pop);
      reader.supersede();
      resolveLink(link());
      expect(await pending).assertFalse();
      expect(deliveries).assertEqual(0);
      expect(reads).assertEqual(1);
      const first = new DeferredInviteLink();
      LaunchRoutes.clear();
      await first.read(() => true, (uri: string) => LaunchRoutes.receiveInvite(uri), async () => link());
      expect(LaunchRoutes.takeInvite()?.assignmentId).assertEqual('assignment1');
    });

    it('L05EmptyMalformedTimeoutAndPlatformErrorOfferRetap', 0, async () => {
      const deliver = (uri: string): boolean => LaunchRoutes.receiveInvite(uri);
      for (const value of ['', 'invalid']) {
        expect(await new DeferredInviteLink().read(() => true, deliver, async () => value)).assertTrue();
      }
      expect(await new DeferredInviteLink().read(() => true, deliver, async () => { throw new Error('fixture'); }))
        .assertTrue();
      let finish: (value: string) => void = () => {};
      const late = new Promise<string>((resolve: (value: string) => void) => { finish = resolve; });
      expect(await new DeferredInviteLink().read(() => true, deliver, () => late, 1)).assertTrue();
      finish(link());
      await turn();
      expect(LaunchRoutes.takeInvite()).assertNull();
    });

    it('L04RevokedPrivacyDropsLateDeferredLink', 0, async () => {
      const reader = new DeferredInviteLink();
      let allowed: boolean = true;
      let finish: (value: string) => void = () => {};
      const late = new Promise<string>((resolve: (value: string) => void) => { finish = resolve; });
      const reading = reader.read(() => allowed, (uri: string) => LaunchRoutes.receiveInvite(uri), () => late);
      allowed = false;
      finish(link());
      expect(await reading).assertFalse();
      expect(LaunchRoutes.takeInvite()).assertNull();
    });
  });
}
