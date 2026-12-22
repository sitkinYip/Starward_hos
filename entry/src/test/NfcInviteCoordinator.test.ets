import { describe, expect, it, MockKit } from '@ohos/hypium';
import { SavedSession } from '../main/ets/business/CredentialStore';
import { GameFailure } from '../main/ets/business/Models';
import { WidgetSnapshot } from '../main/ets/business/WidgetSnapshot';
import { HttpsGameRepository } from '../main/ets/data/HttpsGameRepository';
import { endsInviteForPrivacy, InviteActions, NfcInviteCoordinator } from '../main/ets/features/NfcInviteCoordinator';
import { AppSessionViewModel } from '../main/ets/features/AppSessionViewModel';
import { DeferredInviteLink } from '../main/ets/platform/routing/DeferredInviteLink';
import { HostedPrivacyState } from '../main/ets/platform/network/HostedPrivacy';
import { LaunchRoutes, PUSH_OPEN_ACTION } from '../main/ets/platform/routing/LaunchRoutes';
import { NfcInvite } from '../main/ets/platform/routing/NfcInviteParser';
import { PLAYER_JSON } from './Contract.test';
import { StubTransport, TestCredentialStore } from './Repository.test';

const HOME_PLAYER: string = PLAYER_JSON.replace('"mustChangePassword":true', '"mustChangePassword":false');
const LIST: string = '{"items":[]}';
const TEMP: string = 'Virtual+Invite2026';
const NEW: string = 'VirtualUserChoice2026';
const INVITE_LINK: string = 'https://starward.sitkin.top/nfc/invite?v=1';
const DEEP_LINK: string = 'starward://invite?v=1';

function card(account: string = 'alice', target: string = 'assignment1', password: string = TEMP): NfcInvite {
  return { account: account, initialPassword: password, assignmentId: target, code: '', letterId: '', loginRevision: 0 };
}

function link(target: string = 'assignment1', prefix: string = INVITE_LINK): string {
  return prefix + '&account=alice&initialPassword=' + encodeURIComponent(TEMP) + '&assignmentId=' + target;
}

function configuration(account: string, task: string, letter: string): string {
  return '{"code":"Star_01","account":"' + account + '","assignmentId":"' + task + '","letterId":"' + letter +
    '","revision":4,"loginRevision":2,"fieldSources":{"account":"cloud","assignmentId":"cloud","letterId":"cloud",' +
    '"theme":"cloud","to":"cloud","title":"cloud","note":"cloud","meta":"cloud","cta":"cloud"}}';
}

function turn(): Promise<void> { return new Promise<void>((resolve: () => void) => { setTimeout(resolve, 0); }); }

interface RestoreCase {
  name: string;
  query: string;
  target: string;
}

class InviteFlow {
  readonly transport: StubTransport = new StubTransport();
  readonly store: TestCredentialStore = new TestCredentialStore();
  readonly vm: AppSessionViewModel = new AppSessionViewModel(new HttpsGameRepository('https://isolated.example',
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
  letters: string[] = [];
  hint: string = '';
  readonly actions: InviteActions = {
    resume: () => this.step(),
    feedback: (message: string) => { this.hint = message; },
    openLetter: (id: string, target: string) => { this.letters.push(id + ':' + target); },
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

  rotate(player: string = HOME_PLAYER): Promise<void> {
    this.transport.reply(200, '{"token":"synthetic-rotated","player":' + player + '}');
    this.transport.reply(200, player);
    this.transport.reply(200, LIST);
    return this.invite.changePassword(this.vm, this.oldPassword, NEW, NEW);
  }

  posts(): number { return this.transport.requests.filter(request => request.method === 'POST').length; }
}

export default function nfcInviteCoordinatorTests(): void {
  describe('NfcInviteCoordinator', () => {
    it('shortPasswordOnlySurvivesMatchingLoginBinding', 0, async () => {
      for (const version of [0, 1, 2, 3]) {
        const f = new InviteFlow();
        const invite = card('', '');
        invite.code = 'Star_01';
        invite.loginRevision = version;
        f.receive(invite);
        f.transport.reply(200, configuration('alice', '', ''));
        f.step();
        await turn();
        expect(f.account).assertEqual('alice');
        expect(f.password).assertEqual(version === 2 ? TEMP : '');
        expect(f.posts()).assertEqual(0);
      }
    });

    it('fixedTargetConflictAndBadSourcesNeverSwitchOrNavigate', 0, async () => {
      const body: string = configuration('other', 'Task_1', 'new');
      for (const reply of [body.replace('"assignmentId":"cloud"', '"assignmentId":"link"'),
        body.replace('"cloud"', '"unknown"'), body.replace('Star_01', 'Star_02'),
        body.replace('"loginRevision":2', '"loginRevision":0')]) {
        const f = new InviteFlow();
        await f.restore(HOME_PLAYER);
        const invite = card('alice', 'wrong');
        invite.code = 'Star_01';
        f.receive(invite);
        f.transport.reply(200, reply);
        f.step();
        await turn();
        expect(f.signouts + f.targets.length + f.letters.length).assertEqual(0);
        expect(f.vm.gate).assertEqual('home');
        expect(f.invite.active()).assertFalse();
      }
    });

    it('mixedSourcesIgnoreDisabledAccountAndNeverRestoreOldLetter', 0, async () => {
      const f = new InviteFlow();
      await f.restore(HOME_PLAYER);
      const invite = card('other', 'Task_1');
      invite.code = 'Star_01';
      invite.letterId = 'old';
      const body: string = configuration('', 'Task_1', 'new').replace('"account":"cloud"', '"account":"off"')
        .replace('"assignmentId":"cloud"', '"assignmentId":"link"');
      for (const reply of [body, body.replace('"new"', '""')]) {
        f.receive(invite);
        f.transport.reply(200, reply);
        f.step();
        await turn();
      }
      expect(f.signouts).assertEqual(0);
      expect(f.letters.join(',')).assertEqual('new:Task_1');
      expect(f.targets.join(',')).assertEqual('Task_1');
    });

    it('cloudTargetOverridesStaticValuesAndNeverTransfersAnotherAccountsPassword', 0, async () => {
      const f = new InviteFlow();
      const invite = card('other', 'stale');
      invite.code = 'Star_01';
      invite.letterId = 'old';
      f.receive(invite);
      const reply = configuration('alice', 'fresh', 'new');
      f.transport.reply(200, reply);
      f.step(false);
      expect(f.transport.requests.length).assertEqual(0);
      f.step();
      expect(f.invite.stage).assertEqual('resolvingCode');
      await turn();
      expect(f.account).assertEqual('alice');
      expect(f.password).assertEqual('');
      expect(f.posts()).assertEqual(0);
      const signedIn = new InviteFlow();
      await signedIn.restore(HOME_PLAYER);
      signedIn.receive(invite);
      signedIn.transport.reply(200, reply);
      signedIn.step();
      await turn();
      expect(signedIn.letters.join(',')).assertEqual('new:fresh');
      expect(signedIn.signouts + signedIn.targets.length).assertEqual(0);
    });

    it('expiredOrSupersededCloudCardNeverNavigatesOrSignsOut', 0, async () => {
      const f = new InviteFlow();
      await f.restore(HOME_PLAYER);
      const first = card('', '', '');
      first.code = 'Star_01';
      f.receive(first);
      const finish = f.transport.deferTextReply();
      f.step();
      const replacement = card('', '', '');
      replacement.code = 'Star_02';
      f.receive(replacement);
      f.transport.reply(404, '{}');
      f.step();
      await turn();
      expect(f.hint.includes('失效')).assertTrue();
      finish(200, configuration('other', 'wrong', 'wrong'));
      await turn();
      f.receive(first);
      f.transport.deferNext();
      f.step();
      f.invite.pauseResolution();
      f.transport.complete(200, configuration('alice', 'stale', ''));
      await turn();
      expect(f.signouts + f.targets.length + f.letters.length).assertEqual(0);
      expect(f.vm.gate).assertEqual('home');
      f.transport.reply(200, configuration('alice', 'current', ''));
      f.step();
      await turn();
      expect(f.targets.join(',')).assertEqual('current');
    });

    it('homeLetterPushRequiresValidTargetAndConsumesAnEventOnce', 0, () => {
      LaunchRoutes.clear();
      const payload: Record<string, Object> = { 'starwardPushVersion': '1', 'starwardPushKind': 'home_letter',
        'starwardPushEventId': 'letter_event', 'starwardPushProfileId': 'profile_12345678', 'starwardPushTargetId': '../other' };
      expect(LaunchRoutes.receivePush(PUSH_OPEN_ACTION, payload)).assertFalse();
      payload['starwardPushTargetId'] = 'mail-01';
      expect(LaunchRoutes.receivePush(PUSH_OPEN_ACTION, payload)).assertTrue();
      const route = LaunchRoutes.nextPush();
      expect(route?.target).assertEqual('mail-01');
      expect(route !== null && LaunchRoutes.consumePush(route)).assertTrue();
      expect(LaunchRoutes.receivePush(PUSH_OPEN_ACTION, payload)).assertFalse();
      LaunchRoutes.clear();
    });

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
      paths.pushPath({ name: 'settings' }, false);
      f.receive(card('', 'assignment1', ''));
      f.step();
      f.receive(card('', 'assignment1', ''));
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

    const accountQuery: string = '&account=alice';
    const credentialsQuery: string = accountQuery + '&initialPassword=' + encodeURIComponent(TEMP);
    const targetQuery: string = '&assignmentId=Goal-A';
    const restoreCases: RestoreCase[] = [
      { name: 'LaunchOnly', query: '', target: '' },
      { name: 'TargetOnly', query: targetQuery, target: 'Goal-A' },
      { name: 'AccountOnly', query: accountQuery, target: '' },
      { name: 'AccountTarget', query: accountQuery + targetQuery, target: 'Goal-A' },
      { name: 'AccountPassword', query: credentialsQuery, target: '' },
      { name: 'FullCard', query: credentialsQuery + targetQuery, target: 'Goal-A' }
    ];
    for (const prefix of [INVITE_LINK, DEEP_LINK]) {
      const suitePrefix: string = prefix === DEEP_LINK ? 'DeepLinkColdRestore' : 'OptionalColdRestore';
      for (const variant of restoreCases) {
        it(suitePrefix + variant.name, 0, async () => {
          LaunchRoutes.clear();
          const f = new InviteFlow();
          const active: boolean = variant.query.length > 0;
          expect(LaunchRoutes.receiveInvite(prefix + variant.query)).assertTrue();
          expect(f.invite.receiveLaunch(false)).assertEqual(active ? 'accepted' : 'none');
          f.step(false);
          expect(f.invite.stage).assertEqual(active ? 'waitingPrivacy' : 'idle');
          expect(f.transport.requests.length).assertEqual(0);
          f.step(true, true, true);
          f.saved();
          const reply = f.transport.deferTextReply();
          const restoring = f.vm.restoreSession();
          await turn();
          f.step();
          expect(f.invite.stage).assertEqual(active ? 'waitingRestore' : 'idle');
          f.transport.reply(200, LIST);
          reply(200, HOME_PLAYER);
          await restoring;
          f.step(true, false);
          expect(f.targets.length).assertEqual(0);
          f.step();
          f.step();
          expect(f.targets.length).assertEqual(variant.target.length > 0 ? 1 : 0);
          expect(f.targets.join()).assertEqual(variant.target);
          expect(f.vm.gate).assertEqual('home');
          expect(f.signouts + f.fills + f.oldFills + f.posts()).assertEqual(0);
          expect(f.invite.active()).assertFalse();
          expect(f.invite.isCardPassword(TEMP)).assertFalse();
        });
      }
    }

    it('DeepLinkNotifiesForegroundCoordinatorAndKeepsTheDraftOnRepeatedLaunches', 0, async () => {
      LaunchRoutes.clear();
      const f = new InviteFlow();
      const results: string[] = [];
      const listener = (_id: string): void => {
        results.push(f.invite.receiveLaunch(false));
        f.step();
      };
      LaunchRoutes.subscribe(listener);
      try {
        const editedPassword: string = 'TypedVirtualCurrent2026';
        expect(LaunchRoutes.receiveInvite(link('Goal-A', DEEP_LINK))).assertTrue();
        expect(f.account === 'alice' && f.password === TEMP).assertTrue();
        expect(f.posts()).assertEqual(0);
        f.password = editedPassword;
        f.invite.editForm();
        expect(LaunchRoutes.receiveInvite(DEEP_LINK)).assertTrue();
        expect(LaunchRoutes.receiveInvite(link('Goal-A'))).assertTrue();
        expect(results.join()).assertEqual('accepted,duplicate');
        expect(f.fills === 1 && f.password === editedPassword).assertTrue();
        f.replyLogin();
        await f.login();
        f.step();
        expect(f.invite.stage).assertEqual('awaitingPassword');
        expect(f.oldPassword === editedPassword).assertTrue();
        await f.rotate();
        f.step();
        f.step();
        expect(f.vm.gate).assertEqual('home');
        expect(f.posts()).assertEqual(2);
        expect(f.targets.join()).assertEqual('Goal-A');
        expect(f.invite.active()).assertFalse();
      } finally {
        LaunchRoutes.unsubscribe(listener);
        LaunchRoutes.clear();
      }
    });

    it('DeepLinkKeepsLegacyAssignmentPushAndWidgetDispatchSeparate', 0, () => {
      LaunchRoutes.clear();
      try {
        const legacy: string = 'starward://assignment/legacy';
        const invite: string = DEEP_LINK + targetQuery;
        const push: Record<string, Object> = { 'starwardPushVersion': '1', 'starwardPushKind': 'inbox',
          'starwardPushEventId': 'event1', 'starwardPushProfileId': 'opaque-profile-first' };
        expect(LaunchRoutes.receiveInvite(legacy)).assertFalse();
        expect(LaunchRoutes.receive(invite)).assertFalse();
        expect(LaunchRoutes.receive(legacy)).assertTrue();
        expect(LaunchRoutes.receiveInvite(invite + '#')).assertFalse();
        expect(LaunchRoutes.receiveInvite(DEEP_LINK)).assertTrue();
        expect(LaunchRoutes.take()).assertEqual('legacy');
        expect(LaunchRoutes.takeInvite()).assertNull();

        expect(LaunchRoutes.receive(legacy)).assertTrue();
        expect(LaunchRoutes.receiveInvite(invite)).assertTrue();
        expect(LaunchRoutes.take()).assertEqual('');
        expect(LaunchRoutes.takeInvite()?.assignmentId).assertEqual('Goal-A');
        expect(LaunchRoutes.receivePush(PUSH_OPEN_ACTION, push)).assertTrue();
        expect(LaunchRoutes.receiveInvite(DEEP_LINK)).assertTrue();
        expect(LaunchRoutes.nextPush()?.kind).assertEqual('inbox');
        expect(LaunchRoutes.receiveInvite(invite)).assertTrue();
        expect(LaunchRoutes.nextPush()).assertNull();
        LaunchRoutes.takeInvite();

        expect(LaunchRoutes.receiveWidget('12345', '{"starwardWidgetVersion":"1","intent":"journey"}')).assertTrue();
        expect(LaunchRoutes.receiveInvite(DEEP_LINK)).assertTrue();
        expect(LaunchRoutes.nextWidget()?.kind).assertEqual('journey');
        expect(LaunchRoutes.receiveInvite(invite)).assertTrue();
        expect(LaunchRoutes.nextWidget()).assertNull();
        expect(LaunchRoutes.takeInvite()?.assignmentId).assertEqual('Goal-A');
      } finally {
        LaunchRoutes.clear();
      }
    });

    it('LaunchOnlySupersedesAnInflightDeferredLinkWithoutDispatching', 0, async () => {
      LaunchRoutes.clear();
      LaunchRoutes.receive('starward://assignment/earlier');
      const reader = new DeferredInviteLink();
      const mocker = new MockKit();
      mocker.mockProperty(LaunchRoutes, 'deferred', reader);
      let notifications: number = 0;
      const listener = (_id: string): void => { notifications++; };
      LaunchRoutes.subscribe(listener);
      try {
        let finish: (value: string) => void = () => {};
        const reading = reader.read(() => true, (uri: string) => LaunchRoutes.receiveInvite(uri),
          () => new Promise<string>((resolve: (value: string) => void) => { finish = resolve; }));
        expect(LaunchRoutes.receiveInvite(INVITE_LINK)).assertTrue();
        finish(link());
        expect(await reading).assertFalse();
        expect(notifications).assertEqual(0);
        expect(LaunchRoutes.takeInvite()).assertNull();
        expect(LaunchRoutes.take()).assertEqual('earlier');
      } finally {
        LaunchRoutes.unsubscribe(listener);
        mocker.clear(LaunchRoutes);
        LaunchRoutes.clear();
      }
    });

    it('LaunchOnlyKeepsQueuedInvitationAndActiveLoginDraft', 0, () => {
      LaunchRoutes.clear();
      const f = new InviteFlow();
      f.invite.receive(card('', '', ''), true);
      expect(f.invite.active()).assertFalse();
      LaunchRoutes.receiveInvite(link());
      LaunchRoutes.receiveInvite(INVITE_LINK);
      expect(f.invite.receiveLaunch(false)).assertEqual('accepted');
      f.step();
      f.password = NEW;
      f.invite.editForm();
      const revision: number = f.invite.revision;
      LaunchRoutes.receiveInvite(INVITE_LINK);
      expect(f.invite.receiveLaunch(true)).assertEqual('none');
      f.step();
      expect(f.invite.revision).assertEqual(revision);
      expect(f.fills === 1 && f.password === NEW).assertTrue();
      expect(f.signouts + f.posts() + f.targets.length).assertEqual(0);
    });

    it('TargetOnlyKeepsDraftAcrossAccountEditsAndOrdinaryLogin', 0, async () => {
      const f = new InviteFlow();
      f.account = 'first_guest';
      f.password = NEW;
      LaunchRoutes.receiveInvite(INVITE_LINK + targetQuery);
      expect(f.invite.receiveLaunch(false, true)).assertEqual('accepted');
      f.step();
      expect(f.account === 'first_guest' && f.password === NEW).assertTrue();
      expect(f.invite.editAccount('')).assertFalse();
      expect(f.invite.editAccount('other')).assertFalse();
      f.account = 'other';
      f.replyLogin(HOME_PLAYER.replace('"account":"alice"', '"account":"other"'));
      await f.login();
      f.vm.securityUnconfirmed = true;
      f.step();
      expect(f.targets.length).assertEqual(0);
      f.vm.securityUnconfirmed = false;
      f.step();
      f.step();
      expect(f.saves).assertEqual(1);
      expect(f.fills + f.oldFills + f.signouts).assertEqual(0);
      expect(f.targets.join()).assertEqual('Goal-A');
    });

    it('TargetOnlyWaitsForManualForcedChangeAfterAnyLogin', 0, async () => {
      const f = new InviteFlow();
      f.receive(card('', 'Goal-A', ''));
      f.step();
      f.account = 'other';
      f.password = TEMP;
      f.replyLogin(PLAYER_JSON.replace('"account":"alice"', '"account":"other"'));
      await f.login();
      f.step();
      expect(f.invite.stage).assertEqual('awaitingPassword');
      expect(f.targets.length + f.fills + f.oldFills + f.signouts).assertEqual(0);
      f.oldPassword = TEMP;
      await f.rotate(HOME_PLAYER.replace('"account":"alice"', '"account":"other"'));
      f.step();
      f.step();
      expect(f.vm.gate).assertEqual('home');
      expect(f.targets.join()).assertEqual('Goal-A');
      expect(f.posts()).assertEqual(2);
    });

    it('TargetOnlyKeepsUnboundTargetThroughPasswordRecovery', 0, async () => {
      const f = new InviteFlow();
      await f.restore();
      f.oldPassword = TEMP;
      expect(f.invite.receive(card('', 'Goal-A', ''), false, true)).assertEqual('accepted');
      f.step();
      expect(f.oldPassword === TEMP && f.oldFills === 0).assertTrue();
      f.transport.failure = new GameFailure('TIMEOUT', '模拟响应丢失');
      await f.invite.changePassword(f.vm, f.oldPassword, NEW, NEW);
      expect(f.vm.securityUnconfirmed).assertTrue();
      f.invite.recoverPassword(f.vm.player.account);
      f.vm.logout(true);
      await turn();
      f.step();
      expect(f.invite.stage).assertEqual('awaitingLogin');
      expect(f.invite.editAccount('another_guest')).assertFalse();
      expect(f.fills + f.signouts + f.targets.length).assertEqual(0);
      f.transport.failure = null;
      f.account = 'another_guest';
      f.password = NEW;
      f.replyLogin(HOME_PLAYER.replace('"account":"alice"', '"account":"another_guest"'));
      await f.login();
      f.step();
      expect(f.targets.join()).assertEqual('Goal-A');
    });

    it('CancellingTargetOnlyDuringOrdinaryLoginDropsJustTheTarget', 0, async () => {
      const f = new InviteFlow();
      f.account = 'alice';
      f.password = NEW;
      const reply = f.transport.deferTextReply();
      const pending = f.login();
      await turn();
      expect(f.invite.receive(card('', 'Goal-A', ''), true, true)).assertEqual('accepted');
      f.step();
      expect(f.invite.hasAccount()).assertFalse();
      f.invite.cancel();
      f.transport.reply(200, HOME_PLAYER);
      f.transport.reply(200, HOME_PLAYER);
      f.transport.reply(200, LIST);
      reply(200, '{"token":"synthetic-session","record":{"id":"playeralice"}}');
      await pending;
      f.step();
      expect(f.vm.gate).assertEqual('home');
      expect(f.saves).assertEqual(1);
      expect(f.fills + f.oldFills + f.signouts + f.targets.length).assertEqual(0);
    });

    for (const target of ['', 'Goal-A']) {
      it('AccountWithoutPasswordFillsOnceThenManualChange' + (target ? 'WithTarget' : 'WithoutTarget'), 0, async () => {
        const f = new InviteFlow();
        f.account = 'previous';
        f.password = TEMP;
        const invite = card('alice', target, '');
        expect(f.invite.receive(invite, false, true)).assertEqual('accepted');
        f.step();
        expect(f.account === 'alice' && f.password === '').assertTrue();
        f.password = 'UserTypedCurrent2026';
        f.invite.editForm();
        expect(f.invite.receive(invite, false, true)).assertEqual('duplicate');
        f.step();
        expect(f.fills === 1 && f.password === 'UserTypedCurrent2026').assertTrue();
        expect(f.posts()).assertEqual(0);
        f.replyLogin();
        await f.login();
        f.step();
        expect(f.invite.stage).assertEqual('awaitingPassword');
        expect(f.oldFills + f.targets.length).assertEqual(0);
        f.oldPassword = f.password;
        await f.rotate();
        f.step();
        f.step();
        expect(f.targets.length).assertEqual(target ? 1 : 0);
        expect(f.targets.join()).assertEqual(target);
        expect(f.invite.active()).assertFalse();
      });
    }

    it('AccountWithoutPasswordKeepsRestoredForcedDraftAndHonorsAccountCancellation', 0, async () => {
      const f = new InviteFlow();
      await f.restore();
      f.oldPassword = NEW;
      const invite = card('alice', 'Goal-A', '');
      expect(f.invite.receive(invite, false, true)).assertEqual('accepted');
      f.step();
      expect(f.invite.stage).assertEqual('awaitingPassword');
      expect(f.oldPassword === NEW && f.oldFills === 0).assertTrue();
      expect(f.invite.receive(card('alice', 'Goal-A'), false)).assertEqual('busy');
      f.invite.cancel();
      f.vm.logout(true);
      await turn();
      f.receive(invite);
      f.step();
      expect(f.invite.editAccount(' ALICE ')).assertFalse();
      expect(f.invite.editAccount('other')).assertTrue();
      f.account = 'other';
      f.password = NEW;
      f.replyLogin(HOME_PLAYER.replace('"account":"alice"', '"account":"other"'));
      await f.login();
      f.step();
      expect(f.saves).assertEqual(1);
      expect(f.targets.length + f.signouts).assertEqual(0);
    });

    it('OtherAccountPartialCardsWaitForControlledExitBeforePrefill', 0, async () => {
      for (const invite of [card('other', '', ''), card('other', 'Goal-A', ''), card('other', '')]) {
        const f = new InviteFlow();
        await f.restore(HOME_PLAYER);
        f.store.deferClear();
        f.receive(invite);
        f.step();
        f.step();
        expect(f.vm.gate).assertEqual('signout');
        expect(f.fills).assertEqual(0);
        f.store.releaseClear();
        await turn();
        f.step();
        f.step();
        expect(f.vm.gate).assertEqual('login');
        expect(f.fills === 1 && f.account === 'other' && f.password === invite.initialPassword).assertTrue();
        expect(f.signouts).assertEqual(1);
        expect(f.posts() + f.targets.length).assertEqual(0);
        if (!f.password) { f.password = NEW; }
        f.replyLogin(HOME_PLAYER.replace('"account":"alice"', '"account":"other"'));
        await f.login();
        f.step();
        expect(f.saves).assertEqual(invite.initialPassword ? 0 : 1);
        expect(f.targets.length).assertEqual(invite.assignmentId ? 1 : 0);
        expect(f.targets.join()).assertEqual(invite.assignmentId);
      }
    });

    for (const forced of [false, true]) {
      it('CredentialsWithoutTargetFinishAtHome' + (forced ? 'AfterChange' : 'AfterLogin'), 0, async () => {
        const f = new InviteFlow();
        f.receive(card('alice', ''));
        f.step();
        expect(f.account === 'alice' && f.password === TEMP).assertTrue();
        expect(f.posts()).assertEqual(0);
        f.replyLogin(forced ? PLAYER_JSON : HOME_PLAYER);
        await f.login();
        f.step();
        if (forced) {
          expect(f.invite.stage).assertEqual('awaitingPassword');
          expect(f.oldFills === 1 && f.oldPassword === TEMP).assertTrue();
          await f.rotate();
          f.step();
        }
        expect(f.vm.gate).assertEqual('home');
        expect(f.saves + f.signouts + f.targets.length).assertEqual(0);
        expect(f.invite.active()).assertFalse();
      });
    }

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
