import { describe, expect, it } from '@ohos/hypium';
import { GameplayLevel, GameplayMinigameSubmissionMeta, GameplayQuestion } from '../main/ets/business/GameplayModels';
import { gameplayQuestionEdge, isCompletedMinigame } from '../main/ets/features/gameplay/GameplayQuestionProjection';
import { minigameMetricsSideBySide, minigameRecordMotionEnabled,
  projectMinigameRecord } from '../main/ets/features/gameplay/MinigameRecordProjection';

export default function minigameRecordProjectionTests(): void {
  describe('MinigameRecordProjection', () => {
    it('projectsSummaryScoreAndDurationInReadingOrder', 0, () => {
      const meta = new GameplayMinigameSubmissionMeta();
      meta.summary = ' 全 5 关 · 15 星 ';
      meta.score = 500;
      meta.durationMs = 42340;
      const view = projectMinigameRecord(meta);
      expect(view.title).assertEqual('全 5 关 · 15 星');
      expect(view.showStatus).assertTrue();
      expect(view.score).assertEqual('500');
      expect(view.duration).assertEqual('42.3');
      expect(minigameMetricsSideBySide(view, 240)).assertTrue();
      expect(minigameMetricsSideBySide(view, 239.9)).assertFalse();
    });

    it('keepsAnOnlyMetricFullWidthIncludingZeroScoreAndZeroMilliseconds', 0, () => {
      const meta = new GameplayMinigameSubmissionMeta();
      meta.summary = '星轨已点亮';
      meta.score = 0;
      const scoreOnly = projectMinigameRecord(meta);
      expect(scoreOnly.title).assertEqual('星轨已点亮');
      expect(scoreOnly.score).assertEqual('0');
      expect(scoreOnly.duration).assertNull();
      expect(minigameMetricsSideBySide(scoreOnly, 300)).assertFalse();
      meta.summary = ' \t\n ';
      meta.score = null;
      meta.durationMs = 0;
      const durationOnly = projectMinigameRecord(meta);
      expect(durationOnly.title).assertEqual('已通关');
      expect(durationOnly.showStatus).assertFalse();
      expect(durationOnly.score).assertNull();
      expect(durationOnly.duration).assertEqual('0');
      expect(minigameMetricsSideBySide(durationOnly, 300)).assertFalse();
    });

    it('projectsLegacyCompletionWithoutExtraStatusOrMetrics', 0, () => {
      const view = projectMinigameRecord(null);
      expect(view.title).assertEqual('已通关');
      expect(view.showStatus).assertFalse();
      expect(view.score).assertNull();
      expect(view.duration).assertNull();
    });

    it('usesTheCompletionEdgeOnlyForCompletedMinigamesAndGivesSealsPriority', 0, () => {
      const level = new GameplayLevel();
      const question = new GameplayQuestion();
      level.question = question;
      question.kind = 'minigame';
      expect(isCompletedMinigame(level)).assertFalse();
      expect(gameplayQuestionEdge(level, null)).assertNull();
      level.completedAt = '2026-12-14T09:00:00Z';
      expect(isCompletedMinigame(level)).assertTrue();
      expect(gameplayQuestionEdge(level, null)).assertEqual('minigame-completed');
      expect(gameplayQuestionEdge(level, 'cooldown')).assertEqual('cooldown');
      expect(gameplayQuestionEdge(level, 'locked')).assertEqual('locked');
      question.kind = 'text';
      expect(gameplayQuestionEdge(level, null)).assertNull();
      question.kind = 'choice';
      expect(gameplayQuestionEdge(level, null)).assertNull();
    });

    it('animatesOnlyWhenAllowedVisibleAndNotReduced', 0, () => {
      expect(minigameRecordMotionEnabled(true, false, true)).assertTrue();
      expect(minigameRecordMotionEnabled(false, false, true)).assertFalse();
      expect(minigameRecordMotionEnabled(true, true, true)).assertFalse();
      expect(minigameRecordMotionEnabled(true, false, false)).assertFalse();
    });
  });
}
