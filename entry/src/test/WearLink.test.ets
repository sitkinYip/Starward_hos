import { describe, expect, it } from '@ohos/hypium';
import { BookEntry, DateLook } from '../main/ets/business/MilestoneBook';
import { DayRules, WearAccess, WearAccountStore, WearP2pPacket, WearTransport, WearCompanionConfig, WearAwakening, WearAwakeningStateMachine,
  WearDisplay, WearFinale, WearSceneIcons, WearSyncProfile, wearDisplay } from 'wear_common';
import { AssignmentDetail, Player, GameFailure } from '../main/ets/business/Models';
import { HomeLetter } from '../main/ets/business/HomeLetter';
import { NarrativeContent } from '../main/ets/business/NarrativeModels';
import { MockGameRepository } from '../main/ets/data/MockGameRepository';
import { HomeLettersViewModel } from '../main/ets/features/HomeLettersViewModel';
import { WearCompanionViewModel } from '../main/ets/features/WearCompanionViewModel';

class MockWearBridge implements WearTransport, WearAccess, WearAccountStore {
  grant: boolean = true;
  grantOnRequest: boolean = false;
  permissionFailure: boolean = false;
  launchFailure: boolean = false;
  launches: boolean[] = [];
  connected: boolean = true;
  permissionRequests: number = 0;
  optIn = new Set<string>();
  receipts = new Set<string>();
  sent: WearP2pPacket[] = [];
  receive: (packet: WearP2pPacket) => void = () => {};
  closed: boolean = true;

  available(): boolean { return true; }
  authorized(): boolean { return this.grant; }
  async authorize(): Promise<boolean> {
    this.permissionRequests++;
    if (this.permissionFailure) { throw new Error('permission dialog unavailable'); }
    if (this.grantOnRequest) { this.grant = true; }
    return this.grant;
  }
  discover(changed: () => void): void {}
  stop(): void {}
  scope(owner: string): string { return 'scope-' + owner; }
  enabled(scope: string): boolean { return this.optIn.has(scope); }
  enable(scope: string, value: boolean): void {
    if (value) { this.optIn.add(scope); } else { this.optIn.delete(scope); }
  }
  outbox: string[] = [];
  claim(scope: string, key: string): string { return 'test-claim-' + scope + '-' + key; }
  pending(scope: string): string[] { return this.outbox; }
  confirm(scope: string, key: string): void { this.outbox = this.outbox.filter((id: string) => id !== key); }
  completed(scope: string, key: string): boolean { return this.receipts.has(scope + '.' + key); }
  complete(scope: string, key: string): void { this.outbox.push(key); this.receipts.add(scope + '.' + key); }
  async connect(receive: (packet: WearP2pPacket) => void, changed: () => void, launchWatch: boolean): Promise<string> {
    this.launches.push(launchWatch);
    if (launchWatch && this.launchFailure) { throw new Error('请打开手表端赴星之约'); }
    this.receive = receive;
    this.closed = false;
    return this.connected ? 'test watch' : '';
  }
  async send(packet: WearP2pPacket): Promise<boolean> { this.sent.push(packet); return this.connected; }
  close(): void { this.closed = true; }
  ackCount(): number { return this.sent.filter((p: WearP2pPacket) => p.type === 'ack_awakening').length; }
}

class WearLetters extends MockGameRepository {
  reads: string[] = [];
  fail: boolean = false;
  config = new WearCompanionConfig();
  requests: string[] = [];
  confirmations: string[] = [];
  lostReceipt: boolean = false;
  legacy: boolean = false;
  withdrawn: boolean = false;
  async wearableConfig(assignment: string): Promise<WearCompanionConfig> {
    this.requests.push(assignment);
    if (this.legacy) { throw new GameFailure('NOT_FOUND', 'no route', 404); }
    return this.config;
  }
  async confirmWearable(key: string, claimId: string): Promise<void> {
    this.confirmations.push(claimId);
    if (this.legacy) { throw new GameFailure('NOT_FOUND', 'no route', 404); }
    if (this.withdrawn) { throw new GameFailure('WEARABLE_CLOSED', 'closed', 404); }
    if (this.lostReceipt) { throw new GameFailure('NETWORK_ERROR', 'offline'); }
  }
  async triggerWearable(target: WearAwakening, claimId: string): Promise<HomeLetter> {
    const id = target.letterId;
    this.reads.push(id);
    if (this.fail) { throw new GameFailure('NETWORK', 'offline'); }
    const letter = new HomeLetter();
    letter.id = id;
    letter.template = 'immersive';
    letter.triggerMode = 'direct';
    return letter;
  }
}

class WearFixture {
  bridge = new MockWearBridge();
  repo = new WearLetters(0);
  letters = new HomeLettersViewModel(this.repo, () => {});
  model = new WearCompanionViewModel(this.repo, this.letters, () => {});
  player = new Player();
  packet = WearP2pPacket.keyed('scope-a', 'watch_worn_ack', 'first', 'tap');

  constructor() {
    this.model.attach(this.bridge, this.bridge, this.bridge);
    this.player.id = 'a';
    this.player.level.name = '旅人';
    this.repo.config.awakening = { key: 'first', letterId: 'target', assignmentId: 'trip' };
    this.letters.bindOwner('a');
    this.model.bindOwner('a');
    this.model.update(this.player, null, null);
    this.model.setActive(true);
  }
}

async function settle(): Promise<void> {
  await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 0); });
}

export default function wearLinkTests(): void {
  describe('WearLink', () => {
    it('launchesTheWatchOnlyOnRequestOrForAnUnfinishedInteraction', 0, async () => {
      const f = new WearFixture();
      f.repo.config.awakening = undefined;
      f.bridge.launchFailure = true;
      await f.model.toggle(true);
      expect(f.bridge.launches[0]).assertTrue();
      expect(f.bridge.sent.length).assertEqual(0);
      expect(f.model.device).assertEqual('');
      expect(f.model.error).assertEqual('请打开手表端赴星之约');
      f.bridge.launchFailure = false;
      await f.model.sync(true);
      expect(f.bridge.launches[1]).assertTrue();
      expect(f.model.error).assertEqual('');
      expect(f.model.state).assertEqual('connected');
      expect(f.bridge.sent.some((p: WearP2pPacket) => p.type === 'arm_awakening')).assertFalse();
      await f.model.sync(false);
      expect(f.bridge.launches[2]).assertFalse();
      f.repo.config.awakening = { key: 'first', letterId: 'target', assignmentId: 'trip' };
      await f.model.sync(false);
      expect(f.bridge.launches[3]).assertTrue();
      f.bridge.complete('scope-a', 'first');
      await f.model.sync(false);
      expect(f.bridge.launches[4]).assertFalse();
      f.model.setActive(false);
      await f.model.sync(true);
      expect(f.bridge.launches.length).assertEqual(5);
    });

    it('keepsTheNearbyDeviceWarningOnSwitchRollbackAndRetriesOnlyOnTap', 0, async () => {
      const f = new WearFixture();
      f.bridge.grant = false;
      const request = f.model.toggle(true);
      await f.model.toggle(true);
      await request;
      expect(f.bridge.permissionRequests).assertEqual(1);
      const warning = f.model.error;
      expect(warning.includes('附近的设备')).assertTrue();
      await f.model.toggle(false);
      f.model.setActive(false);
      f.model.setActive(true);
      expect(f.model.error).assertEqual(warning);
      expect(f.bridge.permissionRequests).assertEqual(1);
      expect(f.bridge.enabled('scope-a')).assertFalse();
      expect(f.repo.requests.length).assertEqual(0);
      f.bridge.grantOnRequest = true;
      const retry = f.model.toggle(true);
      expect(f.model.error).assertEqual(warning);
      await retry;
      expect(f.model.error).assertEqual('');
      expect(f.model.enabled).assertTrue();
      expect(f.bridge.permissionRequests).assertEqual(2);
      expect(f.repo.requests.length).assertEqual(1);
    });

    it('turnsOffTheVisibleSwitchWhenAccessIsRevokedAndRechecksOnResume', 0, async () => {
      const f = new WearFixture();
      await f.model.toggle(true);
      f.model.setActive(false);
      f.bridge.grant = false;
      f.model.setActive(true);
      expect(f.model.enabled).assertFalse();
      expect(f.model.state).assertEqual('unauthorized');
      expect(f.model.error.includes('附近的设备')).assertTrue();
      expect(f.bridge.permissionRequests).assertEqual(0);
      expect(f.repo.requests.length).assertEqual(1);
      await f.model.toggle(true);
      expect(f.bridge.permissionRequests).assertEqual(1);
      expect(f.model.enabled).assertFalse();
      f.model.setActive(false);
      f.bridge.grant = true;
      f.model.setActive(true);
      await settle();
      expect(f.model.enabled).assertTrue();
      expect(f.model.error).assertEqual('');
      expect(f.bridge.permissionRequests).assertEqual(1);
      expect(f.repo.requests.length).assertEqual(2);
    });

    it('recoversFromDialogErrorsAndIgnoresOldAccountGrants', 0, async () => {
      const f = new WearFixture();
      f.bridge.grant = false;
      f.bridge.permissionFailure = true;
      await f.model.toggle(true);
      expect(f.model.busy).assertFalse();
      expect(f.model.enabled).assertFalse();
      expect(f.model.error.includes('附近的设备')).assertTrue();
      f.bridge.permissionFailure = false;
      f.bridge.grantOnRequest = true;
      const request = f.model.toggle(true);
      f.model.bindOwner('b');
      await request;
      expect(f.model.error).assertEqual('');
      expect(f.model.enabled).assertFalse();
      expect(f.bridge.optIn.size).assertEqual(0);
      expect(f.repo.requests.length).assertEqual(0);
    });

    it('neverRequestsPermissionAtLaunchAndRecoversFromDenialAndOffline', 0, async () => {
      const f = new WearFixture();
      f.bridge.grant = false;
      expect(f.repo.requests.length).assertEqual(0);
      expect(f.bridge.permissionRequests).assertEqual(0);
      expect(f.bridge.sent.length).assertEqual(0);
      await f.model.toggle(true);
      expect(f.model.state).assertEqual('unauthorized');
      expect(f.model.enabled).assertFalse();
      f.bridge.grant = true;
      f.bridge.connected = false;
      await f.model.toggle(true);
      expect(f.model.state).assertEqual('disconnected');
      f.bridge.connected = true;
      await f.model.sync(true);
      expect(f.model.state).assertEqual('connected');
      expect(f.bridge.sent[0].type).assertEqual('sync_profile');
      expect(f.bridge.sent[1].type).assertEqual('hello');
      expect(f.bridge.sent[2].type).assertEqual('arm_awakening');
      expect(JSON.stringify(f.bridge.sent).includes('target')).assertFalse();
      await f.model.toggle(false);
      expect(f.bridge.closed).assertTrue();
      expect(f.bridge.sent[f.bridge.sent.length - 1].rankName).assertEqual('');
    });

    it('acknowledgesOnlyTheVisibleImmersiveCoverAndRetriesLostAck', 0, async () => {
      const f = new WearFixture();
      await f.model.toggle(true);
      f.bridge.receive(f.packet);
      f.bridge.receive(f.packet);
      await settle();
      expect(f.letters.current).assertNull();
      expect(f.repo.reads.length).assertEqual(1);
      f.letters.setEligible(true, false);
      expect(f.letters.current?.id).assertEqual('target');
      f.letters.coverAppeared(f.letters.presentationId - 1);
      expect(f.bridge.ackCount()).assertEqual(0);
      f.letters.coverAppeared(f.letters.presentationId);
      expect(f.bridge.ackCount()).assertEqual(1);
      f.model.setActive(false);
      f.model.setActive(true);
      await settle();
      f.bridge.receive(f.packet);
      expect(f.bridge.ackCount()).assertEqual(2);
      expect(f.repo.reads.length).assertEqual(1);
      expect(f.bridge.sent.filter((p: WearP2pPacket) => p.type === 'arm_awakening').length).assertEqual(1);
    });

    it('rejectsOldScopesKeysAndLateCallbacksAfterLogout', 0, async () => {
      const f = new WearFixture();
      await f.model.toggle(true);
      f.bridge.receive(WearP2pPacket.keyed('scope-b', 'watch_worn_ack', 'first', 'tap'));
      f.bridge.receive(WearP2pPacket.keyed('scope-a', 'watch_worn_ack', 'other', 'tap'));
      expect(f.repo.reads.length).assertEqual(0);
      const old = f.bridge.receive;
      old(f.packet);
      f.model.bindOwner('');
      f.letters.bindOwner('');
      f.model.bindOwner('b');
      f.letters.bindOwner('b');
      old(f.packet);
      await settle();
      f.letters.setEligible(true);
      expect(f.model.enabled).assertFalse();
      expect(f.letters.current).assertNull();
      expect(f.bridge.ackCount()).assertEqual(0);
      expect(f.repo.reads.length).assertEqual(1);
    });

    it('keepsTheEventPendingAcrossNetworkFailureUntilFrontmost', 0, async () => {
      const f = new WearFixture();
      await f.model.toggle(true);
      const watch = new WearAwakeningStateMachine('scope-a');
      watch.arm('first');
      watch.detect(true, 0);
      f.repo.fail = true;
      f.bridge.receive(watch.trigger('auto', 8000)!);
      await settle();
      expect(f.bridge.ackCount()).assertEqual(0);
      f.model.setActive(false);
      f.bridge.receive(watch.hello()[1]);
      expect(f.repo.reads.length).assertEqual(1);
      f.repo.fail = false;
      f.model.setActive(true);
      await settle();
      f.letters.setEligible(true);
      f.bridge.receive(watch.hello()[1]);
      await settle();
      f.letters.coverAppeared(f.letters.presentationId);
      expect(watch.acknowledge(f.bridge.sent[f.bridge.sent.length - 1])).assertTrue();
      expect(watch.hello().length).assertEqual(1);
    });

    it('dropsWithdrawnTargetsWithoutCancellingAnInviteAndForwardsOnlyPositiveXpAndMatchedFinale', 0, async () => {
      const f = new WearFixture();
      await f.model.toggle(true);
      f.bridge.receive(f.packet);
      await settle();
      const invite = new HomeLetter();
      invite.id = 'invited';
      f.letters.presentDirect(invite, '');
      const content = new NarrativeContent();
      content.id = 'last';
      content.wearableLine = '同行';
      f.model.update(f.player, null, content);
      f.model.update(f.player, null, null);
      f.model.pulse(0);
      f.model.pulse(150);
      expect(f.bridge.sent.filter((p: WearP2pPacket) => p.type === 'pulse_xp').length).assertEqual(1);
      expect(f.bridge.sent.filter((p: WearP2pPacket) => p.type === 'enter_finale')[0].line).assertEqual('同行');
      expect(f.bridge.sent[f.bridge.sent.length - 2].type).assertEqual('exit_finale');
      f.repo.config.awakening = undefined;
      await f.model.sync(true);
      f.letters.setEligible(true);
      expect(f.letters.current?.id).assertEqual('invited');
      f.letters.finishPresentation(f.letters.presentationId);
      expect(f.letters.current).assertNull();
    });

    it('sendsIconsOnlyToTheCurrentCapableWatchAndUpdatesIdenticalLines', 0, async () => {
      const f = new WearFixture();
      await f.model.toggle(true);
      const content = new NarrativeContent();
      content.wearableLine = '同行';
      content.wearableIcon = 'heart';
      const last = (): WearP2pPacket => f.bridge.sent[f.bridge.sent.length - 1];
      f.bridge.receive(new WearAwakeningStateMachine('scope-b').hello()[0]);
      f.model.update(f.player, null, content);
      expect(last().line).assertEqual('同行');
      expect(last().icon).assertUndefined();
      f.bridge.receive(new WearAwakeningStateMachine('scope-a').hello()[0]);
      expect(last().icon).assertEqual('heart');
      content.wearableIcon = 'moon';
      f.model.update(f.player, null, content);
      expect(last().icon).assertEqual('moon');
      content.wearableIcon = '';
      f.model.update(f.player, null, content);
      expect(last().icon).assertUndefined();
      content.wearableIcon = 'rings';
      f.model.update(f.player, null, content);
      await f.model.sync(true);
      expect(last().line).assertEqual('同行');
      expect(last().icon).assertUndefined();
      f.model.update(f.player, null, null);
      expect(last().type).assertEqual('exit_finale');
      const watch = new WearAwakeningStateMachine('scope-a');
      const profile = new WearSyncProfile();
      expect(wearDisplay(profile, watch, 1, false, 0, new WearFinale('同行', 'heart')).icon).assertEqual('heart');
      const cleared = new WearFinale('', 'heart');
      expect(cleared.icon).assertEqual('');
      const home = wearDisplay(profile, watch, 1, false, 0, cleared);
      expect(home.scene).assertEqual('home');
      expect(home.icon).assertEqual('orbit');
    });

    it('keepsHaloOverridesScopedAndCanRevertToAutomaticWithoutChangingTheLine', 0, async () => {
      const f = new WearFixture();
      await f.model.toggle(true);
      const content = new NarrativeContent();
      content.wearableLine = '星海';
      content.wearableIcon = 'moon';
      content.wearableHaloColor = '#68dec7';
      const last = (): WearP2pPacket => f.bridge.sent[f.bridge.sent.length - 1];
      const watch = new WearAwakeningStateMachine('scope-a');
      f.bridge.receive(watch.hello()[0]);
      f.bridge.receive(WearP2pPacket.capabilities('scope-b'));
      f.model.update(f.player, null, content);
      expect(last().icon).assertEqual('moon');
      expect(last().haloColor).assertUndefined();
      const stale = f.bridge.receive;
      f.bridge.receive(WearP2pPacket.capabilities('scope-a'));
      expect(last().haloColor).assertEqual('#68DEC7');
      const count = f.bridge.sent.length;
      f.bridge.receive(WearP2pPacket.capabilities('scope-a'));
      expect(f.bridge.sent.length).assertEqual(count);
      content.wearableHaloColor = '#FFA4B8';
      f.model.update(f.player, null, content);
      expect(last().haloColor).assertEqual('#FFA4B8');
      content.wearableHaloColor = '';
      f.model.update(f.player, null, content);
      expect(last().haloColor).assertUndefined();
      expect(last().icon).assertEqual('moon');
      content.wearableIcon = '';
      content.wearableHaloColor = '#000000';
      f.model.update(f.player, null, content);
      expect(last().haloColor).assertEqual('#000000');
      expect(last().icon).assertUndefined();
      await f.model.sync(true);
      stale(WearP2pPacket.capabilities('scope-a'));
      expect(last().haloColor).assertUndefined();
      expect(last().line).assertEqual('星海');
      f.model.update(f.player, null, null);
      expect(last().type).assertEqual('exit_finale');
      f.bridge.receive(WearP2pPacket.capabilities('scope-a'));
      expect(last().type).assertEqual('exit_finale');
      const profile = new WearSyncProfile();
      const decorated = new WearFinale('同行', '', '#68dec7');
      expect(wearDisplay(profile, watch, 1, false, 0, decorated).haloColor).assertEqual('#68DEC7');
      expect(wearDisplay(profile, watch, 1, false, 0, new WearFinale('', 'moon', '#68DEC7')).haloColor).assertEqual('');
      watch.arm('k');
      expect(wearDisplay(profile, watch, 1, false, 0, decorated).haloColor).assertEqual('');
    });

    it('transfersOnlyTheChosenLocalDayAndResumesTheCloudDefaultWhenCleared', 0, async () => {
      const f = new WearFixture();
      const look = new DateLook();
      look.photo = 'day_' + 'c'.repeat(32);
      look.rules = new DayRules();
      look.rules.includeStart = false;
      look.showPrefix = false;
      const local: BookEntry = { id: 'local_' + 'a'.repeat(32), label: '一起看海',
        date: '2026-06-15', type: 'anniversary', look };
      f.model.dateSource = () => ({ entry: local, pinned: true, current: true });
      f.repo.config.milestone = { type: 'anniversary', label: '初见', date: '2025-12-03' };
      await f.model.toggle(true);
      const last = (): WearP2pPacket => f.bridge.sent.filter((p: WearP2pPacket) => p.type === 'sync_profile').pop() as WearP2pPacket;
      expect(last().milestoneDate).assertEqual('');
      f.bridge.receive(new WearP2pPacket('scope-b', 'watch_day_rules'));
      expect(last().milestoneDate).assertEqual('');
      f.bridge.receive(new WearP2pPacket('scope-a', 'watch_day_rules'));
      expect(last().milestoneDate).assertEqual(local.date);
      expect(last().dayRules?.includeStart).assertFalse();
      expect(last().dayRules?.hidePrefix).assertTrue();
      expect(look.rules.hidePrefix).assertUndefined();
      expect(JSON.stringify(last()).includes(look.photo) || JSON.stringify(last()).includes(local.id)).assertFalse();
      f.model.dateSource = () => ({ pinned: false, current: false });
      f.model.datesChanged();
      await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 220); });
      expect(last().milestoneDate).assertEqual('2025-12-03');
      expect(last().dayRules).assertUndefined();
    });

    it('requiresADurableReceiptAndIgnoresOldConnectionsAndDisabledTransfers', 0, async () => {
      const f = new WearFixture();
      const look = new DateLook();
      const choice: BookEntry = { id: 'w'.repeat(15), date: '2027-03-12', label: '星光', type: 'countdown', look };
      f.model.dateSource = () => ({ entry: choice, pinned: true, current: true });
      f.repo.config.milestone = { type: 'anniversary', label: '初见', date: '2025-12-03' };
      await f.model.toggle(true);
      const hello = f.bridge.sent[1];
      const ready = new WearP2pPacket('scope-a', 'watch_profile_ready');
      ready.ts = hello.ts;
      const last = (): WearP2pPacket => f.bridge.sent.filter((p: WearP2pPacket) => p.type === 'sync_profile').pop()!;
      const previous = f.bridge.receive;
      f.bridge.receive(ready);
      await settle();
      expect(last().milestoneDate).assertEqual(choice.date);
      expect(last().countdown).assertTrue();
      const ack = WearP2pPacket.profileReceipt('scope-a', hello.ts!, last().revision!);
      expect(f.model.syncStatus).assertEqual('等待手表确认');
      f.bridge.receive(ack);
      expect(f.model.transfer.phase).assertEqual('confirmed');
      expect(f.model.syncStatus).assertEqual('已同步');
      const before = f.bridge.sent.length;
      look.color = '#FF3333';
      f.model.datesChanged();
      expect(f.model.syncStatus).assertEqual('已同步');
      expect(f.bridge.sent.length).assertEqual(before);
      choice.label = '花期';
      f.model.datesChanged();
      f.bridge.receive(ack);
      expect(f.model.syncStatus === '已同步').assertFalse();
      await f.model.sync(true);
      previous(ack);
      f.bridge.receive(ready);
      f.bridge.receive(ack);
      expect(f.model.syncStatus === '已同步').assertFalse();
      await f.model.toggle(false);
      previous(ack);
      expect(f.model.syncStatus).assertEqual('联动未开启');
    });

    it('onlySendsCountdownDatesToCapableWatchesOnTheCurrentConnection', 0, async () => {
      const f = new WearFixture();
      f.repo.config.milestone = { type: 'countdown', label: '去看海', date: '2026-12-03' };
      await f.model.toggle(true);
      const profiles = (): WearP2pPacket[] => f.bridge.sent.filter((p: WearP2pPacket) => p.type === 'sync_profile');
      expect(profiles()[0].milestoneDate).assertEqual('');
      f.bridge.receive(new WearP2pPacket('scope-b', 'watch_calendar'));
      expect(profiles().length).assertEqual(1);
      f.bridge.receive(new WearP2pPacket('scope-a', 'watch_calendar'));
      expect(profiles()[1].countdown).assertTrue();
      expect(profiles()[1].milestoneDate).assertEqual('2026-12-03');
      const stale = f.bridge.receive;
      await f.model.sync(true);
      stale(new WearP2pPacket('scope-a', 'watch_calendar'));
      expect(profiles()[2].milestoneDate).assertEqual('');
      expect(profiles().length).assertEqual(3);
      const profile = new WearSyncProfile();
      profile.milestoneDate = '2026-12-03';
      profile.countdown = true;
      const show = (day: string): WearDisplay => wearDisplay(profile,
        new WearAwakeningStateMachine('s'), Date.parse(day), false, 0, new WearFinale());
      expect(show('2026-12-02').dayPrefix).assertEqual('还有');
      expect(show('2026-12-03').primary).assertEqual('就是今天');
      expect(show('2026-12-04').dayPrefix).assertEqual('已过');
      expect(show('2026-12-04').primary).assertEqual('1');
    });

    it('sendsOnlySupportedArtworkAndClearsCapabilityOnReconnect', 0, async () => {
      const f = new WearFixture();
      const icons = new WearSceneIcons();
      icons.home = 'planet';
      icons.radar = 'compass';
      f.repo.config.icons = icons;
      await f.model.toggle(true);
      const last = (): WearP2pPacket => f.bridge.sent[f.bridge.sent.length - 1];
      const profiles = (): WearP2pPacket[] => f.bridge.sent.filter((p: WearP2pPacket) => p.type === 'sync_profile');
      expect(profiles()[0].icons).assertUndefined();
      const content = new NarrativeContent();
      content.wearableLine = '星海';
      content.wearableIcon = 'letter';
      f.bridge.receive(new WearAwakeningStateMachine('scope-a').hello()[0]);
      f.model.update(f.player, null, content);
      expect(last().icon).assertUndefined();
      expect(last().line).assertEqual('星海');
      f.bridge.receive(WearP2pPacket.artwork('scope-b'));
      expect(profiles().length).assertEqual(1);
      const stale = f.bridge.receive;
      f.bridge.receive(WearP2pPacket.artwork('scope-a'));
      expect(profiles()[1].icons?.radar).assertEqual('compass');
      expect(last().icon).assertEqual('letter');
      f.bridge.receive(WearP2pPacket.artwork('scope-a'));
      expect(profiles().length).assertEqual(2);
      f.repo.config.icons = undefined;
      await f.model.sync(true);
      stale(WearP2pPacket.artwork('scope-a'));
      expect(profiles()[2].icons).assertUndefined();
      expect(last().icon).assertUndefined();
    });

    it('keepsTheDayAndXpVisibleAndInheritsIconsAcrossAwakeningStages', 0, () => {
      const profile = new WearSyncProfile();
      const state = new WearAwakeningStateMachine('s');
      const show = (radar: boolean = false, xp: number = 0): WearDisplay =>
        wearDisplay(profile, state, Date.parse('2026-12-03T03:00:00Z'), radar, xp, new WearFinale());
      expect(show().icon).assertEqual('orbit');
      profile.milestoneDate = '2026-12-01';
      profile.radarLabel = '夜航';
      expect(show().icon).assertEqual('');
      expect(show(true).icon).assertEqual('orbit');
      expect(show(false, 10).icon).assertEqual('');
      const art = new WearSceneIcons();
      art.home = 'planet';
      art.radar = 'comet';
      art.waiting = 'letter';
      art.pulse = 'gem';
      profile.icons = art;
      expect(show().icon).assertEqual('planet');
      expect(show().primary).assertEqual('3');
      expect(show(true).icon).assertEqual('comet');
      expect(show(false, 150).primary).assertEqual('+150');
      expect(show(false, 150).icon).assertEqual('gem');
      state.arm('k');
      expect(show().icon).assertEqual('letter');
      state.detect(true, 0);
      expect(show().icon).assertEqual('letter');
      art.ready = 'bloom';
      state.trigger('tap', 200);
      expect(show().icon).assertEqual('bloom');
      art.pending = 'moon';
      expect(show().icon).assertEqual('moon');
    });

    it('keepsTheMilestoneDuringTaskRadarChangesAndHonorsTheSwitches', 0, async () => {
      const f = new WearFixture();
      f.repo.config.milestone = { date: '2024-02-29', label: '启程' };
      f.repo.config.captionMode = 'label';
      f.repo.config.pulse = false;
      f.repo.config.finale = false;
      f.repo.config.timing.autoSeconds = 0;
      await f.model.toggle(true);
      const task = new AssignmentDetail();
      task.player = f.player.id;
      task.id = 'trip';
      f.repo.config.radar = { tone: 'gold', label: '启程' };
      const content = new NarrativeContent();
      content.wearableLine = '星海';
      f.model.update(f.player, task, content);
      await settle();
      f.model.pulse(12);
      expect(f.repo.requests.join(',')).assertEqual(',trip');
      const profiles = f.bridge.sent.filter((p: WearP2pPacket) => p.type === 'sync_profile');
      expect(profiles[1].radarLabel).assertEqual('启程');
      expect(profiles[1].rankName).assertEqual('启程');
      expect(profiles[1].milestoneDate).assertEqual('2024-02-29');
      expect(profiles[1].timing?.autoSeconds).assertEqual(0);
      expect(f.bridge.sent.filter((p: WearP2pPacket) => p.type === 'enter_finale' || p.type === 'pulse_xp').length).assertEqual(0);
      f.repo.config.enabled = false;
      await f.model.sync(true);
      const last = f.bridge.sent.filter((p: WearP2pPacket) => p.type === 'sync_profile')[2];
      expect(last.milestoneDate).assertEqual('');
      expect(last.awakeningKey).assertEqual('');
      f.bridge.receive(f.packet);
      expect(f.repo.reads.length).assertEqual(0);
    });

    it('retriesALostServerReceiptWithoutPresentingTheLetterAgain', 0, async () => {
      const f = new WearFixture();
      f.repo.lostReceipt = true;
      await f.model.toggle(true);
      f.letters.setEligible(true);
      f.bridge.receive(f.packet);
      await settle();
      expect(f.repo.confirmations.length).assertEqual(0);
      f.letters.coverAppeared(f.letters.presentationId);
      await settle();
      expect(f.bridge.outbox.length).assertEqual(1);
      f.repo.lostReceipt = false;
      f.model.setActive(false);
      f.model.setActive(true);
      await settle();
      expect(f.repo.confirmations.length).assertEqual(2);
      expect(f.repo.confirmations[0]).assertEqual(f.repo.confirmations[1]);
      expect(f.bridge.outbox.length).assertEqual(0);
      f.bridge.receive(f.packet);
      expect(f.repo.reads.length).assertEqual(1);
    });

    it('keepsReceiptsOnAnOldDeploymentAndDisarmsAnObsoleteTarget', 0, async () => {
      const f = new WearFixture();
      await f.model.toggle(true);
      const old = f.bridge.receive;
      f.bridge.outbox.push('prior');
      f.repo.legacy = true;
      await f.model.sync(true);
      expect(f.model.error).assertEqual('当前环境尚未启用腕上档案');
      expect(f.bridge.outbox.length).assertEqual(1);
      expect(f.bridge.closed).assertTrue();
      old(f.packet);
      expect(f.repo.reads.length).assertEqual(0);
      f.repo.legacy = false;
      f.repo.withdrawn = true;
      await f.model.sync(true);
      expect(f.bridge.outbox.length).assertEqual(0);
      expect(f.model.state).assertEqual('connected');
    });

    it('discardsLateProfileFetchesAcrossSignOut', 0, async () => {
      const f = new WearFixture();
      const connecting = f.model.toggle(true);
      f.model.bindOwner('');
      f.letters.bindOwner('');
      await connecting;
      expect(f.bridge.sent.length).assertEqual(0);
      expect(f.model.device).assertEqual('');
    });

    it('limitsWatchTextAndPrioritizesWearAndFinaleOverXp', 0, () => {
      const profile = new WearSyncProfile();
      profile.milestoneDate = '2026-12-01';
      profile.rankName = '旅人';
      profile.radarLabel = '黑魔仙靠近';
      const watch = new WearAwakeningStateMachine('a');
      const scene = (radar: boolean, xp: number, line: string): WearDisplay =>
        wearDisplay(profile, watch, Date.parse('2026-12-03T03:00:00Z'), radar, xp, new WearFinale(line));
      const views: WearDisplay[] = [scene(false, 0, ''), scene(true, 0, ''), scene(true, 150, ''), scene(true, 150, '同行')];
      watch.arm('first');
      views.push(scene(false, 150, '同行'));
      watch.detect(true, 0);
      views.push(scene(false, 150, '同行'));
      watch.trigger('tap', 200);
      views.push(scene(false, 150, '同行'));
      expect(views.map((v: WearDisplay) => v.scene).join(',')).assertEqual('home,radar,pulse,finale,waiting,ready,pending');
      expect(views.map((v: WearDisplay) => v.primary + v.caption).join(','))
        .assertEqual('3旅人,黑魔仙靠近,+150,同行,戴于腕间,同步,回到手机');
      for (const view of views) {
        expect([view.primary, view.caption].filter((v: string) => !!v).length).assertLess(3);
        expect(/STARWARD|WEARABLE|SYNCING|COMPANION|CONNECTED|DAY COUNTER/i.test(view.primary + view.caption)).assertFalse();
      }
    });
  });
}
