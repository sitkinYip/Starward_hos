import { describe, expect, it } from '@ohos/hypium';
import { GameplayAnswerResult } from '../main/ets/business/GameplayModels';
import { GameFailure } from '../main/ets/business/Models';
import { decodeAssignment } from '../main/ets/data/DtoDecoder';
import { decodeGameplay, decodeGameplayAnswer } from '../main/ets/data/GameplayDecoder';
import { JsonReader } from '../main/ets/data/JsonReader';
import { decodeMailboxArchive } from '../main/ets/data/MailboxDecoder';
import { decodeNarrative } from '../main/ets/data/NarrativeDecoder';
import { decodeJourneyPushSubscription } from '../main/ets/data/PushSubscriptionDecoder';
import { GAMEPLAY_PLAYER_JSON, GAMEPLAY_STARTED_JSON, gameplayAnswerFixture } from './fixtures/GameplayFixture';
import { MINIGAME_ACTIVE } from './fixtures/MinigameFixture';

function readerFailure(): GameFailure { return new GameFailure('FIXTURE_DTO', '测试数据不兼容。', 422); }

function rejected(action: () => void): GameFailure {
  try {
    action();
  } catch (error) {
    if (error instanceof GameFailure) { return error; }
    throw error as Error;
  }
  throw new Error('预期拒绝无效输入。');
}

export default function jsonReaderTests(): void {
  describe('JsonReader', () => {
    const reader: JsonReader = new JsonReader(readerFailure);

    it('acceptsOnlyRecordsAndEnforcesArrayBounds', 0, () => {
      expect(reader.parse('{"value":1}')['value']).assertEqual(1);
      expect(rejected(() => reader.parse('{')).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.parse('null')).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.parse('[]')).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.record('text')).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.array(reader.parse('{}'))).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.array([], 2, 1)).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.array([1, 2], 1)).code).assertEqual('FIXTURE_DTO');
      expect(reader.array([1, 2], 2, 2).length).assertEqual(2);
    });

    it('enforcesIntegerBoundsAndPreservesTheLegacyFiniteIntegerPolicy', 0, () => {
      for (const value of [-1, 1.5, NaN, Infinity, Number.MAX_SAFE_INTEGER + 1]) {
        expect(rejected(() => reader.integer(value)).code).assertEqual('FIXTURE_DTO');
      }
      expect(rejected(() => reader.integer('1')).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.integer(0, 3, 1)).code).assertEqual('FIXTURE_DTO');
      expect(reader.integer(3, 3, 1)).assertEqual(3);
      expect(reader.integer(Number.MAX_SAFE_INTEGER)).assertEqual(Number.MAX_SAFE_INTEGER);
      const legacy: JsonReader = new JsonReader(readerFailure, Infinity);
      expect(legacy.integer(Number.MAX_SAFE_INTEGER + 1)).assertEqual(Number.MAX_SAFE_INTEGER + 1);
      expect(rejected(() => legacy.integer(Infinity)).code).assertEqual('FIXTURE_DTO');
    });

    it('distinguishesMissingEmptyBlankAndNullText', 0, () => {
      expect(reader.text('')).assertEqual('');
      expect(reader.text(' ', true)).assertEqual(' ');
      expect(reader.optionalText(undefined) === undefined).assertTrue();
      expect(reader.optionalText('')).assertEqual('');
      expect(rejected(() => reader.text('', true)).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.text('abc', false, 2)).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.optionalText(null)).code).assertEqual('FIXTURE_DTO');
    });

    it('keepsFalseAndOnlyAllowsAnOmittedOptionalBoolean', 0, () => {
      expect(reader.bool(false)).assertFalse();
      expect(reader.optionalBool(false)).assertFalse();
      expect(reader.optionalBool(undefined) === undefined).assertTrue();
      expect(rejected(() => reader.optionalBool(null)).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.bool(0)).code).assertEqual('FIXTURE_DTO');
    });

    it('checksDatesEnumsAndAllElementsOfStringArrays', 0, () => {
      const timestamp: string = '2026-12-08T08:30:00.000Z';
      expect(reader.date(timestamp, true)).assertEqual(timestamp);
      expect(reader.date('')).assertEqual('');
      expect(rejected(() => reader.date('', true)).code).assertEqual('FIXTURE_DTO');
      expect(rejected(() => reader.date('invalid-date')).code).assertEqual('FIXTURE_DTO');
      expect(reader.oneOf('active', ['ready', 'active'])).assertEqual('active');
      expect(rejected(() => reader.oneOf('Active', ['active'])).code).assertEqual('FIXTURE_DTO');
      expect(reader.stringArray(['a', '', 'a']).join('|')).assertEqual('a||a');
      const mixed: Object[] = ['a', 1];
      expect(rejected(() => reader.stringArray(mixed)).code).assertEqual('FIXTURE_DTO');
    });

    it('usesTheCallerErrorFactoryWithItsStatusAndMessage', 0, () => {
      const failure: GameFailure = rejected(() => reader.array(false));
      expect(failure.code).assertEqual('FIXTURE_DTO');
      expect(failure.status).assertEqual(422);
      expect(failure.message).assertEqual('测试数据不兼容。');
    });

    it('preservesTheDecoderMessagesAtEachContractBoundary', 0, () => {
      const assignment: GameFailure = rejected(() => decodeAssignment('[]'));
      expect(assignment.code).assertEqual('CONTRACT_ERROR');
      expect(assignment.message).assertEqual('服务返回了不兼容的数据，请更新应用或联系管理员。');
      expect(rejected(() => decodeGameplay('[]')).message).assertEqual(assignment.message);
      expect(rejected(() => decodeGameplayAnswer('[]')).message)
        .assertEqual('服务返回了不兼容的冒险数据，请重试或联系管理员。');
      expect(rejected(() => decodeNarrative('[]')).message)
        .assertEqual('服务返回了不兼容的剧情内容，请重试或联系管理员。');
      expect(rejected(() => decodeMailboxArchive('[]', 'star_letters')).message)
        .assertEqual('服务返回了不兼容的归档数据，请重试或联系管理员。');
      expect(rejected(() => decodeJourneyPushSubscription('[]')).message)
        .assertEqual('通知订阅数据暂时无法确认，请重试。');
    });

    it('preservesNestedAssignmentAndPlayerValidationInAnswerReceipts', 0, () => {
      const assignmentMessage: string = '服务返回了不兼容的数据，请更新应用或联系管理员。';
      const gameplayMessage: string = '服务返回了不兼容的冒险数据，请重试或联系管理员。';
      expect(rejected(() => decodeGameplayAnswer(gameplayAnswerFixture('correct', GAMEPLAY_STARTED_JSON, '{}')))
        .message).assertEqual(assignmentMessage);
      expect(rejected(() => decodeGameplayAnswer(gameplayAnswerFixture('correct', '{}', GAMEPLAY_PLAYER_JSON)))
        .message).assertEqual(assignmentMessage);
      expect(rejected(() => decodeGameplayAnswer(gameplayAnswerFixture('correct', '[]', GAMEPLAY_PLAYER_JSON)))
        .message).assertEqual(gameplayMessage);
    });

    it('preservesLegacyNestedNumberNormalizationWithoutSerializingTheRecords', 0, () => {
      const assignment: string = MINIGAME_ACTIVE.replace('"stars":[1,2]', '"stars":[1e309,-0]');
      const player: string = GAMEPLAY_PLAYER_JSON.replace('"totalXp":0', '"totalXp":-0');
      const result: GameplayAnswerResult = decodeGameplayAnswer(gameplayAnswerFixture('correct', assignment, player));
      expect(result.assignment.levels[1].question?.minigame?.gameConfigJson).assertEqual('{"stars":[null,0],"mode":"练习"}');
      expect(1 / result.player.totalXp).assertEqual(Infinity);
    });
  });
}
