import { describe, expect, it } from '@ohos/hypium';
import { GameFailure } from '../main/ets/business/Models';
import { decodeArchiveDate } from '../main/ets/data/ArchiveDateDecoder';
import { decodeMailboxArchive } from '../main/ets/data/MailboxDecoder';
import { formatArchiveDate, formatShortDateTime } from '../main/ets/ui/core/StarwardDateFormat';
import { decodeApiFailure, decodeAssignment, decodeAssignments, decodeFileToken, decodeLogin, decodePassword,
  decodeNotifications, decodeNotificationReceipt, decodePlayer, decodeRewards } from '../main/ets/data/DtoDecoder';
import { WEB_ASSIGNMENT_JSON, WEB_ASSIGNMENTS_JSON, WEB_PLAYER_JSON } from './fixtures/WebFixture';

export const PLAYER_JSON: string = '{"id":"playeralice","account":"alice","displayName":"Alice","avatar":"","mustChangePassword":true,"totalXp":0,"level":{"id":"rank1","order":1,"name":"初见者","minTotalXp":0},"nextLevel":null}';
export const ASSIGNMENT_JSON: string = '{"id":"assignment1","player":"playeralice","session":"session1","status":"assigned","order":1,"startsAt":"","endsAt":"","startedAt":"","completedAt":"","previousAssignment":"","title":"星辰探险","description":"测试场次","minLevel":1,"maxLevel":null,"completedLevels":0,"totalLevels":2,"currentIndex":0,"serverTime":"2026-10-27T00:00:00Z"}';

function expectContractFailure(action: () => void): void {
  let code: string = '';
  try {
    action();
  } catch (error) {
    code = (error as GameFailure).code;
  }
  expect(code).assertEqual('CONTRACT_ERROR');
}

function playerWithDisplay(display: string): string {
  return PLAYER_JSON.slice(0, -1) + ',"extraDisplay":' + display + '}';
}

export default function contractTests(): void {
  describe('Contract', () => {
    it('showsTheCalendarDayWithoutChangingTheOriginalEventTime', 0, () => {
      const instant: string = '2026-12-14T00:30:00Z';
      const base: string = '"assignmentId":"a","sessionTitle":"探索","title":"回忆"';
      const letter = decodeMailboxArchive('{"category":"star_letters","nextCursor":null,"items":[{' + base +
        ',"id":"a:n","contentId":"n","description":"","origin":"finale","sentAt":"' + instant +
        '","dateDisplay":{"mode":"custom","date":"2026-03-17"}}]}', 'star_letters').letters[0];
      expect(letter.sentAt).assertEqual(instant);
      expect(formatArchiveDate(letter.sentAt, letter.dateDisplay, true)).assertEqual('2026年3月17日');
      const clue = decodeMailboxArchive('{"category":"session_clues","nextCursor":null,"items":[{' + base +
        ',"id":"a:c","clueId":"c","unlockedAt":"' + instant + '","dateDisplay":{"mode":"hidden"}}]}',
        'session_clues').clues[0];
      expect(clue.unlockedAt).assertEqual(instant);
      expect(formatArchiveDate(clue.unlockedAt, clue.dateDisplay, true)).assertEqual('');
      expect(formatArchiveDate(instant, decodeArchiveDate(undefined), true)).assertEqual(formatShortDateTime(instant, true));
      expect(formatArchiveDate(instant, decodeArchiveDate(JSON.parse('{"mode":"actual"}')), false))
        .assertEqual(formatShortDateTime(instant, false));
    });

    it('validatesCalendarDaysAndRejectsUnknownOrAmbiguousOverrides', 0, () => {
      const leap = decodeArchiveDate(JSON.parse('{"mode":"custom","date":"2024-02-29"}'));
      expect(formatArchiveDate('', leap, false)).assertEqual('2024年2月29日');
      const bad: string[] = ['null', '{"mode":"inherit"}', '{"mode":"custom"}', '{"mode":"custom","date":"2026-02-29"}',
        '{"mode":"custom","date":"0000-01-01"}', '{"mode":"custom","date":"2026-03-17T00:00:00Z"}',
        '{"mode":"hidden","date":"2026-03-17"}'];
      bad.forEach((value: string) => {
        expectContractFailure(() => { decodeArchiveDate(JSON.parse(value)); });
      });
    });

    it('validatesRewardOwnershipAndDropsSecretForNonAvailableGrants', 0, () => {
      const row: string = '{"id":"grant1","player":"owner","assignment":"","quantity":2,"status":"available",' +
        '"claimDetails":"synthetic private text","redeemedAt":"","created":"2026-11-17 03:00:00.000Z",' +
        '"snapshot":{"id":"gift1","name":"星港纪念物","image":"","description":"测试说明",' +
        '"claimMethod":"staff","publicInstructions":"公开指引"}}';
      expect(decodeRewards(`{"items":[${row}]}`, 'owner')[0].claimDetails).assertEqual('synthetic private text');
      const redeemed: string = row.replace('grant1', 'grant2').replace('available', 'redeemed');
      const both = decodeRewards(`{"items":[${redeemed},${row}]}`, 'owner');
      expect(both[0].status).assertEqual('redeemed');
      expect(both[0].claimDetails).assertEqual('');
      const edited = decodeRewards('{"items":[{"dateDisplay":{"mode":"custom","date":"2026-03-17"},' +
        redeemed.slice(1) + ']}', 'owner')[0];
      expect(edited.sameDetails(both[0])).assertFalse();
      expect(edited.dateDisplay.date).assertEqual('2026-03-17');
      expect(edited.redeemedAt).assertEqual(both[0].redeemedAt);
      expect(edited.claimDetails).assertEqual('');
      expect(both[1].quantity).assertEqual(2);
      expectContractFailure(() => { decodeRewards(`{"items":[${row},${row}]}`, 'owner'); });
      expectContractFailure(() => { decodeRewards(`{"items":[${row.replace('available', 'pending')}]}`, 'owner'); });
      let code: string = '';
      try { decodeRewards(`{"items":[${row}]}`, 'other'); } catch (error) { code = (error as GameFailure).code; }
      expect(code).assertEqual('REWARDS_SCOPE_MISMATCH');
    });

    it('validatesNotificationDatesAndReadReceiptsWithoutInventingReadState', 0, () => {
      const first: string = '{"id":"new","title":"来信","content":"正文","popupTitle":"","buttonText":"",' +
        '"sentAt":"2026-11-16 05:00:00.000Z","readAt":"","assignmentId":""}';
      expect(decodeNotifications(`{"items":[${first}]}`)[0].readAt).assertEqual('');
      expect(decodeNotificationReceipt('{"readAt":"2026-11-16 05:01:00.000Z"}'))
        .assertEqual('2026-11-16 05:01:00.000Z');
      expectContractFailure(() => { decodeNotifications(`{"items":[${first},${first}]}`); });
      expectContractFailure(() => { decodeNotifications(`{"items":[${first.replace('"readAt":""', '"readAt":false')}]}`); });
      expectContractFailure(() => { decodeNotificationReceipt('{"readAt":""}'); });
    });

    it('decodesFrozenWebPlayerFixtureWithoutReshaping', 0, () => {
      const player = decodePlayer(WEB_PLAYER_JSON);
      expect(player.id).assertEqual('playeralice');
      expect(player.displayName).assertEqual('远航者');
      expect(player.account).assertEqual('alice');
    });

    it('decodesFrozenWebAssignmentAndListFixturesWithoutReshaping', 0, () => {
      const detail = decodeAssignment(WEB_ASSIGNMENT_JSON);
      expect(detail.id).assertEqual('assignment1');
      expect(detail.title).assertEqual('星辰探险');
      expect(detail.totalLevels).assertEqual(2);
      const summaries = decodeAssignments(WEB_ASSIGNMENTS_JSON);
      expect(summaries.length).assertEqual(1);
      expect(summaries[0].title).assertEqual(detail.title);
      expect(summaries[0].totalLevels).assertEqual(detail.totalLevels);
    });

    it('decodesPocketBaseAuthAndPlayerBoundary', 0, () => {
      const auth = decodeLogin('{"token":"test-token","record":{"id":"playeralice"}}');
      expect(auth.playerId).assertEqual('playeralice');
      expect(auth.token).assertEqual('test-token');
      expect(decodePlayer(PLAYER_JSON).mustChangePassword).assertTrue();
      expect(decodePassword('{"token":"rotated-test-token","player":' + PLAYER_JSON + '}').player.id).assertEqual('playeralice');
    });

    it('decodesReadOnlyAssignmentProjection', 0, () => {
      const detail = decodeAssignment(ASSIGNMENT_JSON);
      expect(detail.id).assertEqual('assignment1');
      expect(detail.title).assertEqual('星辰探险');
      expect(detail.currentIndex).assertEqual(0);
      expect(detail.clueIds.length).assertEqual(0);
      const withPriorGrants: string = ASSIGNMENT_JSON.slice(0, -1) +
        ',"clues":[{"id":"already-granted"}]}';
      expect(decodeAssignment(withPriorGrants).clueIds[0]).assertEqual('already-granted');
      expect(decodeAssignments('{"items":[' + ASSIGNMENT_JSON + ']}').length).assertEqual(1);
      expect(decodeAssignments('{"items":[]}').length).assertEqual(0);
    });

    it('rejectsMalformedAndMissingAuthFields', 0, () => {
      expectContractFailure(() => { decodeLogin('<html>proxy</html>'); });
      expectContractFailure(() => { decodeLogin('{"token":"","record":{"id":"playeralice"}}'); });
      expectContractFailure(() => { decodeLogin('{"token":"token","record":null}'); });
      expectContractFailure(() => { decodePlayer(PLAYER_JSON.replace('"mustChangePassword":true', '"mustChangePassword":"false"')); });
      expectContractFailure(() => { decodePlayer(PLAYER_JSON.replace('"totalXp":0', '"totalXp":-1')); });
    });

    it('rejectsInvalidAssignmentDataRatherThanShowingEmptySuccess', 0, () => {
      expectContractFailure(() => { decodeAssignments('{"items":null}'); });
      expectContractFailure(() => { decodeAssignments('{"items":[null]}'); });
      expectContractFailure(() => { decodeAssignment(ASSIGNMENT_JSON.replace('"status":"assigned"', '"status":"unknown"')); });
      expectContractFailure(() => { decodeAssignment(ASSIGNMENT_JSON.replace('"serverTime":"2026-10-27T00:00:00Z"', '"serverTime":"nonsense"')); });
      expectContractFailure(() => { decodeAssignment(ASSIGNMENT_JSON.replace('"completedLevels":0', '"completedLevels":3')); });
    });

    it('usesStatusForProxyErrorsAndPreservesBusinessErrors', 0, () => {
      const unauthorized: GameFailure = decodeApiFailure('<html>error</html>', 401);
      expect(unauthorized.status).assertEqual(401);
      expect(unauthorized.code).assertEqual('UNAUTHORIZED');
      const blocked: GameFailure = decodeApiFailure('{"error":{"code":"MUST_CHANGE_PASSWORD","message":"请先修改密码"}}', 403);
      expect(blocked.code).assertEqual('MUST_CHANGE_PASSWORD');
      expect(blocked.message).assertEqual('请先修改密码');
    });

    it('fileTokenRequiresANonemptyString', 0, () => {
      expect(decodeFileToken('{"token":"temporary-file-token"}')).assertEqual('temporary-file-token');
      expectContractFailure(() => { decodeFileToken('{"token":""}'); });
      expectContractFailure(() => { decodeFileToken('{"token":null}'); });
      expectContractFailure(() => { decodeFileToken('{"token":5}'); });
      expectContractFailure(() => { decodeFileToken('{}'); });
    });

    it('defaultsAbsentAndNonArrayOptionalDisplayToEmptyWithoutWeakeningCorePlayer', 0, () => {
      expect(decodePlayer(PLAYER_JSON).extraDisplay.length).assertEqual(0);
      const values: string[] = ['null', '{}', '"legacy"', '2', 'true', '[]'];
      for (let i: number = 0; i < values.length; i++) {
        expect(decodePlayer(playerWithDisplay(values[i])).extraDisplay.length).assertEqual(0);
      }
      expectContractFailure(() => {
        decodePlayer(playerWithDisplay('null').replace('"totalXp":0', '"totalXp":"invalid"'));
      });
    });

    it('decodesOptionalAssignmentAnnouncementsWithoutWeakeningCoreDetails', 0, () => {
      const body: string = ASSIGNMENT_JSON.slice(0, -1) +
        ',"extraDisplay":[null,{"key":"notice","label":"启程","text":"原样保留\\n  第二行"},' +
        '{"key":"notice","label":"重复","text":"忽略"},{"key":"broken","label":23,"text":"忽略"}]}';
      const detail = decodeAssignment(body);
      expect(detail.extraDisplay.length).assertEqual(1);
      expect(detail.extraDisplay[0].key).assertEqual('notice');
      expect(detail.extraDisplay[0].label).assertEqual('启程');
      expect(detail.extraDisplay[0].text).assertEqual('原样保留\n  第二行');
      expect(decodeAssignment(ASSIGNMENT_JSON).extraDisplay.length).assertEqual(0);
      expect(decodeAssignment(ASSIGNMENT_JSON.slice(0, -1) + ',"extraDisplay":{}' + '}')
        .extraDisplay.length).assertEqual(0);
      expectContractFailure(() => { decodeAssignment(body.replace('"currentIndex":0', '"currentIndex":"0"')); });
    });

    it('preservesServerDisplayFieldsOnMeProfileAndPasswordPlayerDecoding', 0, () => {
      const body: string = playerWithDisplay('[{"key":"team","label":"所属队伍","text":"追星组\\n第二行","ignored":"extension"},' +
        '{"key":"","label":"","text":""}]');
      const player = decodePlayer(body);
      expect(player.extraDisplay.length).assertEqual(2);
      expect(player.extraDisplay[0].key).assertEqual('team');
      expect(player.extraDisplay[0].label).assertEqual('所属队伍');
      expect(player.extraDisplay[0].text).assertEqual('追星组\n第二行');
      expect(player.extraDisplay[1].key).assertEqual('');
      expect(player.extraDisplay[1].label).assertEqual('');
      expect(player.extraDisplay[1].text).assertEqual('');
      const rotated = decodePassword('{"token":"rotated-test-token","player":' + body + '}');
      expect(rotated.player.extraDisplay.length).assertEqual(2);
      expect(rotated.player.extraDisplay[0].text).assertEqual(player.extraDisplay[0].text);
    });

    it('isolatesMalformedOptionalDisplayItemsAndEnforcesTheFormalWebStringLimits', 0, () => {
      const display: string = '[null,[],1,true,"old",{},' +
        '{"key":1,"label":"队伍","text":"甲"},' +
        '{"key":"a","label":false,"text":"甲"},' +
        '{"key":"b","label":"队伍","text":null},' +
        '{"key":"c","label":"队伍"},' +
        '{"key":"' + 'k'.repeat(61) + '","label":"队伍","text":"甲"},' +
        '{"key":"d","label":"' + '字'.repeat(101) + '","text":"甲"},' +
        '{"key":"e","label":"队伍","text":"' + '字'.repeat(4001) + '"},' +
        '{"key":"' + 'k'.repeat(60) + '","label":"' + '字'.repeat(100) + '","text":"' + '字'.repeat(4000) + '"}]';
      const player = decodePlayer(playerWithDisplay(display));
      expect(player.extraDisplay.length).assertEqual(1);
      expect(player.extraDisplay[0].key.length).assertEqual(60);
      expect(player.extraDisplay[0].label.length).assertEqual(100);
      expect(player.extraDisplay[0].text.length).assertEqual(4000);
    });

    it('keepsTheFirstValidDisplayKeyAndItsServerOrder', 0, () => {
      const player = decodePlayer(playerWithDisplay('[{"key":"team","label":null,"text":"invalid"},' +
        '{"key":"team","label":"队伍","text":"first"},' +
        '{"key":"badge","label":"称号","text":"second"},' +
        '{"key":"team","label":"重复","text":"ignored"},' +
        '{"key":"Team","label":"大写","text":"third"}]'));
      expect(player.extraDisplay.length).assertEqual(3);
      expect(player.extraDisplay[0].key).assertEqual('team');
      expect(player.extraDisplay[0].text).assertEqual('first');
      expect(player.extraDisplay[1].key).assertEqual('badge');
      expect(player.extraDisplay[2].key).assertEqual('Team');
    });

    it('considersOnlyTheFirstHundredRawDisplayItems', 0, () => {
      let display: string = '[';
      for (let i: number = 0; i < 99; i++) {
        display += 'null,';
      }
      display += '{"key":"hundred","label":"第100项","text":"kept"},' +
        '{"key":"overflow","label":"第101项","text":"ignored"}]';
      const player = decodePlayer(playerWithDisplay(display));
      expect(player.extraDisplay.length).assertEqual(1);
      expect(player.extraDisplay[0].key).assertEqual('hundred');
    });
  });
}
