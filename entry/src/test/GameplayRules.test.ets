import { describe, expect, it } from '@ohos/hypium';
import { GameplayLevel, GameplayMinigameConfig, GameplayQuestion, GameplaySnapshot } from '../main/ets/business/GameplayModels';
import { GameplayMinigameAccess, GameplayMinigameDockState, gameplayAnswerBlock, gameplayBlockedReason, isGameplayMinigameAllowed,
  isRetryableGameplayError, isTransientGameplayRefreshFailure, projectGameplayMinigameDock,
  validateGameplayAnswer } from '../main/ets/business/GameplayRules';
import { GameFailure } from '../main/ets/business/Models';
import { MINIGAME_ENTRY } from './fixtures/MinigameFixture';

const NOW: number = Date.parse('2026-12-08T00:00:00.000Z');

function activeMinigame(): GameplaySnapshot {
  const snapshot: GameplaySnapshot = new GameplaySnapshot();
  snapshot.detail.status = 'active';
  snapshot.detail.startsAt = '2026-12-07T23:00:00.000Z';
  snapshot.detail.endsAt = '2026-12-08T01:00:00.000Z';
  const level: GameplayLevel = new GameplayLevel();
  const question: GameplayQuestion = new GameplayQuestion();
  const config: GameplayMinigameConfig = new GameplayMinigameConfig();
  config.entryUrl = MINIGAME_ENTRY;
  config.actionLabel = '挑战星轨';
  config.allowReplay = true;
  question.kind = 'minigame';
  question.minigame = config;
  level.question = question;
  snapshot.levels = [level];
  return snapshot;
}

export default function gameplayRulesTests(): void {
  describe('GameplayRules', () => {
    it('blocksCooldownLockAndCancellationInAuthorityOrder', 0, () => {
      const snapshot: GameplaySnapshot = activeMinigame();
      const level: GameplayLevel = snapshot.levels[0];
      level.cooldownUntil = '2026-12-08T00:01:03.001Z';
      expect(gameplayAnswerBlock(snapshot, level, 0, NOW)?.kind).assertEqual('cooldown');
      expect(gameplayBlockedReason(snapshot, level, 0, NOW)).assertEqual('距离再次尝试还有 01:04');
      expect(gameplayBlockedReason(snapshot, level, 0, NOW + 64000)).assertEqual('');
      expect(gameplayAnswerBlock(snapshot, level, 0, NOW + 64000)).assertNull();
      expect(level.cooldownUntil).assertEqual('2026-12-08T00:01:03.001Z');
      level.locked = true;
      expect(gameplayAnswerBlock(snapshot, level, 0, NOW)?.kind).assertEqual('locked');
      expect(gameplayBlockedReason(snapshot, level, 0, NOW)).assertEqual('此题已永久锁定');
      snapshot.detail.status = 'cancelled';
      expect(gameplayBlockedReason(snapshot, level, 0, NOW)).assertEqual('本场冒险已取消。');
    });

    it('honorsBothTimeBoundariesAndValidatesWithoutRewritingTheAnswer', 0, () => {
      const snapshot: GameplaySnapshot = activeMinigame();
      const level: GameplayLevel = snapshot.levels[0];
      expect(gameplayBlockedReason(snapshot, level, 0, Date.parse(snapshot.detail.startsAt) - 1))
        .assertEqual('冒险尚未开始，请耐心等待。');
      expect(gameplayBlockedReason(snapshot, level, 0, Date.parse(snapshot.detail.startsAt))).assertEqual('');
      expect(gameplayBlockedReason(snapshot, level, 0, Date.parse(snapshot.detail.endsAt)))
        .assertEqual('本次冒险已经结束。');
      expect(gameplayAnswerBlock(snapshot, level, 0, Date.parse(snapshot.detail.endsAt))?.kind).assertEqual('info');
      expect(gameplayBlockedReason(snapshot, level, 1, NOW)).assertEqual('请先完成前面的题目。');
      expect(validateGameplayAnswer('  ')).assertEqual('请先输入或选择答案。');
      expect(validateGameplayAnswer(' ' + '星'.repeat(4000) + ' ')).assertEqual('');
      expect(validateGameplayAnswer('星'.repeat(4001))).assertEqual('答案不能超过4000字。');
    });

    it('projectsLaunchCooldownThenPrioritizesNextAndKeepsReplayInTheField', 0, () => {
      const level: GameplayLevel = activeMinigame().levels[0];
      const state: GameplayMinigameDockState = {
        retryAnswer: false, launching: false, launchEnabled: true, nextReadable: false, nextEnabled: false
      };
      expect(projectGameplayMinigameDock(level, NOW, state)?.action).assertEqual('launch');
      expect(projectGameplayMinigameDock(level, NOW, state)?.actionLabel).assertEqual('挑战星轨');
      level.cooldownUntil = '2026-12-08T00:00:02.001Z';
      state.launchEnabled = false;
      expect(projectGameplayMinigameDock(level, NOW, state)?.actionLabel).assertEqual('3 秒后可挑战');
      state.launching = true;
      expect(projectGameplayMinigameDock(level, NOW, state)?.actionLabel).assertEqual('正在启动…');
      state.launching = false;
      level.completedAt = '2026-12-08T00:00:00.000Z';
      expect(projectGameplayMinigameDock(level, NOW, state)?.action).assertEqual('replay');
      state.nextReadable = true;
      expect(projectGameplayMinigameDock(level, NOW, state)?.action).assertEqual('next');
      expect(projectGameplayMinigameDock(level, NOW, state)?.replayInField).assertTrue();
      expect(projectGameplayMinigameDock(level, NOW, state)?.nextEnabled).assertFalse();
      state.nextEnabled = true;
      expect(projectGameplayMinigameDock(level, NOW, state)?.nextEnabled).assertTrue();
      state.retryAnswer = true;
      expect(projectGameplayMinigameDock(level, NOW, state)?.action).assertEqual('retry');
    });

    it('gatesMinigamePlayAndReplayWithTheCurrentSceneAndGrant', 0, () => {
      const snapshot: GameplaySnapshot = activeMinigame();
      const level: GameplayLevel = snapshot.levels[0];
      const access: GameplayMinigameAccess = { sceneReady: true, answerAllowed: true, replayReady: true };
      expect(isGameplayMinigameAllowed(snapshot.detail, level, 'play', NOW, access)).assertTrue();
      expect(isGameplayMinigameAllowed(snapshot.detail, level, 'replay', NOW, access)).assertFalse();
      access.answerAllowed = false;
      expect(isGameplayMinigameAllowed(snapshot.detail, level, 'play', NOW, access)).assertFalse();
      level.completedAt = '2026-12-08T00:00:00.000Z';
      expect(isGameplayMinigameAllowed(snapshot.detail, level, 'replay', NOW, access)).assertTrue();
      expect(isGameplayMinigameAllowed(snapshot.detail, level, 'replay', Date.parse(snapshot.detail.endsAt), access))
        .assertFalse();
      level.locked = true;
      expect(isGameplayMinigameAllowed(snapshot.detail, level, 'replay', NOW, access)).assertFalse();
      level.locked = false;
      snapshot.detail.status = 'cancelled';
      expect(isGameplayMinigameAllowed(snapshot.detail, level, 'replay', NOW, access)).assertFalse();
      snapshot.detail.status = 'active';
      const config: GameplayMinigameConfig | null = level.question?.minigame ?? null;
      if (config === null) { throw new Error('测试小游戏配置缺失'); }
      config.entryUrl = MINIGAME_ENTRY + '?alternate';
      expect(isGameplayMinigameAllowed(snapshot.detail, level, 'replay', NOW, access)).assertFalse();
    });

    it('distinguishesRetryableWritesFromTransientReadsAndTerminalFailures', 0, () => {
      const network: GameFailure = new GameFailure('NETWORK_ERROR', '断网');
      const contract: GameFailure = new GameFailure('CONTRACT_ERROR', '回执无法确认', 503);
      const tls: GameFailure = new GameFailure('TLS_ERROR', '连接校验失败');
      expect(isRetryableGameplayError(network)).assertTrue();
      expect(isTransientGameplayRefreshFailure(network)).assertTrue();
      expect(isRetryableGameplayError(contract)).assertTrue();
      expect(isTransientGameplayRefreshFailure(contract)).assertFalse();
      expect(isRetryableGameplayError(tls)).assertFalse();
      expect(isTransientGameplayRefreshFailure(tls)).assertTrue();
      for (const status of [408, 429, 503]) {
        const error: GameFailure = new GameFailure('REQUEST_FAILED', '暂时不可用', status);
        expect(isRetryableGameplayError(error)).assertTrue();
        expect(isTransientGameplayRefreshFailure(error)).assertTrue();
      }
      for (const status of [401, 403, 404, 409, 410]) {
        const error: GameFailure = new GameFailure('REQUEST_FAILED', '已拒绝', status);
        expect(isRetryableGameplayError(error)).assertFalse();
        expect(isTransientGameplayRefreshFailure(error)).assertFalse();
      }
      expect(isTransientGameplayRefreshFailure(new GameFailure('SESSION_OFFLINE', '已下线', 503))).assertFalse();
    });
  });
}
