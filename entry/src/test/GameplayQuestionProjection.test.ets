import { describe, expect, it } from '@ohos/hypium';
import { GameplayCompletionTarget, GameplayLevel, GameplayQuestion, GameplaySnapshot } from
  '../main/ets/business/GameplayModels';
import { decodeGameplay } from '../main/ets/data/GameplayDecoder';
import { UnavailableGameRepository } from '../main/ets/data/UnavailableGameRepository';
import { GameplayComposerView } from '../main/ets/features/GameplayAnswerComposer';
import { GameplayViewModel } from '../main/ets/features/GameplayViewModel';
import { buildGameplayComposerView, buildQuestionNavigationItems, choicePopupStatus, computeSwipeableQuestionIds,
  resolveFinalDestination } from '../main/ets/features/gameplay/GameplayQuestionProjection';
import { GAMEPLAY_CHOICE_JSON, GAMEPLAY_STARTED_JSON } from './fixtures/GameplayFixture';
import { MINIGAME_ACTIVE, MINIGAME_COMPLETED } from './fixtures/MinigameFixture';

function gameplay(body: string, index: number = 0): GameplayViewModel {
  const snapshot: GameplaySnapshot = decodeGameplay(body);
  const play = new GameplayViewModel(new UnavailableGameRepository('测试不发送请求'));
  play.bindOwner(snapshot.detail.player);
  play.snapshot = snapshot;
  play.activeIndex = index;
  play.visible = true;
  play.now = Date.parse(snapshot.detail.serverTime);
  return play;
}

function view(play: GameplayViewModel, interaction: boolean = true, minigameOwner: boolean = true): GameplayComposerView {
  return buildGameplayComposerView(play, play.minigameDock(), interaction, minigameOwner);
}

function level(id: string, readable: boolean): GameplayLevel {
  const item = new GameplayLevel();
  item.id = id;
  item.question = readable ? new GameplayQuestion() : null;
  return item;
}

export default function gameplayQuestionProjectionTests(): void {
  describe('GameplayQuestionProjection', () => {
    it('projectsTextInputCooldownRetryAndPendingStates', 0, () => {
      const play: GameplayViewModel = gameplay(GAMEPLAY_STARTED_JSON);
      play.draftAnswer = '  北极星  ';
      expect(view(play).answer).assertEqual('  北极星  ');
      expect(view(play).placeholder).assertEqual('输入答案');
      expect(view(play).choice).assertFalse();
      expect(view(play).action).assertEqual('submit');
      expect(view(play).editable).assertTrue();
      expect(view(play).actionEnabled).assertTrue();
      expect(view(play, false).actionEnabled).assertFalse();
      const current = play.currentLevel();
      if (current === null) { throw new Error('缺少填空测试题'); }
      current.cooldownUntil = new Date(play.now + 2000).toISOString();
      expect(view(play).editable).assertFalse();
      expect(view(play).actionEnabled).assertFalse();
      play.retryAnswer = true;
      expect(view(play).action).assertEqual('retry');
      expect(view(play).actionEnabled).assertTrue();
      expect(view(play).editable).assertFalse();
      play.submitting = true;
      expect(view(play).submitting).assertTrue();
      expect(view(play).action).assertEqual('submit');
      expect(view(play).actionEnabled).assertFalse();
    });

    it('projectsChoiceAndKeepsTheCompletedAnswerReadOnly', 0, () => {
      const play: GameplayViewModel = gameplay(GAMEPLAY_CHOICE_JSON, 1);
      const current = play.currentLevel();
      play.draftAnswer = 'B';
      expect(view(play).choice).assertTrue();
      expect(view(play).choiceKey).assertEqual('B');
      expect(view(play).choiceLabel).assertEqual('北极星');
      expect(choicePopupStatus(current, play.draftAnswer, play.answerEditable())).assertEqual('已选 B · 点击选项可更换');
      expect(choicePopupStatus(current, '', true)).assertEqual('请选择一个选项');
      expect(choicePopupStatus(current, 'B', false)).assertEqual('当前仅可查看选项');
      if (current === null) { throw new Error('缺少选择测试题'); }
      current.completedAt = '2026-10-27T00:00:02Z';
      current.lastAnswer = 'A';
      expect(view(play).choiceKey).assertEqual('A');
      expect(view(play).editable).assertFalse();
      expect(view(play).action).assertEqual('none');
      expect(choicePopupStatus(current, 'B', false)).assertEqual('已作答 · 仅查看选项');
    });

    it('promptsOnlyForAnEditableChoiceWithoutAValidSelection', 0, () => {
      const current = gameplay(GAMEPLAY_CHOICE_JSON, 1).currentLevel();
      if (!current) { throw new Error('缺少选择测试题'); }
      for (const draft of ['', '失效选项']) {
        expect(choicePopupStatus(current, draft, true, true)).assertEqual('请先选择一个选项');
        expect(choicePopupStatus(current, draft, true, false)).assertEqual('请选择一个选项');
        expect(choicePopupStatus(current, draft, false, true)).assertEqual('当前仅可查看选项');
      }
      expect(choicePopupStatus(current, 'A', true, true)).assertEqual('已选 A · 点击选项可更换');
      current.completedAt = '2026-10-27T00:00:02Z';
      expect(choicePopupStatus(current, '', false, true)).assertEqual('已作答 · 仅查看选项');
    });

    it('projectsLaunchCooldownReplayAndMinigameOwnerGate', 0, () => {
      const play: GameplayViewModel = gameplay(MINIGAME_ACTIVE, 1);
      expect(view(play).buttonOnly).assertTrue();
      expect(view(play).action).assertEqual('launch');
      expect(view(play).actionEnabled).assertTrue();
      expect(view(play, true, false).minigameLaunchEnabled).assertFalse();
      expect(view(play, false).actionEnabled).assertFalse();
      const current = play.currentLevel();
      if (current === null) { throw new Error('缺少小游戏测试题'); }
      current.cooldownUntil = new Date(play.now + 1500).toISOString();
      expect(view(play).actionLabel).assertEqual('2 秒后可挑战');
      expect(view(play).actionEnabled).assertFalse();
      const completed: GameplayViewModel = gameplay(MINIGAME_COMPLETED, 1);
      expect(view(completed).action).assertEqual('replay');
      expect(view(completed).actionEnabled).assertTrue();
    });

    it('projectsNextOnlyForAReadableNextQuestionWithCurrentInteraction', 0, () => {
      const play: GameplayViewModel = gameplay(GAMEPLAY_CHOICE_JSON);
      expect(view(play).completed).assertTrue();
      expect(view(play).action).assertEqual('next');
      expect(view(play).actionEnabled).assertTrue();
      expect(view(play, false).actionEnabled).assertFalse();
      const items = buildQuestionNavigationItems(play, false);
      expect(items[0].completed).assertTrue();
      expect(items[1].enabled).assertFalse();
      play.retryAnswer = true;
      expect(view(play).action).assertEqual('none');
    });

    it('keepsSwiperArrayIdentityWithinTheSameContiguousReadableRange', 0, () => {
      const levels: GameplayLevel[] = [level('a', true), level('b', true), level('c', false),
        level('d', true), level('e', true)];
      const first: string[] = computeSwipeableQuestionIds(levels, 0);
      expect(first.join(',')).assertEqual('a,b');
      expect(computeSwipeableQuestionIds(levels, 1, first) === first).assertTrue();
      expect(computeSwipeableQuestionIds(levels, 2, first).length).assertEqual(0);
      expect(computeSwipeableQuestionIds(levels, 3, first).join(',')).assertEqual('d,e');
      expect(computeSwipeableQuestionIds(levels, -1).length).assertEqual(0);
      levels[2].question = new GameplayQuestion();
      expect(computeSwipeableQuestionIds(levels, 2, first).join(',')).assertEqual('a,b,c,d,e');
    });

    it('resolvesOnlyVisibleFinaleTargetsWithASupportedExit', 0, () => {
      const normalizeLink = (href: string): string => {
        const value: string = href.trim();
        return /^https?:\/\/[^/?#@\s\\]+(?:[/?#]|$)/i.test(value) ? value : '';
      };
      const target = new GameplayCompletionTarget();
      target.kind = 'narrative';
      target.id = 'final-letter';
      expect(resolveFinalDestination('notice', true, '', target, normalizeLink)).assertNull();
      expect(resolveFinalDestination('destination', false, '', target, normalizeLink)).assertNull();
      expect(resolveFinalDestination('destination', true, '场次已撤回', target, normalizeLink)).assertNull();
      expect(resolveFinalDestination('destination', true, '', target, normalizeLink)).assertEqual(target);
      target.kind = 'link';
      target.url = 'https://travels.example/finale';
      expect(resolveFinalDestination('destination', true, '', target, normalizeLink)).assertEqual(target);
      target.url = 'https://user@travels.example/finale';
      expect(resolveFinalDestination('destination', true, '', target, normalizeLink)).assertNull();
      target.url = 'file:///tmp/end';
      expect(resolveFinalDestination('destination', true, '', target, normalizeLink)).assertNull();
    });
  });
}
