import { describe, expect, it } from '@ohos/hypium';
import { GameplayLevel, GameplayQuestion, GameplaySnapshot } from '../main/ets/business/GameplayModels';
import { ReadCancellation } from '../main/ets/business/ReadCancellation';
import { MockGameRepository } from '../main/ets/data/MockGameRepository';
import { GameplayViewModel } from '../main/ets/features/GameplayViewModel';
import { GameplayDraftStore, GameplayRestoredForm } from '../main/ets/features/gameplay/GameplayDraftStore';
import { AnswerIntent } from '../main/ets/features/gameplay/GameplayTypes';

function snapshot(): GameplaySnapshot {
  const value: GameplaySnapshot = new GameplaySnapshot();
  value.detail.id = 'assignment1';
  value.detail.player = 'playeralice';
  value.detail.status = 'active';
  value.detail.startedAt = new Date().toISOString();
  value.detail.serverTime = value.detail.startedAt;
  value.detail.totalLevels = 2;
  for (const id of ['step0', 'step1']) {
    const level: GameplayLevel = new GameplayLevel();
    level.id = id;
    level.question = new GameplayQuestion();
    level.question.kind = 'text';
    value.levels.push(level);
  }
  value.levels[0].lastAnswer = '旧错答';
  return value;
}

class PollingDraftRepository extends MockGameRepository {
  async gameplay(_id: string, cancellation?: ReadCancellation): Promise<GameplaySnapshot> {
    const value: GameplaySnapshot = snapshot();
    value.detail.title = cancellation === undefined ? '首次读取' : '轮询读取';
    return value;
  }
}

export default function gameplayDraftStoreTests(): void {
  describe('GameplayDraftStore', () => {
    it('keepsRawDraftsAcrossUpdatesAndRestoresTheSelectedQuestion', 0, () => {
      const store: GameplayDraftStore = new GameplayDraftStore();
      const before: GameplaySnapshot = snapshot();
      store.edit(before.detail.id, before.levels[0], ' 第一题草稿 ');
      store.edit(before.detail.id, before.levels[1], '第二题草稿');
      const refreshed: GameplaySnapshot = snapshot();
      store.pruneDrafts(refreshed);
      expect(store.restoreForm(refreshed, 0).answer).assertEqual(' 第一题草稿 ');
      expect(store.restoreForm(refreshed, 1).answer).assertEqual('第二题草稿');
      refreshed.levels[0].completedAt = refreshed.detail.serverTime;
      refreshed.levels[0].lastAnswer = '已确认答案';
      store.pruneDrafts(refreshed);
      expect(store.restoreForm(refreshed, 0).answer).assertEqual('已确认答案');
      refreshed.levels[0].completedAt = '';
      expect(store.restoreForm(refreshed, 0).answer).assertEqual('已确认答案');
      refreshed.levels[1].question = null;
      expect(store.restoreForm(refreshed, 1).activeIndex).assertEqual(0);
    });

    it('keepsClearedHistoryEmptyUntilTheServerValueOrAccountChanges', 0, () => {
      const store: GameplayDraftStore = new GameplayDraftStore();
      const before: GameplaySnapshot = snapshot();
      expect(store.restoreForm(before, 0).answer).assertEqual('旧错答');
      store.edit(before.detail.id, before.levels[0], '');
      store.clearDrafts();
      const refreshed: GameplaySnapshot = snapshot();
      store.pruneDrafts(refreshed);
      expect(store.restoreForm(refreshed, 0).answer).assertEqual('');
      refreshed.levels[0].lastAnswer = '新的尝试';
      expect(store.restoreForm(refreshed, 0).answer).assertEqual('新的尝试');
      store.edit(refreshed.detail.id, refreshed.levels[0], '');
      store.reset();
      expect(store.restoreForm(refreshed, 0).answer).assertEqual('新的尝试');
    });

    it('freezesThePendingAnswerUntilCompletionOrCancellationIsConfirmed', 0, () => {
      const store: GameplayDraftStore = new GameplayDraftStore();
      const value: GameplaySnapshot = snapshot();
      const intent: AnswerIntent = new AnswerIntent(value.detail.id, 'step1', ' 原提交 ', 'request-1', 1, 2);
      store.trackAnswer(intent);
      const restored: GameplayRestoredForm = store.restoreForm(value, 0);
      expect(restored.activeIndex).assertEqual(1);
      expect(restored.answer).assertEqual(' 原提交 ');
      expect(restored.retryAnswer).assertTrue();
      const level: GameplayLevel = value.levels[1];
      value.levels.pop();
      expect(store.restoreForm(value, 0).retryAnswer).assertTrue();
      expect(store.pendingAnswer(value.detail.id)?.requestId).assertEqual('request-1');
      value.levels.push(level);
      level.completedAt = value.detail.serverTime;
      expect(store.restoreForm(value, 0).retryAnswer).assertFalse();
      store.trackAnswer(intent);
      value.detail.status = 'cancelled';
      expect(store.restoreForm(value, 0).retryAnswer).assertFalse();
    });

    it('doesNotPutClearedWrongAnswersBackDuringTheForegroundPoll', 0, async () => {
      const vm: GameplayViewModel = new GameplayViewModel(new PollingDraftRepository(0));
      vm.bindOwner('playeralice');
      await vm.open('assignment1');
      try {
        expect(vm.draftAnswer).assertEqual('旧错答');
        vm.editAnswer('');
        const imageOwner: string = vm.imageOwnerKey();
        vm.setPollingActive(true);
        const deadline: number = Date.now() + 6500;
        while (vm.snapshot?.detail.title !== '轮询读取' && Date.now() < deadline) {
          await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 25); });
        }
        expect(vm.snapshot?.detail.title).assertEqual('轮询读取');
        expect(vm.currentLevel()?.lastAnswer).assertEqual('旧错答');
        expect(vm.draftAnswer).assertEqual('');
        expect(vm.imageOwnerKey()).assertEqual(imageOwner);
      } finally {
        vm.leave();
      }
    });
  });
}
