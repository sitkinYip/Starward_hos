import { milestoneDays } from 'wear_common';
import { decodeMilestones } from '../main/ets/data/MilestoneDecoder';
import { readWidgetEvent } from '../main/ets/platform/widget/WidgetEvent';
import { widgetMilestone } from '../main/ets/business/WidgetMilestone';
import { describe, expect, it } from '@ohos/hypium';
import { AssignmentSummary, Player, Rank } from '../main/ets/business/Models';
import { ProgressAttempt, ProgressWatchDetail } from '../main/ets/business/ProgressWatch';
import {
  deriveWidgetCompanion, deriveWidgetJourney, deriveWidgetPassport, readWidgetPayload, validWidgetAvatarData,
  validWidgetSnapshot, WIDGET_AVATAR_MAX_BYTES, WidgetPassport, WidgetSnapshot,
  widgetAttemptTime, widgetIntent, WidgetPayload, widgetPayload
} from '../main/ets/business/WidgetSnapshot';

const NOW: number = Date.parse('2026-12-02T16:00:00Z');
const AVATAR_KEY: string = 'av_0123456789abcdef0123456789abcdef';

function assignment(status: string, id: string = status): AssignmentSummary {
  const item: AssignmentSummary = new AssignmentSummary();
  item.id = id;
  item.player = 'player-private-id';
  item.title = '关于初见的故事';
  item.status = status;
  item.completedLevels = status === 'completed' ? 7 : (status === 'active' ? 3 : 0);
  item.totalLevels = 7;
  return item;
}

export default function widgetSnapshotTests(): void {
  describe('WidgetSnapshot', () => {
    it('acceptsOnlyMatchingCardActionsIncludingTheApi26Envelope', 0, () => {
      const event = '{"widgetEvent":"deadline","params":{"widgetEvent":"deadline"},"action":"message"}';
      expect(readWidgetEvent(event)).assertEqual('deadline');
      expect(readWidgetEvent('{"widgetEvent":"deadline"}')).assertEqual('deadline');
      expect(readWidgetEvent(event.replace('deadline', 'nextDate'))).assertNull();
      expect(readWidgetEvent(event.replace('message', 'router'))).assertNull();
      expect(readWidgetEvent('{"widgetEvent":"nextDate","id":"other"}')).assertNull();
      expect(readWidgetEvent('null')).assertNull();
    });

    it('projectsOneDatePerFormAndKeepsPrivateIdentifiersOutOfTheHost', 0, () => {
      const raw = '{"v":1,"player":"a","defaultId":"first001first00","items":[' +
        '{"id":"first001first00","type":"anniversary","date":"2026-12-01","label":"初见"},' +
        '{"id":"second02second0","type":"countdown","date":"2026-12-05","label":"去看海"}]}';
      const dates = decodeMilestones(raw, 'a');
      const pass = new WidgetPassport();
      pass.name = '旅人';
      const snap = new WidgetSnapshot('private', false, deriveWidgetJourney([], 0, 0, 0, NOW), pass, null, dates);
      expect(validWidgetSnapshot(snap)).assertTrue();
      const first = widgetPayload('milestone', false, snap, NOW);
      expect(first.milestone?.label).assertEqual('初见');
      expect(first.milestone?.refreshAt).assertEqual(NOW + 86400000);
      expect(widgetIntent('milestone', first, NOW)).assertEqual('milestone');
      const id = dates.items[1].id;
      const wire = JSON.stringify(widgetPayload('milestone', true, snap, NOW, id));
      expect(wire.includes('private') || wire.includes(id) || wire.includes('初见')).assertFalse();
      expect(readWidgetPayload(wire, 'milestone').milestone?.label).assertEqual('去看海');
      expect(readWidgetPayload(wire, 'journey').milestone).assertUndefined();
      expect(readWidgetPayload(wire.replace('"label"', '"total":2,"label"'), 'milestone').milestone).assertUndefined();
      expect(widgetMilestone(dates, 'removed', NOW).label).assertEqual('初见');
      expect(widgetPayload('passport', true, snap, NOW).milestone).assertUndefined();
      expect(widgetPayload('milestone', true, null, NOW).milestone).assertUndefined();
      const old = JSON.stringify(snap);
      const errors = [raw.replace('"a"', '"b"'), raw.replace('2026-12-01', '2026-02-29'),
        raw.replace('second02second0', 'first001first00'), raw.replace('countdown', 'other'),
        raw.replace('first001first00', 'second02second0')];
      let rejected: number = 0;
      for (const value of errors) {
        try { decodeMilestones(value, 'a'); } catch { rejected++; }
      }
      expect(rejected).assertEqual(errors.length);
      expect(validWidgetSnapshot(JSON.parse(old.replace('"label"', '"token":"extra","label"')) as WidgetSnapshot)).assertFalse();
    });
    it('countsDaysOnEitherSideOfTheTargetInChinaWithoutChangingTheAnchorDate', 0, () => {
      expect(milestoneDays('2026-12-03', NOW - 1, 'countdown')).assertEqual(-1);
      expect(milestoneDays('2026-12-03', NOW, 'countdown')).assertEqual(0);
      expect(milestoneDays('2026-12-03', NOW + 86400000, 'countdown')).assertEqual(1);
      expect(milestoneDays('2026-12-03', NOW, 'anniversary')).assertEqual(1);
      expect(milestoneDays('2026-12-01', NOW, 'anniversary')).assertEqual(3);
      expect(milestoneDays('2026-12-01', NOW, 'countdown')).assertEqual(2);
    });
    it('formatsTheEventTimeWithoutUsingTheCurrentTime', 0, () => {
      expect(widgetAttemptTime(new Date(2026, 0, 7, 8, 4).getTime())).assertEqual('01-07 08:04');
      expect(widgetAttemptTime(new Date(2026, 11, 2, 23, 59).getTime())).assertEqual('12-02 23:59');
      expect(widgetAttemptTime(0)).assertEqual('');
      expect(widgetAttemptTime(Number.NaN)).assertEqual('');
    });
    it('prioritizesActiveThenReadyThenRewardAndInboxBeforeCompletion', 0, () => {
      const active: AssignmentSummary = assignment('active');
      const ready: AssignmentSummary = assignment('assigned');
      const completed: AssignmentSummary = assignment('completed');
      const withdrawn: AssignmentSummary = assignment('cancelled');
      const snapshot: WidgetSnapshot = new WidgetSnapshot('local-capsule', false,
        deriveWidgetJourney([ready, active, completed], 5, 1, 2, NOW),
        new WidgetPassport(), null);
      expect(snapshot.journey.state).assertEqual('active');
      expect(snapshot.journey.solved).assertEqual(3);
      expect(snapshot.journey.total).assertEqual(7);
      expect(snapshot.journey.pending).assertEqual(1);
      expect(snapshot.journey.unread).assertEqual(2);
      expect(widgetIntent('journey', widgetPayload('journey', true, snapshot, NOW), NOW))
        .assertEqual('assignment:active');
      expect(deriveWidgetJourney([ready, completed], 5, 1, 2, NOW).state).assertEqual('ready');
      expect(deriveWidgetJourney([completed], 5, 1, 2, NOW).state).assertEqual('reward');
      expect(deriveWidgetJourney([completed], 5, 0, 2, NOW).state).assertEqual('inbox');
      expect(deriveWidgetJourney([completed, withdrawn], 5, 0, 0, NOW).state).assertEqual('complete');
      expect(deriveWidgetJourney([completed], 5, 0, 0, NOW, false).state).assertEqual('idle');
      expect(deriveWidgetJourney([], 5, 0, 0, NOW).state).assertEqual('idle');
      expect(widgetIntent('journey', widgetPayload('journey', false, null, NOW), NOW)).assertEqual('login');
    });

    it('keepsUnavailableScenesAndExpiredTitlesOutOfCardRoutes', 0, () => {
      const active: AssignmentSummary = assignment('active');
      const future: AssignmentSummary = assignment('assigned', 'future');
      const locked: AssignmentSummary = assignment('assigned', 'locked');
      active.endsAt = new Date(NOW + 1000).toISOString();
      future.startsAt = new Date(NOW + 3600000).toISOString();
      locked.minLevel = 9;
      const before: WidgetSnapshot = new WidgetSnapshot('local-capsule', false,
        deriveWidgetJourney([active, future, locked], 3, 0, 1, NOW), new WidgetPassport(), null);
      const expired: WidgetPayload = widgetPayload('journey', true, before, NOW + 1000);
      expect(expired.journey?.title).assertEqual('');
      expect(widgetIntent('journey', expired, NOW + 1000)).assertEqual('inbox');
      expect(deriveWidgetJourney([active, locked, future], 3, 0, 0, NOW + 1000).assignmentId).assertEqual('future');
      expect(deriveWidgetJourney([active, locked], 3, 0, 0, NOW + 1000).state).assertEqual('idle');
    });

    it('derivesPassportFromValidatedProgressAndLevelThresholds', 0, () => {
      const player: Player = new Player();
      player.level.order = 5;
      player.level.minTotalXp = 1500;
      player.nextLevel = new Rank();
      player.nextLevel.order = 6;
      player.nextLevel.minTotalXp = 2000;
      player.totalXp = 1860;
      const summary: WidgetPassport = deriveWidgetPassport(player, [assignment('completed'), assignment('active')], 4);
      expect(summary.solved).assertEqual(10);
      expect(summary.sessions).assertEqual(2);
      expect(summary.collected).assertEqual(4);
      expect(summary.experience).assertEqual(72);
      expect(summary.remainingXp).assertEqual(140);
      expect(deriveWidgetPassport(player, null, null).solved).assertNull();
      expect(deriveWidgetPassport(player, [assignment('completed')], 0).complete).assertTrue();
    });

    it('derivesAnImageKeyOnlyForAPlayerWithAReadyAvatar', 0, () => {
      const player: Player = new Player();
      expect(deriveWidgetPassport(player, null, null, AVATAR_KEY).avatarKey).assertEqual('');
      player.avatar = 'protected-avatar.png';
      expect(deriveWidgetPassport(player, null, null).avatarKey).assertEqual('');
      expect(deriveWidgetPassport(player, null, null, '../avatar').avatarKey).assertEqual('');
      expect(deriveWidgetPassport(player, null, null, AVATAR_KEY).avatarKey).assertEqual(AVATAR_KEY);
    });

    it('boundsTheEncodedAvatarAndChecksItsImageSignature', 0, () => {
      expect(validWidgetAvatarData(new ArrayBuffer(0))).assertFalse();
      expect(validWidgetAvatarData(new ArrayBuffer(8))).assertFalse();
      const header: Uint8Array = new Uint8Array([255, 216, 255]);
      const oversized: Uint8Array = new Uint8Array(WIDGET_AVATAR_MAX_BYTES + 1);
      oversized.set(header);
      expect(validWidgetAvatarData(header.buffer as ArrayBuffer)).assertTrue();
      expect(validWidgetAvatarData(oversized.buffer as ArrayBuffer)).assertFalse();
    });

    it('acceptsOnlyTheVersionKeyAndWhitelistedFieldsInAPassportBinding', 0, () => {
      const player: Player = new Player();
      player.avatar = 'protected-avatar.png';
      const summary: WidgetSnapshot = new WidgetSnapshot('local-owner', false,
        deriveWidgetJourney(null, 0, 0, 0, NOW), deriveWidgetPassport(player, null, null, AVATAR_KEY), null);
      const wire: string = JSON.stringify(widgetPayload('passport', true, summary, NOW));
      expect(wire.includes(player.avatar)).assertFalse();
      expect(readWidgetPayload(wire, 'passport').passport?.avatarKey).assertEqual(AVATAR_KEY);
      expect(readWidgetPayload(wire.replace(',"avatarKey":"' + AVATAR_KEY + '"', ''), 'passport')
        .passport?.name).assertEqual(summary.passport.name);
      for (const value of ['https://example.com/avatar', '../avatar', AVATAR_KEY + '\n', AVATAR_KEY.toUpperCase()]) {
        expect(readWidgetPayload(wire.replace(AVATAR_KEY, JSON.stringify(value).slice(1, -1)), 'passport')
          .passport).assertNull();
      }
      for (const field of ['url', 'fileToken', 'path', 'formImages']) {
        const injected: string = wire.replace('"avatarKey"', '"' + field + '":"secret","avatarKey"');
        expect(readWidgetPayload(injected, 'passport').passport).assertNull();
      }
      expect(readWidgetPayload(wire, 'journey').passport).assertNull();
    });

    it('projectsOnlyDisplayFieldsAndNeverPublishesAnExpiredGrant', 0, () => {
      const player: Player = new Player();
      player.id = 'secret-player-id';
      player.account = 'secret-login-account';
      player.avatar = 'https://example.com/secret-protected-avatar';
      player.displayName = '星旅人\u202E';
      const item: AssignmentSummary = assignment('active');
      item.description = 'secret-question-or-body';
      const detail: ProgressWatchDetail = new ProgressWatchDetail();
      detail.watch.id = 'progresswatch01';
      detail.watch.playerName = '轻舟';
      detail.watch.title = item.title;
      detail.watch.subscribed = true;
      detail.watch.expiresAt = new Date(NOW + 1000).toISOString();
      detail.total = 7;
      detail.currentPosition = 5;
      const wrong: ProgressAttempt = new ProgressAttempt();
      wrong.position = 5;
      wrong.result = 'incorrect';
      wrong.submittedAt = new Date(NOW).toISOString();
      wrong.submittedAnswer = 'secret-answer';
      wrong.submittedOptionLabel = 'secret-option';
      detail.recent = [wrong];
      const summary: WidgetSnapshot = new WidgetSnapshot('opaque-account-key', false,
        deriveWidgetJourney([item], 5, 1, 1, NOW), deriveWidgetPassport(player, [item], 2),
        deriveWidgetCompanion(detail, NOW));
      const wire: string = JSON.stringify(summary);
      expect(validWidgetSnapshot(summary)).assertTrue();
      expect(validWidgetSnapshot(JSON.parse(wire.replace('"watchId"', '"token":"extra","watchId"')) as WidgetSnapshot))
        .assertFalse();
      expect(wire.includes('secret')).assertFalse();
      expect(wire.includes('submittedAnswer')).assertFalse();
      expect(summary.passport.avatarKey).assertEqual('');
      expect(summary.passport.name).assertEqual('星旅人');
      const visible: WidgetPayload = widgetPayload('companion', true, summary, NOW);
      expect(visible.companion?.result).assertEqual('incorrect');
      expect(visible.companion?.position).assertEqual(5);
      expect(visible.companion?.total).assertEqual(7);
      expect(visible.journey).assertNull();
      expect(visible.passport).assertNull();
      expect(JSON.stringify(visible).includes('opaque-account-key')).assertFalse();
      expect(readWidgetPayload(JSON.stringify(visible), 'companion').companion?.playerName).assertEqual('轻舟');
      expect(readWidgetPayload(JSON.stringify(visible), 'passport').companion).assertNull();
      expect(widgetIntent('companion', visible, NOW)).assertEqual('progress:progresswatch01');
      expect(widgetPayload('companion', true, summary, NOW + 1000).companion).assertNull();
      expect(widgetIntent('companion', visible, NOW + 1000)).assertEqual('journey');
      detail.watch.subscribed = false;
      expect(deriveWidgetCompanion(detail, NOW)).assertNull();
    });
  });
}
