import { describe, expect, it } from '@ohos/hypium';
import { decodeWearPacket, encodeWearPacket, WatchProfileReceiver, WearCompanionConfig, WearP2pPacket, WearSceneIcons,
  WearSyncProfile } from 'wear_common';
import { BookEntry, DateLook, formLook } from '../main/ets/business/MilestoneBook';
import { applyWatchDate } from '../main/ets/business/WearDate';
import { WearProfileDelivery } from '../main/ets/features/WearProfileDelivery';

class TransferFixture {
  sent: WearP2pPacket[] = [];
  succeeds = true;
  timer: () => void = () => {};
  delay: number = 0;
  receiver = new WatchProfileReceiver();
  transfer = new WearProfileDelivery(async (packet: WearP2pPacket) => {
    this.sent.push(packet);
    return this.succeeds;
  }, (run: () => void, delay: number) => {
    this.delay = delay;
    this.timer = run;
    return -1;
  });

  start(): void {
    const hello = this.transfer.begin('user');
    this.transfer.sentHello(hello);
    this.transfer.ready(this.receiver.ready('user', hello.ts));
  }

  update(label: string, defer: boolean = false): WearP2pPacket {
    const profile = new WearSyncProfile();
    profile.milestoneLabel = label;
    profile.milestoneDate = '2027-10-12';
    const data = WearP2pPacket.profile('user', profile);
    this.transfer.update(data, defer);
    return data;
  }
}

export default function wearProfileTests(): void {
  describe('WearProfile', () => {
    it('upgradesAnnualSupportOnlyForTheCurrentSessionAndIgnoresReorderedReplies', 0, () => {
      const fixture = new TransferFixture();
      const hello = fixture.transfer.begin('a');
      const reply = new WearP2pPacket('a', 'watch_annual_ready');
      reply.ts = hello.ts;
      expect(encodeWearPacket(reply, 'watch') !== null).assertTrue();
      expect(fixture.transfer.ready(fixture.receiver.ready('a', hello.ts))).assertTrue();
      expect(fixture.transfer.annual).assertFalse();
      expect(fixture.transfer.ready(reply)).assertTrue();
      expect(fixture.transfer.annual).assertTrue();
      expect(fixture.transfer.ready(fixture.receiver.ready('a', hello.ts))).assertFalse();
      expect(fixture.transfer.annual).assertTrue();
      fixture.transfer.begin('a');
      expect(fixture.transfer.ready(reply)).assertFalse();
      expect(fixture.transfer.annual).assertFalse();
    });

    it('appliesOnlyTheSelectedLocalIconAndLeavesTheOtherScenesIntact', 0, () => {
      const config = new WearCompanionConfig();
      config.icons = new WearSceneIcons();
      config.icons.home = 'moon';
      config.icons.pulse = 'comet';
      const look = new DateLook();
      const local: BookEntry = { id: 'local_' + 'a'.repeat(32), label: '一二三四五六七💎',
        type: 'countdown', date: '2027-11-22', look };
      const project = (): WearSyncProfile => {
        const profile = new WearSyncProfile();
        applyWatchDate(profile, { entry: local, pinned: true, current: true }, config, '旅人');
        return profile;
      };
      expect(project().icons?.home).assertEqual('moon');
      look.watchIcon = 'bloom';
      const p = project();
      expect(p.milestoneLabel).assertEqual('一二三四五六七');
      expect(p.icons?.home).assertEqual('bloom');
      expect(p.icons?.pulse).assertEqual('comet');
      expect(config.icons.home).assertEqual('moon');
      expect(formLook(look, 'wide').watchIcon).assertUndefined();
      const encoded = encodeWearPacket(WearP2pPacket.profile('user', p), 'phone') ?? '';
      expect(encoded.includes('bloom')).assertTrue();
      expect(encoded.includes(local.id)).assertFalse();
      look.watchIcon = '';
      expect(project().icons?.home).assertEqual('');
      local.id = 'a'.repeat(15);
      expect(project().icons?.home).assertEqual('moon');
      const empty = new WearSyncProfile();
      config.milestone = { label: '已删除', date: '2025-12-01' };
      applyWatchDate(empty, { pinned: false, current: true }, config, '旅人');
      expect(empty.milestoneDate).assertEqual('');
    });

    it('checksMessageDirectionAndBothPartsOfTheReceipt', 0, () => {
      const f = new TransferFixture();
      f.start();
      const data = f.update('相遇');
      expect(encodeWearPacket(data, 'phone') !== null).assertTrue();
      expect(encodeWearPacket(data, 'watch')).assertNull();
      const ack = WearP2pPacket.profileReceipt('user', data.ts!, data.revision!);
      const wire = encodeWearPacket(ack, 'watch') ?? '';
      expect(decodeWearPacket(wire, 'watch')?.revision).assertEqual(data.revision);
      expect(decodeWearPacket(wire, 'phone')).assertNull();
      ack.revision = 0;
      expect(encodeWearPacket(ack, 'watch')).assertNull();
      data.ts = undefined;
      expect(encodeWearPacket(data, 'phone')).assertNull();
      f.transfer.stop();
    });

    it('coalescesRapidChoicesAndIgnoresLateReceiptsEvenForTheSameDate', 0, async () => {
      const f = new TransferFixture();
      f.start();
      const first = f.update('甲');
      const timeout = f.timer;
      const second = f.update('乙', true);
      const stale = f.timer;
      const last = f.update('甲', true);
      stale();
      timeout();
      f.timer();
      await Promise.resolve();
      expect(f.sent.length).assertEqual(2);
      expect(f.sent[1].revision).assertEqual(last.revision);
      f.transfer.acknowledge(WearP2pPacket.profileReceipt('user', first.ts!, first.revision!));
      f.transfer.acknowledge(WearP2pPacket.profileReceipt('user', last.ts!, second.revision!));
      f.transfer.acknowledge(WearP2pPacket.profileReceipt('other', last.ts!, last.revision!));
      expect(f.transfer.phase).assertEqual('waiting');
      f.transfer.acknowledge(WearP2pPacket.profileReceipt('user', last.ts!, last.revision!));
      f.timer();
      expect(f.transfer.phase).assertEqual('confirmed');
      expect(f.sent.length).assertEqual(2);
    });

    it('onlyAcknowledgesSuccessfulSavesAndDoesNotReplayDelayedRevisions', 0, () => {
      const f = new TransferFixture();
      f.start();
      const first = f.update('甲');
      const second = f.update('乙');
      let written = 0;
      const save = (): boolean => { written++; return true; };
      expect(f.receiver.receive(second, () => false)).assertUndefined();
      const reply = f.receiver.receive(second, save);
      expect(reply?.revision).assertEqual(second.revision);
      expect(f.receiver.receive(second, save)?.revision).assertEqual(second.revision);
      expect(f.receiver.receive(first, save)).assertUndefined();
      f.start();
      expect(f.receiver.receive(second, save)).assertUndefined();
      expect(written).assertEqual(1);
      f.transfer.stop();
    });

    it('preventsALateFallbackOrQueuedRetryFromRestoringClearedWatchData', 0, () => {
      const f = new TransferFixture();
      f.start();
      const pending = f.update('等待');
      const legacy = new WearSyncProfile();
      legacy.milestoneDate = '2024-01-01';
      let writes = 0;
      const persist = (): boolean => { writes++; return true; };
      f.receiver.receive(WearP2pPacket.profile('user', legacy), persist);
      expect(f.receiver.receive(pending, persist)?.revision).assertEqual(1);
      f.receiver.receive(WearP2pPacket.profile('user', legacy), persist);
      expect(writes).assertEqual(2);
      const queued = f.update('迟到');
      f.receiver.receive(WearP2pPacket.profile('user', new WearSyncProfile()), persist);
      expect(f.receiver.receive(queued, persist)).assertUndefined();
      expect(writes).assertEqual(3);
      f.transfer.stop();
    });

    it('acceptsANewActivationBeforeItsHandshakeAndRejectsThePreviousRetry', 0, () => {
      const f = new TransferFixture();
      f.start();
      const first = f.update('启程');
      f.receiver.receive(first, () => true);
      const late = f.update('过期');
      const next = new WearSyncProfile();
      next.awakeningKey = 'next';
      let applied = false;
      f.receiver.receive(WearP2pPacket.profile('user', next), () => { applied = true; return true; });
      expect(applied).assertTrue();
      expect(f.receiver.receive(late, () => true)).assertUndefined();
      f.transfer.stop();
    });

    it('resendsTheIdenticalRevisionAfterLostAckAndStopsOnReceiptOrDisconnect', 0, async () => {
      const f = new TransferFixture();
      f.start();
      const data = f.update('一起');
      await Promise.resolve();
      f.timer();
      expect(f.transfer.phase).assertEqual('retry');
      expect(f.delay).assertEqual(2000);
      f.timer();
      expect(f.sent[1].revision).assertEqual(data.revision);
      f.transfer.acknowledge(WearP2pPacket.profileReceipt('user', data.ts!, data.revision!));
      await Promise.resolve();
      f.timer();
      expect(f.transfer.phase).assertEqual('confirmed');
      f.update('出发', true);
      f.transfer.stop();
      f.timer();
      expect(f.sent.length).assertEqual(2);
      expect(f.transfer.phase).assertEqual('idle');
    });

    it('boundsTransportFailuresAndNeverClaimsLegacyConfirmation', 0, async () => {
      const f = new TransferFixture();
      f.start();
      f.succeeds = false;
      f.update('启程');
      await Promise.resolve();
      f.timer();
      await Promise.resolve();
      expect(f.delay).assertEqual(6000);
      f.timer();
      await Promise.resolve();
      expect(f.transfer.phase).assertEqual('failed');
      f.timer();
      expect(f.sent.length).assertEqual(3);
      const hello = f.transfer.begin('user');
      f.transfer.sentHello(hello);
      f.timer();
      expect(f.sent[3].type).assertEqual('hello');
      f.timer();
      expect(f.transfer.phase).assertEqual('sent');
      f.succeeds = true;
      const legacy = f.update('旧版');
      await Promise.resolve();
      expect(legacy.revision).assertUndefined();
      expect(f.transfer.phase).assertEqual('sent');
    });
  });
}
