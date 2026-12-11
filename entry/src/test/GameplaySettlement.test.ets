import { describe, expect, it } from '@ohos/hypium';
import { GameplayAnswerResult, GameplayClue, GameplayCompletionTarget, GameplayEffect, GameplayLevel,
  GameplaySnapshot } from '../main/ets/business/GameplayModels';
import { GameplayAnswerSettlement, currentGameplayFinaleTarget, deriveGameplaySettlement,
  detectGameplayRankUp } from '../main/ets/business/GameplaySettlement';
import { decodeGameplay } from '../main/ets/data/GameplayDecoder';
import { GAMEPLAY_CHOICE_JSON, GAMEPLAY_STARTED_JSON } from './fixtures/GameplayFixture';

function receipt(result: string, status: string): GameplayAnswerResult {
  const value: GameplayAnswerResult = new GameplayAnswerResult();
  value.result = result;
  value.assignment.detail.status = status;
  value.assignment.detail.totalLevels = 2;
  const level: GameplayLevel = new GameplayLevel();
  level.id = 'step1';
  if (result === 'correct') { level.completedAt = '2026-12-08T00:00:00Z'; }
  value.assignment.levels = [level];
  value.player.level.order = 3;
  value.player.level.name = '远航见习者';
  return value;
}

function grant(answer: GameplayAnswerResult, id: string, trigger: string, autoPlay: boolean): GameplayClue {
  const clue: GameplayClue = new GameplayClue();
  clue.id = id;
  clue.trigger = trigger;
  clue.kind = 'text';
  clue.sessionLevel = trigger === 'session_completed' ? '' : 'step1';
  answer.assignment.clues.push(clue);
  const effect: GameplayEffect = new GameplayEffect();
  effect.clueId = id;
  effect.autoPlay = autoPlay;
  answer.effects.push(effect);
  answer.effectsProvided = true;
  return clue;
}

export default function gameplaySettlementTests(): void {
  describe('GameplaySettlement', () => {
    it('detectsOnlyAConfirmedPromotionWithAnEarlierRank', 0, () => {
      const answer: GameplayAnswerResult = receipt('correct', 'active');
      const level: GameplayLevel = answer.assignment.levels[0];
      expect(detectGameplayRankUp(answer, level, 2)?.order).assertEqual(3);
      expect(detectGameplayRankUp(answer, level, 2)?.name).assertEqual('远航见习者');
      expect(detectGameplayRankUp(answer, level, 3)).assertNull();
      expect(detectGameplayRankUp(answer, level, -1)).assertNull();
      answer.player.level.name = ' ';
      expect(detectGameplayRankUp(answer, level, 2)).assertNull();
      answer.player.level.name = '远航见习者';
      level.completedAt = '';
      expect(detectGameplayRankUp(answer, level, 2)).assertNull();
    });

    it('derivesIncorrectJudgmentFromTheReturnedPenaltyAndCorrectFromCompletion', 0, () => {
      const answer: GameplayAnswerResult = receipt('incorrect', 'active');
      const level: GameplayLevel = answer.assignment.levels[0];
      let settlement: GameplayAnswerSettlement = deriveGameplaySettlement(answer, level.id, null, 2);
      expect(settlement.danger).assertTrue();
      expect(settlement.message).assertEqual('可以继续尝试。');
      expect(settlement.presentation).assertNull();
      expect(settlement.judgment?.correct).assertFalse();
      level.cooldownUntil = '2026-12-08T00:00:03Z';
      expect(deriveGameplaySettlement(answer, level.id, null, 2).message).assertContain('惩罚倒计时');
      level.locked = true;
      settlement = deriveGameplaySettlement(answer, level.id, null, 2);
      expect(settlement.judgment?.message).assertContain('永久锁定');
      expect(settlement.judgment?.levelId).assertEqual(level.id);
      settlement = deriveGameplaySettlement(receipt('correct', 'active'), level.id, null, 2);
      expect(settlement.danger).assertFalse();
      expect(settlement.judgment?.correct).assertTrue();
      expect(settlement.message).assertEqual('回答正确，当前题目已完成。');
      expect(settlement.presentation?.kind).assertEqual('regular');
      settlement = deriveGameplaySettlement(receipt('correct', 'completed'), level.id, null, 2);
      expect(settlement.message).assertEqual('全部题目已经完成。');
    });

    it('routesFinaleAndAutomaticCluesBeforeCombinationsAndRechecksTheDestination', 0, () => {
      const answer: GameplayAnswerResult = receipt('correct', 'completed');
      const automatic: GameplayClue = grant(answer, 'automatic', 'level_completed', true);
      const combination: GameplayClue = grant(answer, 'combined', 'session_completed', false);
      const target: GameplayCompletionTarget = new GameplayCompletionTarget();
      target.kind = 'narrative';
      target.id = 'letter';
      answer.assignment.completionTarget = target;
      answer.assignment.presentation.completionStyle = 'finale';
      const finale: GameplayAnswerSettlement = deriveGameplaySettlement(answer, 'step1', null, 2);
      expect(finale.presentation?.kind).assertEqual('finale');
      expect(finale.presentation?.automaticClues[0] === automatic).assertTrue();
      expect(finale.presentation?.completionClues?.[0] === combination).assertTrue();
      expect(finale.presentation?.finaleTarget === target).assertTrue();
      expect(currentGameplayFinaleTarget(answer.assignment, target) === target).assertTrue();
      answer.assignment.completionTarget = null;
      expect(currentGameplayFinaleTarget(answer.assignment, target)).assertNull();
      answer.assignment.presentation.completionStyle = 'normal';
      expect(deriveGameplaySettlement(answer, 'step1', null, 2).presentation?.kind).assertEqual('automatic');
      answer.effects.shift();
      expect(deriveGameplaySettlement(answer, 'step1', null, 2).presentation?.kind).assertEqual('completion');
      const previous: GameplaySnapshot = new GameplaySnapshot();
      previous.detail.status = 'completed';
      expect(deriveGameplaySettlement(answer, 'step1', previous, 2).presentation?.kind).assertEqual('regular');
    });

    it('projectsAutoNextOnlyFromAForwardReadableLevelInTheSettledReceipt', 0, () => {
      const previous: GameplaySnapshot = decodeGameplay(GAMEPLAY_STARTED_JSON);
      const answer: GameplayAnswerResult = receipt('correct', 'active');
      answer.assignment = decodeGameplay(GAMEPLAY_CHOICE_JSON);
      const answered: GameplayLevel = answer.assignment.levels[0];
      expect(previous.levels[0].autoNext).assertFalse();
      answered.autoNext = true;
      expect(deriveGameplaySettlement(answer, answered.id, previous, 2).presentation?.autoNextIndex).assertEqual(1);
      previous.levels[0].autoNext = true;
      answered.autoNext = false;
      expect(deriveGameplaySettlement(answer, answered.id, previous, 2).presentation?.autoNextIndex).assertEqual(-1);
      answered.autoNext = true;
      answer.assignment.detail.currentIndex = 0;
      expect(deriveGameplaySettlement(answer, answered.id, previous, 2).presentation?.autoNextIndex).assertEqual(-1);
      answer.assignment.detail.currentIndex = 1;
      answer.assignment.levels[1].question = null;
      expect(deriveGameplaySettlement(answer, answered.id, previous, 2).presentation?.autoNextIndex).assertEqual(-1);
    });

    it('doesNotDeriveJudgmentOrEffectsFromWithdrawnOrAlreadyCompletedReceipts', 0, () => {
      const cancelled: GameplayAnswerSettlement = deriveGameplaySettlement(receipt('correct', 'cancelled'), 'step1', null, 2);
      expect(cancelled.message).assertContain('已取消');
      expect(cancelled.judgment).assertNull();
      expect(cancelled.presentation).assertNull();
      const duplicate: GameplayAnswerSettlement =
        deriveGameplaySettlement(receipt('already_completed', 'completed'), 'step1', null, 2);
      expect(duplicate.message).assertEqual('');
      expect(duplicate.judgment).assertNull();
      expect(duplicate.presentation).assertNull();
    });
  });
}
