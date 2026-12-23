import { describe, expect, it } from '@ohos/hypium';
import { decodeWearPacket, encodeWearPacket, milestoneDays, WearAwakeningStateMachine, WearHistory,
  WearP2pPacket, WearSceneIcons, WearSyncProfile, WearPeerRole, WearTiming } from 'wear_common';
import { decodeWearConfig, validateWearReceipt } from '../main/ets/data/WearConfigDecoder';
import { decodeNarrative } from '../main/ets/data/NarrativeDecoder';

function roundTrip(packet: WearP2pPacket, sender: WearPeerRole): void {
  const value = encodeWearPacket(packet, sender) ?? '';
  expect(decodeWearPacket(value, sender)?.type).assertEqual(packet.type);
  expect(decodeWearPacket(value, sender === 'phone' ? 'watch' : 'phone')).assertNull();
}

export default function wearCompanionTests(): void {
  describe('WearCompanion', () => {
    it('decodesAnIndependentProfileWithConservativeDefaults', 0, () => {
      const config = decodeWearConfig('{"player":"a","v":1,"enabled":true,"newField":42,' +
        '"awakening":{"key":"a","letterId":"l","assignmentId":"t"},' +
        '"radar":{"tone":"gold","label":"星光"},"milestone":{"date":"2024-02-29"}}', 'a');
      expect(config.awakening?.letterId).assertEqual('l');
      expect(config.milestone?.date).assertEqual('2024-02-29');
      expect(config.timing.autoSeconds).assertEqual(8);
      expect(config.timing.pulseMs).assertEqual(1800);
      expect(config.timing.vibration).assertTrue();
      expect(config.refreshSeconds).assertEqual(300);
    });
    it('keepsValidSectionsAndIgnoresInvalidOverrides', 0, () => {
      const config = decodeWearConfig('{"player":"a","v":1,"enabled":true,"milestone":{"date":"2023-02-29"},' +
        '"radar":{"tone":"new","label":"星光"},"awakening":{"key":"k","letterId":"../id","assignmentId":""},' +
        '"effects":{"vibration":false,"pulseMs":50000,"autoSeconds":0,"future":true}}', 'a');
      expect(config.awakening).assertUndefined();
      expect(config.radar?.label).assertEqual('星光');
      expect(config.radar?.tone).assertEqual('idle');
      expect(config.milestone?.date).assertEqual('');
      expect(config.timing.autoSeconds).assertEqual(0);
      expect(config.timing.vibration).assertFalse();
      expect(config.timing.pulseMs).assertEqual(1800);
      const disabled = decodeWearConfig('{"player":"a","v":1,"enabled":false,"radar":{"label":"不显示"}}', 'a');
      expect(disabled.radar).assertUndefined();
    });
    it('rejectsUnknownVersionsAccountMismatchAndMismatchedReceipts', 0, () => {
      for (const body of ['null', '{}', '{"v":2,"player":"a","enabled":true}', '{"v":1,"player":"b","enabled":true}',
        '{"v":1,"player":"a","enabled":1}']) {
        let rejected = false;
        try { decodeWearConfig(body, 'a'); } catch { rejected = true; }
        expect(rejected).assertTrue();
      }
      let rejected = false;
      validateWearReceipt('{"id":"k","status":"presented"}', 'k');
      try { validateWearReceipt('{"id":"b","status":"presented"}', 'k'); } catch { rejected = true; }
      expect(rejected).assertTrue();
    });
    it('decodesOnlyShortFinaleTextFromTheAuthorizedNarrative', 0, () => {
      const prefix = '{"id":"n","title":"终章","kind":"bless","payload":{"phrases":[{"text":"星"}],"wearableLine":';
      expect(decodeNarrative(prefix + '"星海"}}').wearableLine).assertEqual('星海');
      expect(decodeNarrative(prefix + '12}}').wearableLine).assertEqual('');
    });
    it('keepsTheShortLineWhenDecorationsAreAbsentOrUnknown', 0, () => {
      const prefix = '{"id":"n","title":"终章","kind":"bless","payload":{"phrases":[{"text":"星"}],"wearableIcon":';
      for (const icon of ['orbit', 'heart', 'moon', 'rings', 'compass', 'comet', 'planet', 'letter', 'gem', 'bloom']) {
        const content = decodeNarrative(prefix + '"' + icon + '","wearableLine":"星海"}}');
        expect(content.wearableIcon).assertEqual(icon);
        const packet = new WearP2pPacket('s', 'enter_finale');
        packet.line = content.wearableLine;
        packet.icon = icon;
        roundTrip(packet, 'phone');
      }
      expect(decodeNarrative(prefix + '"moon"}}').wearableIcon).assertEqual('');
      const future = decodeNarrative(prefix + '"future","wearableLine":"星海"}}');
      expect(future.wearableIcon).assertEqual('');
      expect(future.wearableLine).assertEqual('星海');
      const frame = '{"v":1,"scope":"s","type":"enter_finale","line":"同行"';
      expect(decodeWearPacket(frame + ',"icon":"future"}', 'phone')).assertNull();
      expect(decodeWearPacket(frame + ',"icon":"orbit","url":"x"}', 'phone')).assertNull();
      expect(decodeWearPacket('{"v":1,"scope":"s","type":"watch_state","worn":true,"pendingKey":""}',
        'watch')?.type).assertEqual('watch_state');
    });
    it('selectsTaskIconsAndRecoversFromIndividualUnknownFields', 0, () => {
      const prefix = '{"v":1,"player":"a","enabled":true,';
      const effects = '"effects":{"icons":{"radar":"comet","waiting":"letter","home":"future","pulse":1}}}';
      const config = decodeWearConfig(prefix + '"radar":{"label":"启程","icon":"compass"},' + effects, 'a');
      expect(config.icons?.radar).assertEqual('compass');
      expect(config.icons?.home).assertEqual('');
      expect(config.icons?.waiting).assertEqual('letter');
      expect(config.icons?.pulse).assertEqual('');
      expect(decodeWearConfig(prefix + effects, 'a').icons?.radar).assertEqual('comet');
      expect(decodeWearConfig(prefix + '"effects":{"icons":{"home":"unknown"}}}', 'a').icons).assertUndefined();
    });
    it('roundTripsArtworkOnlyInNegotiatedProfilesAndValidatesTheWholeSet', 0, () => {
      const profile = new WearSyncProfile();
      const art = new WearSceneIcons();
      art.home = 'planet';
      art.pulse = 'gem';
      profile.icons = art;
      expect(WearP2pPacket.profile('s', profile, false).icons).assertUndefined();
      roundTrip(WearP2pPacket.profile('s', profile), 'phone');
      profile.timing = new WearTiming();
      roundTrip(WearP2pPacket.profile('s', profile), 'phone');
      roundTrip(WearP2pPacket.artwork('s'), 'watch');
      art.radar = 'file:/unknown';
      expect(encodeWearPacket(WearP2pPacket.profile('s', profile), 'phone')).assertNull();
      expect(decodeWearPacket('{"v":1,"scope":"s","type":"watch_artwork","iconSet":1}', 'watch')).assertNull();
    });
    it('validatesOptionalSixDigitHaloWithoutRequiringAnIcon', 0, () => {
      const prefix = '{"id":"n","title":"终章","kind":"bless","payload":{"phrases":[{"text":"星"}],"wearableHaloColor":';
      const frame = '{"v":1,"scope":"s","type":"enter_finale","line":"同行","haloColor":';
      const valid = decodeNarrative(prefix + '"#AabbCC","wearableLine":"星海"}}');
      expect(valid.wearableHaloColor).assertEqual('#AABBCC');
      expect(decodeNarrative(prefix + '"#AABBCC"}}').wearableHaloColor).assertEqual('');
      for (const value of ['"#fff"', '"#ffeedd00"', '"#00FF0X"', '"#000000 "', 'true', '[]', 'null']) {
        const partial = decodeNarrative(prefix + value + ',"wearableIcon":"moon","wearableLine":"星海"}}');
        expect(partial.wearableHaloColor).assertEqual('');
        expect(partial.wearableLine).assertEqual('星海');
        expect(partial.wearableIcon).assertEqual('moon');
        expect(decodeWearPacket(frame + value + '}', 'phone')).assertNull();
      }
      expect(decodeWearPacket(frame + '"#FFFFFF","extra":true}', 'phone')).assertNull();
      roundTrip(WearP2pPacket.capabilities('s'), 'watch');
      expect(decodeWearPacket('{"v":1,"scope":"s","type":"watch_capabilities","finaleHalo":false}', 'watch')).assertNull();
      const packet = new WearP2pPacket('s', 'enter_finale');
      packet.line = '星海';
      packet.haloColor = '#68DEC7';
      roundTrip(packet, 'phone');
      packet.icon = 'moon';
      roundTrip(packet, 'phone');
    });
    it('supportsTapOnlyAndBoundedTimingWithoutChangingDefaultPackets', 0, () => {
      const profile = new WearSyncProfile();
      profile.timing = new WearTiming();
      profile.timing.autoSeconds = 0;
      profile.timing.vibration = false;
      roundTrip(WearP2pPacket.profile('a', profile), 'phone');
      profile.timing.pulseMs = 799;
      expect(encodeWearPacket(WearP2pPacket.profile('a', profile), 'phone')).assertNull();
      const state = new WearAwakeningStateMachine('a');
      state.arm('k');
      state.detect(true, 100, 0);
      expect(state.trigger('auto', 90000)).assertNull();
      expect(state.trigger('tap', 90000)?.source).assertEqual('tap');
      state.arm('next');
      state.detect(true, 100, 3);
      expect(state.trigger('auto', 3099)).assertNull();
      expect(state.trigger('auto', 3100)?.source).assertEqual('auto');
    });
    it('retimesOnlyAWornUnconfirmedActivity', 0, () => {
      const state = new WearAwakeningStateMachine('scope');
      state.arm('activity');
      state.reschedule(10, 3);
      expect(state.dueAt).assertEqual(0);
      state.detect(true, 50);
      state.reschedule(100, 0);
      expect(state.trigger('auto', 12000)).assertNull();
      state.reschedule(12000, 4);
      expect(state.trigger('auto', 15999)).assertNull();
      expect(state.trigger('auto', 16000)?.key).assertEqual('activity');
      state.reschedule(16001, 8);
      expect(state.dueAt).assertEqual(0);
    });
    it('usesInclusiveChinaMidnightAndRealCalendarDates', 0, () => {
      const midnight = Date.parse('2024-02-29T16:00:00Z');
      expect(milestoneDays('2024-02-29', midnight - 1)).assertEqual(1);
      expect(milestoneDays('2024-02-29', midnight)).assertEqual(2);
      expect(milestoneDays('2024-03-01', midnight - 1)).assertEqual(-1);
      expect(milestoneDays('2024-03-01', midnight)).assertEqual(1);
      expect(milestoneDays('2025-01-01', Date.parse('2024-12-30T16:00:00Z'))).assertEqual(-1);
      expect(milestoneDays('1900-02-29', midnight)).assertNull();
      expect(milestoneDays('0000-01-01', midnight)).assertNull();
      expect(milestoneDays('2000-02-29', midnight)).assertLarger(1);
    });
    it('roundTripsNineDirectionalMessages', 0, () => {
      const profile = new WearSyncProfile();
      profile.radarLabel = '星光';
      roundTrip(WearP2pPacket.profile('s', profile), 'phone');
      roundTrip(WearP2pPacket.keyed('s', 'arm_awakening', 'k'), 'phone');
      roundTrip(WearP2pPacket.keyed('s', 'ack_awakening', 'k'), 'phone');
      roundTrip(WearP2pPacket.keyed('s', 'watch_worn_ack', 'k', 'tap'), 'watch');
      const hello = new WearP2pPacket('s', 'hello');
      hello.ts = 1;
      roundTrip(hello, 'phone');
      const pulse = new WearP2pPacket('s', 'pulse_xp');
      pulse.delta = 150;
      roundTrip(pulse, 'phone');
      const finale = new WearP2pPacket('s', 'enter_finale');
      finale.line = '同行';
      roundTrip(finale, 'phone');
      roundTrip(new WearP2pPacket('s', 'exit_finale'), 'phone');
      roundTrip(new WearAwakeningStateMachine('s').hello()[0], 'watch');
    });
    it('rejectsInvalidVersionScopeFieldsAndUtf8ByteLength', 0, () => {
      const close = '{"scope":"s","type":"exit_finale","v":1}';
      expect(decodeWearPacket(close.padEnd(4095), 'phone')?.type).assertEqual('exit_finale');
      expect(decodeWearPacket(close.padEnd(4096), 'phone')).assertNull();
      const text = '{"scope":"s","type":"enter_finale","v":1,"line":"星光"}';
      expect(decodeWearPacket(text.padEnd(4092), 'phone')).assertNull();
      for (const bad of [close.replace(':1', ':2'), close.replace('"s"', '""'), text.replace('星光', 'x'.repeat(17)),
        close.replace('}', ',"url":"x"}'), 'null', '[]', '{', '{"scope":"s","type":"pulse_xp","v":1,"delta":1.1}']) {
        expect(decodeWearPacket(bad, 'phone')).assertNull();
      }
      expect(encodeWearPacket(WearP2pPacket.keyed('s', 'watch_worn_ack', 'a'), 'watch')).assertNull();
    });
    it('requiresWearAndCancelsAutoOnRemoval', 0, () => {
      const state = new WearAwakeningStateMachine('one');
      expect(state.detect(true, 0)).assertFalse();
      state.arm('k');
      expect(state.trigger('tap', 1)).assertNull();
      expect(state.detect(true, 100)).assertTrue();
      expect(state.detect(true, 200)).assertFalse();
      state.arm('k');
      expect(state.trigger('auto', 8099)).assertNull();
      state.detect(false, 8100);
      expect(state.trigger('auto', 8101)).assertNull();
      state.detect(true, 9000);
      expect(state.trigger('auto', 17000)?.source).assertEqual('auto');
      expect(state.trigger('tap', 17001)).assertNull();
    });
    it('keepsWearDetectionLocalAndAnnouncesOnlyCapabilitiesUntilTriggered', 0, () => {
      const state = new WearAwakeningStateMachine('one');
      state.arm('event');
      const initial = encodeWearPacket(state.hello()[0], 'watch') ?? '';
      expect(initial.includes('finaleIcons')).assertTrue();
      expect(initial.includes('worn')).assertFalse();
      expect(initial.includes('pendingKey')).assertFalse();
      state.detect(true, 100);
      expect(state.hello().length).assertEqual(1);
      expect(encodeWearPacket(state.hello()[0], 'watch')).assertEqual(initial);
      state.trigger('tap', 101);
      expect(encodeWearPacket(state.hello()[0], 'watch')).assertEqual(initial);
      expect(state.hello()[1].key).assertEqual('event');
      expect(decodeWearPacket('{"v":1,"scope":"s","type":"watch_state","finaleIcons":false}', 'watch')).assertNull();
      expect(decodeWearPacket('{"v":1,"scope":"s","type":"watch_state","finaleIcons":true,"worn":true}', 'watch')).assertNull();
    });
    it('replaysPendingAfterRestartAndAcceptsOnlyMatchingReceipt', 0, () => {
      const state = new WearAwakeningStateMachine('one');
      state.arm('k');
      state.detect(true, 100);
      expect(state.trigger('tap', 101)?.key).assertEqual('k');
      const restored = new WearAwakeningStateMachine('one', JSON.parse(JSON.stringify(state.history)) as WearHistory);
      expect(restored.hello()[1].source).assertEqual('tap');
      expect(restored.acknowledge(WearP2pPacket.keyed('two', 'ack_awakening', 'k'))).assertFalse();
      expect(restored.acknowledge(WearP2pPacket.keyed('one', 'ack_awakening', 'old'))).assertFalse();
      expect(restored.acknowledge(WearP2pPacket.keyed('one', 'ack_awakening', 'k'))).assertTrue();
      expect(restored.hello().length).assertEqual(1);
      restored.arm('next');
      restored.arm('k');
      expect(restored.stage).assertEqual('synced');
      expect(restored.detect(true, 110)).assertFalse();
    });
  });
}
