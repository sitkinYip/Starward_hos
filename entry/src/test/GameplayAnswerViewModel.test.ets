import { describe, expect, it } from '@ohos/hypium';
import { GameplayAnswerResult, GameplayClue, GameplayCompletionTarget, GameplayEffect,
  GameplaySnapshot } from '../main/ets/business/GameplayModels';
import { GameFailure, Player } from '../main/ets/business/Models';
import { decodeGameplay } from '../main/ets/data/GameplayDecoder';
import { decodePlayer } from '../main/ets/data/DtoDecoder';
import { MockGameRepository } from '../main/ets/data/MockGameRepository';
import { GameplayAnswerBurst, GameplayRankUp, GameplayViewModel } from '../main/ets/features/GameplayViewModel';
import { GameplayAnswerToastClock, GameplayAnswerToastState } from '../main/ets/features/gameplay/GameplayAnswerToastState';
import { questionBlockNotice, questionSeal } from '../main/ets/features/gameplay/GameplayQuestionProjection';
import { GAMEPLAY_CHOICE_JSON, GAMEPLAY_STARTED_JSON } from './fixtures/GameplayFixture';
import { WEB_PLAYER_JSON } from './fixtures/WebFixture';

function textSnapshot(): GameplaySnapshot {
  const value: GameplaySnapshot = decodeGameplay(GAMEPLAY_STARTED_JSON);
  value.detail.serverTime = new Date().toISOString();
  return value;
}

function choiceSnapshot(): GameplaySnapshot {
  const value: GameplaySnapshot = decodeGameplay(GAMEPLAY_CHOICE_JSON);
  value.detail.serverTime = new Date().toISOString();
  value.levels[0].lastAnswer = '星辰大海';
  return value;
}

function completedSnapshot(): GameplaySnapshot {
  const value: GameplaySnapshot = choiceSnapshot();
  value.detail.status = 'completed';
  value.detail.completedLevels = 2;
  value.detail.completedAt = value.detail.serverTime;
  value.levels[1].completedAt = value.detail.serverTime;
  value.levels[1].lastAnswer = 'B';
  return value;
}

function answerResult(result: string, assignment: GameplaySnapshot, totalXp: number = 50): GameplayAnswerResult {
  const value: GameplayAnswerResult = new GameplayAnswerResult();
  value.result = result;
  value.assignment = assignment;
  value.player = decodePlayer(WEB_PLAYER_JSON.replace('"mustChangePassword":true', '"mustChangePassword":false'));
  value.player.totalXp = totalXp;
  value.xpDelta = result === 'correct' ? 50 : 0;
  return value;
}

function withRank(result: GameplayAnswerResult, order: number = 2): GameplayAnswerResult {
  result.player.level.id = `rank${order}`;
  result.player.level.order = order;
  result.player.level.name = '远航见习者';
  return result;
}

function clueResult(kinds: string[], autoNext: boolean = true,
  settled: GameplaySnapshot = choiceSnapshot()): GameplayAnswerResult {
  const level = settled.detail.status === 'completed' ? settled.levels[settled.levels.length - 1] : settled.levels[0];
  level.autoNext = autoNext;
  const result: GameplayAnswerResult = answerResult('correct', settled);
  result.effectsProvided = true;
  for (let index: number = 0; index < kinds.length; index++) {
    const kind: string = kinds[index];
    const clue: GameplayClue = new GameplayClue();
    clue.id = `${kind}-${index}`;
    clue.kind = kind;
    clue.position = index;
    if (kind === 'video') { clue.content.url = 'https://media.example/clue.mp4'; }
    if (kind === 'image') { clue.content.imageUrls = ['https://media.example/clue.png']; }
    clue.sessionLevel = level.id;
    const effect: GameplayEffect = new GameplayEffect();
    effect.clueId = clue.id;
    effect.autoPlay = true;
    settled.clues.push(clue);
    result.effects.push(effect);
  }
  return result;
}

function finalClueResult(): GameplayAnswerResult {
  const result: GameplayAnswerResult = clueResult(['text', 'video', 'image'], false, completedSnapshot());
  const combination: GameplayClue = new GameplayClue();
  combination.id = 'final-combination';
  combination.kind = 'text';
  combination.trigger = 'session_completed';
  result.assignment.clues.push(combination);
  const effect: GameplayEffect = new GameplayEffect();
  effect.clueId = combination.id;
  effect.autoPlay = false;
  result.effects.push(effect);
  return result;
}

class AnswerCall {
  id: string;
  level: string;
  rawAnswer: string;
  requestId: string;
  task: Promise<GameplayAnswerResult>;
  private resolve: (value: GameplayAnswerResult) => void = () => {};
  private reject: (failure: GameFailure) => void = () => {};

  constructor(id: string, level: string, rawAnswer: string, requestId: string) {
    this.id = id;
    this.level = level;
    this.rawAnswer = rawAnswer;
    this.requestId = requestId;
    this.task = new Promise<GameplayAnswerResult>((resolve: (value: GameplayAnswerResult) => void,
      reject: (failure: GameFailure) => void) => { this.resolve = resolve; this.reject = reject; });
  }

  succeed(value: GameplayAnswerResult): void { this.resolve(value); }
  fail(failure: GameFailure): void { this.reject(failure); }
}

class AnswerRepository extends MockGameRepository {
  server: GameplaySnapshot = textSnapshot();
  answers: AnswerCall[] = [];
  reads: number = 0;
  readFailure: GameFailure | null = null;

  constructor() { super(0); }

  async gameplay(id: string): Promise<GameplaySnapshot> {
    this.reads++;
    if (this.readFailure !== null) { throw this.readFailure; }
    return this.server;
  }

  async answerAssignment(id: string, level: string, rawAnswer: string, requestId: string): Promise<GameplayAnswerResult> {
    const call: AnswerCall = new AnswerCall(id, level, rawAnswer, requestId);
    this.answers.push(call);
    return call.task;
  }
}

function viewModel(repository: AnswerRepository, playerAccepted: (player: Player) => void = () => {},
  currentPlayer: () => Player | null = () => null): GameplayViewModel {
  let sequence: number = 0;
  const value: GameplayViewModel = new GameplayViewModel(repository, () => {}, () => {},
    () => `answer-${++sequence}`, playerAccepted, currentPlayer);
  value.bindOwner('playeralice');
  return value;
}

function viewModelWithRank(repository: AnswerRepository): GameplayViewModel {
  let player: Player = decodePlayer(WEB_PLAYER_JSON);
  return viewModel(repository, (updated: Player) => { player = updated; }, () => player);
}

async function submitClueAnswer(vm: GameplayViewModel, repository: AnswerRepository,
  result: GameplayAnswerResult, answer: string = '星辰大海'): Promise<void> {
  await vm.open('assignment1');
  vm.editAnswer(answer);
  const pending: Promise<void> = vm.submitAnswer();
  repository.answers[0].succeed(result);
  await pending;
}

function waitForClueBurst(): Promise<void> {
  return new Promise<void>((resolve: () => void) => { setTimeout(resolve, 1850); });
}

class AnswerToastClockFixture {
  now: number = 100;
  deadline: number = 0;
  callback: (() => void) | null = null;
  private handle: number = 0;
  readonly clock: GameplayAnswerToastClock = {
    now: () => this.now,
    schedule: (callback: () => void, duration: number) => {
      this.callback = callback;
      this.deadline = this.now + duration;
      return ++this.handle;
    },
    cancel: (timer: number) => {
      if (timer === this.handle) { this.callback = null; }
    }
  };

  advance(duration: number): void {
    this.now += duration;
    if (this.now >= this.deadline) { this.callback?.(); }
  }
}

export default function gameplayAnswerViewModelTests(): void {
  describe('GameplayAnswerViewModel', () => {
    it('emptyInputDoesNotWriteAndPendingUsesRawAnswerWithSingleFlight', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      vm.editAnswer('   ');
      await vm.submitAnswer();
      expect(repository.answers.length).assertEqual(0);
      expect(vm.answerToast.current?.message).assertEqual('请先输入或选择答案。');
      expect(vm.answerToast.current?.duration).assertEqual(3000);
      expect(vm.answerJudgment).assertNull();
      vm.editAnswer(' 星辰大海 ');
      const pending: Promise<void> = vm.submitAnswer();
      expect(vm.answerToast.current).assertNull();
      await vm.submitAnswer();
      vm.editAnswer('被禁止的编辑');
      vm.moveTo(1);
      await vm.reload();
      await vm.refresh();
      expect(repository.answers.length).assertEqual(1);
      expect(repository.answers[0].level).assertEqual('step0');
      expect(repository.answers[0].rawAnswer).assertEqual(' 星辰大海 ');
      expect(vm.draftAnswer).assertEqual(' 星辰大海 ');
      expect(vm.submitting).assertTrue();
      expect(repository.reads).assertEqual(1);
      repository.answers[0].succeed(answerResult('correct', choiceSnapshot()));
      await pending;
      expect(vm.answerJudgment?.correct).assertTrue();
      vm.leave();
    });

    it('expiresValidationAndRejectionAtTheirOwnDeadlines', 0, () => {
      const time = new AnswerToastClockFixture();
      const toast = new GameplayAnswerToastState(time.clock);
      toast.show('请先输入或选择答案。', 'validation');
      expect(toast.current?.expiresAt).assertEqual(3100);
      time.advance(2999);
      expect(toast.current?.message).assertEqual('请先输入或选择答案。');
      time.advance(1);
      expect(toast.current).assertNull();
      toast.show('拒收', 'rejection');
      expect(toast.current?.expiresAt).assertEqual(7300);
      time.advance(4199);
      expect(toast.current?.message).assertEqual('拒收');
      time.advance(1);
      expect(toast.current).assertNull();
    });

    it('replacingAndDismissingToastRetiresOldTimersAndClickActions', 0, () => {
      const time = new AnswerToastClockFixture();
      const toast = new GameplayAnswerToastState(time.clock);
      toast.show('第一次', 'validation');
      const firstId: number = toast.current?.id ?? 0;
      const lateExpiration = time.callback;
      toast.show('第二次', 'validation');
      toast.dismiss(firstId);
      lateExpiration?.();
      expect(toast.current?.message).assertEqual('第二次');
      toast.dismiss(toast.current?.id ?? 0);
      expect(toast.current).assertNull();
      expect(time.callback).assertNull();
    });

    it('showsOneToastForMissingChoiceAndServerRejectionThenClearsOnQuestionChange', 0, async () => {
      const repository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm = viewModel(repository);
      await vm.open('assignment1');
      await vm.submitAnswer();
      expect(repository.answers.length).assertEqual(0);
      expect(vm.answerToast.current?.duration).assertEqual(3000);
      vm.editAnswer('B');
      const pending: Promise<void> = vm.submitAnswer();
      expect(vm.answerToast.current).assertNull();
      repository.answers[0].fail(new GameFailure('ANSWER_REJECTED', '观测台暂未接收报码。', 422));
      await pending;
      expect(vm.answerToast.current?.message).assertEqual('观测台暂未接收报码。');
      expect(vm.answerToast.current?.duration).assertEqual(4200);
      expect(vm.draftAnswer).assertEqual('B');
      expect(vm.feedback).assertEqual('');
      expect(vm.answerJudgment).assertNull();
      expect(vm.retryAnswer).assertFalse();
      vm.moveTo(0);
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.answerToast.current).assertNull();
      vm.leave();
    });

    it('clearsToastOnLeaveAndOwnerChangeAndIgnoresLateRejections', 0, async () => {
      const repository = new AnswerRepository();
      const vm = viewModel(repository);
      await vm.open('assignment1');
      await vm.submitAnswer();
      vm.leave();
      expect(vm.answerToast.current).assertNull();
      await vm.open('assignment1');
      await vm.submitAnswer();
      vm.bindOwner('playerbob');
      expect(vm.answerToast.current).assertNull();
      vm.bindOwner('playeralice');
      await vm.open('assignment1');
      vm.editAnswer('待拒收答案');
      const previous: Promise<void> = vm.submitAnswer();
      vm.bindOwner('playerbob');
      repository.answers[0].fail(new GameFailure('ANSWER_REJECTED', '旧账号拒收文案', 422));
      await previous;
      expect(vm.answerToast.current).assertNull();
      expect(vm.snapshot).assertNull();
    });

    it('incorrect200AcceptsOnlyReturnedProgressAndAllowsANewAnswerIdentity', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      let player: Player = decodePlayer(WEB_PLAYER_JSON);
      const vm: GameplayViewModel = viewModel(repository, (updated: Player) => { player = updated; }, () => player);
      await vm.open('assignment1');
      vm.editAnswer('错误');
      const attempt: Promise<void> = vm.submitAnswer();
      const incorrect: GameplaySnapshot = textSnapshot();
      incorrect.levels[0].lastAnswer = '错误';
      repository.answers[0].succeed(withRank(answerResult('incorrect', incorrect, 0)));
      await attempt;
      expect(vm.feedbackDanger).assertTrue();
      expect(vm.answerJudgment?.correct).assertFalse();
      expect(vm.answerJudgment?.levelId).assertEqual('step0');
      expect(vm.snapshot?.detail.completedLevels).assertEqual(0);
      expect(vm.currentLevel()?.wrongCount).assertEqual(0);
      expect(player.totalXp).assertEqual(0);
      expect(player.level.order).assertEqual(2);
      expect(vm.rankUp).assertNull();
      expect(vm.answerAllowed()).assertTrue();
      vm.editAnswer('星辰大海');
      const next: Promise<void> = vm.submitAnswer();
      expect(repository.answers[0].requestId === repository.answers[1].requestId).assertFalse();
      repository.answers[1].succeed(withRank(answerResult('correct', choiceSnapshot())));
      await next;
      expect(vm.rankUp).assertNull();
      vm.leave();
    });

    it('clearedHistoricalAnswerStaysEmptyAcrossReopenUntilServerHistoryChanges', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      repository.server.levels[0].lastAnswer = 'PreviousAttempt';
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      expect(vm.draftAnswer).assertEqual('PreviousAttempt');
      vm.editAnswer('');
      await vm.refresh();
      expect(vm.draftAnswer).assertEqual('');
      vm.leave();
      await vm.open('assignment1');
      expect(vm.draftAnswer).assertEqual('');
      expect(vm.answerJudgment).assertNull();
      vm.leave();
      repository.server.levels[0].lastAnswer = 'NewAttempt';
      await vm.open('assignment1');
      expect(vm.draftAnswer).assertEqual('NewAttempt');
      vm.editAnswer('');
      vm.reset();
      vm.bindOwner('playeralice');
      await vm.open('assignment1');
      expect(vm.draftAnswer).assertEqual('NewAttempt');
      vm.leave();
    });

    it('manualNextRetainsCompletedAnswerAndReplacesFullPlayerFacts', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      let playerXp: number = 900;
      const vm: GameplayViewModel = viewModel(repository, (player: Player) => { playerXp = player.totalXp; });
      await vm.open('assignment1');
      repository.readFailure = new GameFailure('UNAVAILABLE', '同步暂时失败', 503);
      await vm.refresh();
      expect(vm.refreshError).assertEqual('同步暂时失败');
      repository.readFailure = null;
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer();
      const result: GameplayAnswerResult = answerResult('correct', choiceSnapshot(), 777);
      result.xpDelta = 50;
      repository.answers[0].succeed(result);
      await pending;
      expect(playerXp).assertEqual(777);
      expect(vm.refreshError).assertEqual('');
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.draftAnswer).assertEqual('星辰大海');
      expect(vm.answerEditable()).assertFalse();
      expect(vm.snapshot?.detail.currentIndex).assertEqual(1);
      vm.nextQuestion();
      expect(vm.activeIndex).assertEqual(1);
      expect(vm.answerEditable()).assertTrue();
      vm.moveTo(0);
      expect(vm.draftAnswer).assertEqual('星辰大海');
      expect(repository.answers.length).assertEqual(1);
      vm.leave();
    });

    it('autoNextUsesSettledConfigurationAndDelayedAdvanceCannotReopenALeftPage', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer(20);
      const settled: GameplaySnapshot = choiceSnapshot();
      settled.levels[0].autoNext = true;
      repository.answers[0].succeed(withRank(answerResult('correct', settled)));
      await pending;
      expect(vm.advancing).assertTrue();
      const obsoleteBurst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(obsoleteBurst?.xpDelta).assertEqual(50);
      expect(vm.rankUp).assertNull();
      await vm.refresh();
      expect(repository.reads).assertEqual(1);
      expect(vm.activeIndex).assertEqual(0);
      vm.leave();
      await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 40); });
      expect(vm.visible).assertFalse();
      expect(vm.snapshot).assertNull();
      expect(vm.advancing).assertFalse();
      expect(vm.rankUp).assertNull();
      expect(vm.answerBurst).assertNull();
      repository.server = textSnapshot();
      await vm.open('assignment1');
      if (obsoleteBurst !== null) { vm.finishAnswerBurst(obsoleteBurst, true); }
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.rankUp).assertNull();
      vm.editAnswer('星辰大海');
      const reduced: Promise<void> = vm.submitAnswer(0);
      repository.answers[1].succeed(withRank(answerResult('correct', settled), 3));
      await reduced;
      expect(vm.activeIndex).assertEqual(1);
      expect(vm.advancing).assertFalse();
      expect(vm.rankUp?.order).assertEqual(3);
      expect(vm.answerBurst).assertNull();
      vm.leave();
    });

    it('successfulAnswerPresentsRankAfterTheDelayedAdvanceAndOnlyForThatAnswer', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer(20);
      const settled: GameplaySnapshot = choiceSnapshot();
      settled.levels[0].autoNext = true;
      repository.answers[0].succeed(withRank(answerResult('correct', settled)));
      await pending;
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.rankUp).assertNull();
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(burst?.nextIndex).assertEqual(1);
      expect(burst?.autoAdvance).assertTrue();
      if (burst !== null) { vm.finishAnswerBurst(burst, true); }
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.answerBurst === burst).assertTrue();
      await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 40); });
      expect(vm.activeIndex).assertEqual(1);
      expect(vm.answerBurst).assertNull();
      const rank: GameplayRankUp | null = vm.rankUp;
      expect(rank?.order).assertEqual(2);
      expect(vm.canRefresh()).assertFalse();
      vm.dismissRankUp(new GameplayRankUp(2, '远航见习者'));
      expect(vm.rankUp?.order).assertEqual(2);
      if (rank !== null) { vm.dismissRankUp(rank); }
      expect(vm.rankUp).assertNull();
      expect(vm.answerAllowed()).assertTrue();
      repository.server = settled;
      await vm.reload();
      expect(vm.rankUp).assertNull();
      expect(vm.answerBurst).assertNull();
      expect(repository.answers.length).assertEqual(1);
    });

    it('answerBurstUsesTheSettledXpAndManualAdvanceKeepsRank', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer();
      const result: GameplayAnswerResult = withRank(answerResult('correct', choiceSnapshot(), 777));
      result.xpDelta = 37;
      repository.answers[0].succeed(result);
      await pending;
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(burst?.xpDelta).assertEqual(37);
      expect(burst?.completed).assertFalse();
      expect(burst?.autoAdvance).assertFalse();
      expect(vm.rankUp).assertNull();
      if (burst !== null) { vm.finishAnswerBurst(burst, true); }
      expect(vm.activeIndex).assertEqual(1);
      expect(vm.answerBurst).assertNull();
      const rank: GameplayRankUp | null = vm.rankUp;
      expect(rank?.order).assertEqual(2);
      if (rank !== null) { vm.dismissRankUp(rank); }
      if (burst !== null) { vm.finishAnswerBurst(burst, true); }
      expect(vm.rankUp).assertNull();
      expect(repository.answers.length).assertEqual(1);
      vm.leave();
    });

    it('answerBurstDismissalCancelsAutoNextAndKeepsRankOnTheCurrentQuestion', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer(40);
      const settled: GameplaySnapshot = choiceSnapshot();
      settled.levels[0].autoNext = true;
      repository.answers[0].succeed(withRank(answerResult('correct', settled)));
      await pending;
      expect(vm.advancing).assertTrue();
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      if (burst !== null) { vm.finishAnswerBurst(burst, false); }
      expect(vm.answerBurst).assertNull();
      expect(vm.advancing).assertFalse();
      await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 60); });
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.rankUp?.order).assertEqual(2);
      expect(repository.answers.length).assertEqual(1);
      vm.leave();
    });

    it('anIdleManualBurstClosesOnTheSameQuestionAndReleasesTheQueuedRank', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer(20);
      repository.answers[0].succeed(withRank(answerResult('correct', choiceSnapshot())));
      await pending;
      expect(vm.answerBurst?.autoAdvance).assertFalse();
      expect(vm.advancing).assertFalse();
      expect(vm.rankUp).assertNull();
      await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 3050); });
      expect(vm.answerBurst).assertNull();
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.rankUp?.order).assertEqual(2);
      expect(repository.answers.length).assertEqual(1);
      vm.leave();
    });

    it('ordinarySingleQuestionCompletionOffersContinueEvenWithZeroAward', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      repository.server.levels = repository.server.levels.slice(0, 1);
      repository.server.detail.totalLevels = 1;
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer();
      const settled: GameplaySnapshot = choiceSnapshot();
      settled.levels = settled.levels.slice(0, 1);
      settled.detail.totalLevels = 1;
      settled.detail.completedLevels = 1;
      settled.detail.currentIndex = 0;
      settled.detail.status = 'completed';
      settled.detail.completedAt = settled.detail.serverTime;
      settled.levels[0].autoNext = true;
      const result: GameplayAnswerResult = answerResult('correct', settled);
      result.xpDelta = 0;
      repository.answers[0].succeed(result);
      await pending;
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(burst?.completed).assertTrue();
      expect(burst?.nextIndex).assertEqual(-1);
      expect(burst?.autoAdvance).assertFalse();
      expect(burst?.xpDelta).assertEqual(0);
      if (burst !== null) { vm.finishAnswerBurst(burst, true); }
      expect(vm.answerBurst).assertNull();
      expect(vm.snapshot?.detail.status).assertEqual('completed');
      expect(vm.completionRevision).assertEqual(0);
      expect(repository.answers.length).assertEqual(1);
      vm.leave();
    });

    it('mixedAutomaticCluesKeepTheSettledQuestionUntilTheLastGalleryCloses', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer();
      const result: GameplayAnswerResult = withRank(clueResult(['text', 'video', 'image']));
      repository.answers[0].succeed(result);
      await pending;
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.snapshot?.detail.currentIndex).assertEqual(1);
      expect(vm.answerBurst?.continuation).assertEqual('clues');
      expect(vm.answerBurst?.durationMs).assertEqual(1800);
      expect(vm.automaticClue).assertNull();
      expect(vm.rankUp).assertNull();
      expect(vm.canRefresh()).assertFalse();
      vm.finishAutomaticClue(result.assignment.clues[0], true);
      expect(vm.automaticClue).assertNull();
      await waitForClueBurst();
      expect(vm.automaticClue?.kind).assertEqual('text');
      expect(vm.answerBurst).assertNull();
      expect(vm.canRefresh()).assertFalse();
      vm.finishAutomaticClue(result.assignment.clues[0], true);
      vm.finishAutomaticClue(result.assignment.clues[0], true);
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.automaticClue?.kind).assertEqual('video');
      vm.finishAutomaticClue(result.assignment.clues[1], true);
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.automaticClue?.kind).assertEqual('image');
      expect(vm.rankUp).assertNull();
      vm.finishAutomaticClue(result.assignment.clues[2], true);
      expect(vm.activeIndex).assertEqual(1);
      expect(vm.automaticClue).assertNull();
      expect(vm.rankUp?.order).assertEqual(2);
      expect(vm.answerAllowed()).assertFalse();
      expect(repository.answers.length).assertEqual(1);
    });

    it('continuingOrDismissingTheBurstStartsTheSameQueueAndKeepsAutoNext', 0, async () => {
      for (const proceed of [true, false]) {
        const repository = new AnswerRepository();
        const vm: GameplayViewModel = viewModelWithRank(repository);
        const result: GameplayAnswerResult = withRank(clueResult(['video', 'text', 'image']));
        await submitClueAnswer(vm, repository, result);
        const burst: GameplayAnswerBurst | null = vm.answerBurst;
        expect(burst?.nextIndex).assertEqual(-1);
        expect(vm.activeIndex).assertEqual(0);
        expect(vm.automaticClue).assertNull();
        if (burst !== null) {
          vm.finishAnswerBurst(burst, proceed);
          vm.finishAnswerBurst(burst, !proceed);
        }
        expect(vm.answerBurst).assertNull();
        expect(vm.automaticClue?.kind).assertEqual('video');
        expect(vm.rankUp).assertNull();
        vm.finishAutomaticClue(result.assignment.clues[0], true);
        if (burst !== null) { vm.finishAnswerBurst(burst, proceed); }
        expect(vm.automaticClue?.kind).assertEqual('text');
        expect(vm.activeIndex).assertEqual(0);
        vm.finishAutomaticClue(result.assignment.clues[1], true);
        expect(vm.automaticClue?.kind).assertEqual('image');
        vm.finishAutomaticClue(result.assignment.clues[2], true);
        expect(vm.activeIndex).assertEqual(1);
        expect(vm.automaticClue).assertNull();
        expect(vm.rankUp?.order).assertEqual(2);
        expect(repository.answers.length).assertEqual(1);
        vm.leave();
      }
    });

    it('earlyVideoCloseCancelsAdvanceAndGetNeverReopensTheQueue', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer();
      const result: GameplayAnswerResult = withRank(clueResult(['text', 'video', 'image']));
      repository.answers[0].succeed(result);
      await pending;
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(burst?.continuation).assertEqual('clues');
      if (burst !== null) { vm.finishAnswerBurst(burst, true); }
      expect(vm.automaticClue?.kind).assertEqual('text');
      vm.finishAutomaticClue(result.assignment.clues[0], true);
      vm.finishAutomaticClue(result.assignment.clues[1], false);
      vm.finishAutomaticClue(result.assignment.clues[1], true);
      expect(vm.automaticClue?.kind).assertEqual('image');
      vm.finishAutomaticClue(result.assignment.clues[2], true);
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.automaticClue).assertNull();
      const rank: GameplayRankUp | null = vm.rankUp;
      expect(rank?.order).assertEqual(2);
      if (rank !== null) { vm.dismissRankUp(rank); }
      repository.server = result.assignment;
      await vm.refresh();
      await vm.reload();
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.automaticClue).assertNull();
      expect(vm.rankUp).assertNull();
      expect(repository.answers.length).assertEqual(1);
    });

    it('backgroundDuringSubmissionKeepsSettlementAndCancelsTheLateVideoAndAdvance', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer();
      vm.cancelAutomaticClues();
      const result: GameplayAnswerResult = withRank(clueResult(['text', 'image']));
      repository.answers[0].succeed(result);
      await pending;
      expect(vm.snapshot?.detail.currentIndex).assertEqual(1);
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.answerBurst).assertNull();
      expect(vm.automaticClue).assertNull();
      expect(vm.rankUp).assertNull();
      expect(repository.answers.length).assertEqual(1);
    });

    it('naturalVideoEndRespectsDisabledAutoNextAndAccountChanges', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer();
      const result: GameplayAnswerResult = clueResult(['video', 'video'], false);
      repository.answers[0].succeed(result);
      await pending;
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(burst?.continuation).assertEqual('clues');
      expect(vm.automaticClue).assertNull();
      if (burst !== null) { vm.finishAnswerBurst(burst, false); }
      expect(vm.automaticClue?.id).assertEqual(result.assignment.clues[0].id);
      vm.finishAutomaticClue(result.assignment.clues[0], true);
      expect(vm.automaticClue?.id).assertEqual(result.assignment.clues[1].id);
      vm.finishAutomaticClue(result.assignment.clues[1], true);
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.automaticClue).assertNull();
      vm.bindOwner('another-player');
      vm.finishAutomaticClue(result.assignment.clues[1], true);
      expect(vm.snapshot).assertNull();
      expect(vm.visible).assertFalse();
    });

    it('anExpiredClueBurstAlsoStaysOnTheQuestionWhenAutoNextIsDisabled', 0, async () => {
      const repository = new AnswerRepository();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      const result: GameplayAnswerResult = withRank(clueResult(['video'], false));
      await submitClueAnswer(vm, repository, result);
      expect(vm.answerBurst?.continuation).assertEqual('clues');
      expect(vm.automaticClue).assertNull();
      await waitForClueBurst();
      expect(vm.answerBurst).assertNull();
      expect(vm.automaticClue?.kind).assertEqual('video');
      expect(vm.rankUp).assertNull();
      vm.finishAutomaticClue(result.assignment.clues[0], true);
      expect(vm.automaticClue).assertNull();
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.rankUp?.order).assertEqual(2);
      vm.leave();
    });

    it('textLinkHandoffAllowsOnlyItsReadAndKeepsTheQueueWithoutAutoAdvance', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const pending: Promise<void> = vm.submitAnswer();
      const result: GameplayAnswerResult = clueResult(['text', 'image']);
      repository.answers[0].succeed(result);
      await pending;
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(burst?.continuation).assertEqual('clues');
      if (burst !== null) { vm.finishAnswerBurst(burst, true); }
      repository.server = result.assignment;
      await vm.refresh();
      await vm.refresh(result.assignment.clues[1]);
      expect(repository.reads).assertEqual(1);
      vm.cancelAutoAdvance();
      await vm.refresh(result.assignment.clues[0]);
      expect(repository.reads).assertEqual(2);
      expect(vm.automaticClue?.kind).assertEqual('text');
      vm.finishAutomaticClue(result.assignment.clues[0], true);
      expect(vm.automaticClue?.kind).assertEqual('image');
      vm.finishAutomaticClue(result.assignment.clues[1], true);
      expect(vm.activeIndex).assertEqual(0);
      expect(repository.answers.length).assertEqual(1);
    });

    it('backgroundAfterAnExplicitTextLinkKeepsOnlyTheCurrentReading', 0, async () => {
      const repository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      const result: GameplayAnswerResult = withRank(finalClueResult());
      await submitClueAnswer(vm, repository, result, 'B');
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(burst?.completed).assertTrue();
      if (burst !== null) { vm.finishAnswerBurst(burst, true); }
      const reading: GameplayClue = result.assignment.clues[0];
      expect(vm.automaticClue === reading).assertTrue();
      vm.suspendClueReading();
      expect(vm.automaticClue === reading).assertTrue();
      vm.finishAutomaticClue(reading, true);
      expect(vm.automaticClue).assertNull();
      expect(vm.completionRevision).assertEqual(0);
      expect(vm.rankUp).assertNull();
      vm.leave();
    });

    it('cuttingTheQuestionOrAccountClearsCluesWaitingBehindTheBurst', 0, async () => {
      const movedRepository = new AnswerRepository();
      const moved: GameplayViewModel = viewModel(movedRepository);
      const result: GameplayAnswerResult = clueResult(['video', 'image']);
      await submitClueAnswer(moved, movedRepository, result);
      const movedBurst: GameplayAnswerBurst | null = moved.answerBurst;
      expect(movedBurst?.continuation).assertEqual('clues');
      moved.moveTo(1);
      expect(moved.activeIndex).assertEqual(1);
      expect(moved.answerBurst).assertNull();
      if (movedBurst !== null) { moved.finishAnswerBurst(movedBurst, true); }

      const switchedRepository = new AnswerRepository();
      const switched: GameplayViewModel = viewModelWithRank(switchedRepository);
      const ranked: GameplayAnswerResult = withRank(clueResult(['video', 'image']));
      await submitClueAnswer(switched, switchedRepository, ranked);
      const switchedBurst: GameplayAnswerBurst | null = switched.answerBurst;
      expect(switchedBurst?.continuation).assertEqual('clues');
      switched.bindOwner('another-player');
      if (switchedBurst !== null) { switched.finishAnswerBurst(switchedBurst, false); }
      await waitForClueBurst();
      expect(moved.automaticClue).assertNull();
      expect(moved.activeIndex).assertEqual(1);
      expect(switched.activeIndex).assertEqual(0);
      expect(switched.snapshot).assertNull();
      expect(switched.automaticClue).assertNull();
      expect(switched.answerBurst).assertNull();
      expect(switched.completionRevision).assertEqual(0);
      expect(switched.rankUp).assertNull();
      moved.leave();
    });

    it('unknownOutcomeFreezesOriginalBodyAcrossRetryAndPageReentry', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer(' 星辰大海 ');
      const first: Promise<void> = vm.submitAnswer();
      repository.answers[0].fail(new GameFailure('TIMEOUT', '超时'));
      await first;
      vm.editAnswer('不能替换原体');
      expect(vm.retryAnswer).assertTrue();
      expect(vm.answerToast.current).assertNull();
      expect(vm.draftAnswer).assertEqual(' 星辰大海 ');
      await vm.refresh();
      expect(repository.reads).assertEqual(1);
      vm.leave();
      await vm.open('assignment1');
      expect(vm.retryAnswer).assertTrue();
      expect(vm.draftAnswer).assertEqual(' 星辰大海 ');
      const retry: Promise<void> = vm.retrySubmission();
      expect(repository.answers[1].requestId).assertEqual(repository.answers[0].requestId);
      expect(repository.answers[1].rawAnswer).assertEqual(repository.answers[0].rawAnswer);
      expect(repository.answers[1].level).assertEqual(repository.answers[0].level);
      repository.answers[1].succeed(withRank(answerResult('correct', choiceSnapshot())));
      await retry;
      expect(vm.retryAnswer).assertFalse();
      expect(vm.rankUp).assertNull();
      vm.leave();
    });

    it('recoveryGetOfCommittedAnswerDoesNotReplayOrCelebrate', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const first: Promise<void> = vm.submitAnswer();
      repository.answers[0].fail(new GameFailure('NETWORK_ERROR', '响应丢失'));
      await first;
      repository.server = choiceSnapshot();
      await vm.reload();
      expect(vm.retryAnswer).assertFalse();
      expect(vm.activeIndex).assertEqual(0);
      expect(vm.draftAnswer).assertEqual('星辰大海');
      expect(vm.completionRevision).assertEqual(0);
      await vm.retrySubmission();
      expect(repository.answers.length).assertEqual(1);
      vm.leave();
    });

    it('logoutAndSamePlayerReloginDiscardLateAnswerAndGenerateANewIdentity', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      let players: number = 0;
      const vm: GameplayViewModel = viewModel(repository, () => { players++; });
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const old: Promise<void> = vm.submitAnswer();
      vm.reset();
      vm.bindOwner('playeralice');
      await vm.open('assignment1');
      vm.editAnswer('新会话答案');
      const fresh: Promise<void> = vm.submitAnswer();
      repository.answers[0].succeed(answerResult('correct', completedSnapshot(), 999));
      await old;
      expect(players).assertEqual(0);
      expect(vm.submitting).assertTrue();
      expect(vm.snapshot?.detail.completedLevels).assertEqual(0);
      expect(repository.answers[1].requestId === repository.answers[0].requestId).assertFalse();
      repository.answers[1].succeed(answerResult('incorrect', textSnapshot(), 0));
      await fresh;
      expect(players).assertEqual(1);
      vm.leave();
    });

    it('olderPageAnswerCannotRetireReenteredPageFrozenRetry', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      vm.editAnswer(' 星辰大海 ');
      const old: Promise<void> = vm.submitAnswer();
      vm.leave();
      await vm.open('assignment1');
      const current: Promise<void> = vm.retrySubmission();
      repository.answers[0].succeed(answerResult('correct', choiceSnapshot()));
      await old;
      expect(vm.submitting).assertTrue();
      repository.answers[1].fail(new GameFailure('CONTRACT_ERROR', '无法确认'));
      await current;
      const retry: Promise<void> = vm.retrySubmission();
      expect(repository.answers[2].requestId).assertEqual(repository.answers[0].requestId);
      repository.answers[2].succeed(answerResult('correct', choiceSnapshot()));
      await retry;
      vm.leave();
    });

    it('penaltyClockOnlyEnablesRetryWithoutChangingServerFacts', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      vm.editAnswer('A');
      const pending: Promise<void> = vm.submitAnswer();
      const penalised: GameplaySnapshot = choiceSnapshot();
      penalised.levels[1].lastAnswer = 'A';
      penalised.levels[1].wrongCount = 1;
      penalised.levels[1].cooldownUntil = new Date(Date.now() + 60000).toISOString();
      repository.answers[0].succeed(answerResult('incorrect', penalised));
      await pending;
      expect(vm.answerAllowed()).assertFalse();
      expect(vm.blockedReason().includes('距离再次尝试')).assertTrue();
      expect(questionSeal(questionBlockNotice(vm))).assertEqual('cooldown');
      const initialMessage: string = questionBlockNotice(vm)?.message ?? '';
      vm.now += 1000;
      expect(questionBlockNotice(vm)?.message === initialMessage).assertFalse();
      vm.now += 61000;
      expect(vm.answerAllowed()).assertTrue();
      expect(questionSeal(questionBlockNotice(vm))).assertNull();
      expect(vm.currentLevel()?.wrongCount).assertEqual(1);
      expect(vm.currentLevel()?.cooldownUntil).assertEqual(penalised.levels[1].cooldownUntil);
      expect(repository.answers.length).assertEqual(1);
      penalised.levels[1].locked = true;
      expect(vm.answerAllowed()).assertFalse();
      expect(questionSeal(questionBlockNotice(vm))).assertEqual('locked');
      expect(questionBlockNotice(vm)?.message).assertEqual('此题已永久锁定');
      vm.moveTo(0);
      expect(questionBlockNotice(vm)).assertNull();
      vm.moveTo(1);
      penalised.detail.endsAt = new Date(vm.now - 1).toISOString();
      expect(questionBlockNotice(vm)?.kind).assertEqual('info');
      expect(questionSeal(questionBlockNotice(vm))).assertNull();
      vm.leave();
    });

    it('terminal409RecoversAuthoritativeLockAndFailedReadHidesPrivateFacts', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      vm.editAnswer('B');
      const pending: Promise<void> = vm.submitAnswer();
      repository.server = choiceSnapshot();
      repository.server.levels[1].locked = true;
      repository.answers[0].fail(new GameFailure('LOCKED', '已锁定', 409));
      await pending;
      expect(repository.reads).assertEqual(2);
      expect(vm.currentLevel()?.locked).assertTrue();
      expect(vm.answerAllowed()).assertFalse();
      expect(vm.retryAnswer).assertFalse();
      expect(vm.answerToast.current?.message).assertEqual('已锁定');
      repository.readFailure = new GameFailure('NOT_FOUND', '不可访问', 404);
      await vm.reload();
      expect(vm.snapshot).assertNull();
      expect(vm.error).assertEqual('不可访问');
      expect(vm.answerToast.current).assertNull();
      vm.leave();
    });

    it('freshMultiCompletionIsReportedOnceAndCompletedRevisitIsReadOnly', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      vm.editAnswer('B');
      const pending: Promise<void> = vm.submitAnswer();
      repository.answers[0].succeed(answerResult('correct', completedSnapshot(), 100));
      await pending;
      expect(vm.completionRevision).assertEqual(1);
      expect(vm.snapshot?.detail.status).assertEqual('completed');
      expect(vm.answerBurst).assertNull();
      await vm.submitAnswer();
      expect(repository.answers.length).assertEqual(1);
      vm.leave();
      repository.server = completedSnapshot();
      await vm.open('assignment1');
      expect(vm.completionRevision).assertEqual(0);
      expect(vm.draftAnswer).assertEqual('B');
      expect(vm.answerAllowed()).assertFalse();
      vm.leave();
    });

    it('finalAutomaticCluesDeferCompletionAndEarlyVideoCloseStillDeliversTheCombinationOnce', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('B');
      const pending: Promise<void> = vm.submitAnswer();
      const result: GameplayAnswerResult = withRank(finalClueResult());
      repository.answers[0].succeed(result);
      await pending;
      expect(vm.snapshot?.detail.status).assertEqual('completed');
      expect(vm.completionRevision).assertEqual(0);
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(burst?.completed).assertTrue();
      expect(burst?.continuation).assertEqual('clues');
      expect(vm.automaticClue).assertNull();
      if (burst !== null) { vm.finishAnswerBurst(burst, false); }
      expect(vm.automaticClue?.kind).assertEqual('text');
      vm.finishAutomaticClue(result.assignment.clues[0], true);
      expect(vm.automaticClue?.kind).assertEqual('video');
      vm.finishAutomaticClue(result.assignment.clues[1], false);
      expect(vm.automaticClue?.kind).assertEqual('image');
      expect(vm.completionRevision).assertEqual(0);
      vm.finishAutomaticClue(result.assignment.clues[2], true);
      vm.finishAutomaticClue(result.assignment.clues[2], true);
      expect(vm.automaticClue).assertNull();
      expect(vm.completionRevision).assertEqual(1);
      expect(vm.completionClues[0]?.id).assertEqual('final-combination');
      expect(vm.answerBurst).assertNull();
      expect(vm.activeIndex).assertEqual(1);
      expect(vm.rankUp).assertNull();
      vm.finishCompletionPresentation(0);
      expect(vm.rankUp).assertNull();
      vm.finishCompletionPresentation(vm.completionRevision);
      const rank: GameplayRankUp | null = vm.rankUp;
      expect(rank?.order).assertEqual(2);
      expect(rank?.name).assertEqual('远航见习者');
      if (rank !== null) { vm.dismissRankUp(rank); }
      vm.finishCompletionPresentation(vm.completionRevision);
      expect(vm.rankUp).assertNull();
      repository.server = result.assignment;
      await vm.refresh();
      expect(vm.rankUp).assertNull();
      expect(repository.answers.length).assertEqual(1);
    });

    it('finaleUnlocksCluesAfterAcknowledgementAndDefersRankUntilAfterTheExternalDestination', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('B');
      const pending: Promise<void> = vm.submitAnswer();
      const result: GameplayAnswerResult = withRank(finalClueResult());
      result.assignment.presentation.completionStyle = 'finale';
      const target: GameplayCompletionTarget = new GameplayCompletionTarget();
      target.kind = 'link';
      target.url = 'https://example.com/';
      result.assignment.completionTarget = target;
      repository.answers[0].succeed(result);
      await pending;
      const revision: number = vm.completionRevision;
      expect(vm.finaleStage).assertEqual('notice');
      expect(vm.answerBurst).assertNull();
      expect(vm.automaticClue).assertNull();
      vm.acknowledgeFinale(revision + 1);
      expect(vm.finaleStage).assertEqual('notice');
      vm.acknowledgeFinale(revision);
      expect(vm.automaticClue?.kind).assertEqual('text');
      vm.finishAutomaticClue(result.assignment.clues[0], true);
      expect(vm.automaticClue?.kind).assertEqual('video');
      vm.finishAutomaticClue(result.assignment.clues[1], false);
      expect(vm.automaticClue?.kind).assertEqual('image');
      vm.finishAutomaticClue(result.assignment.clues[2], true);
      expect(vm.finaleStage).assertEqual('combination');
      expect(vm.completionClues[0]?.id).assertEqual('final-combination');
      expect(vm.rankUp).assertNull();
      vm.finishCompletionPresentation(revision);
      expect(vm.finaleStage).assertEqual('destination');
      vm.moveTo(0);
      vm.cancelAutomaticClues(true);
      expect(vm.finaleStage).assertEqual('destination');
      expect(vm.currentFinaleTarget()?.url).assertEqual(target.url);
      expect(vm.rankUp).assertNull();
      vm.dismissFinaleDestination(revision);
      expect(vm.finaleStage).assertEqual('idle');
      const rank: GameplayRankUp | null = vm.rankUp;
      expect(rank?.order).assertEqual(2);
      if (rank !== null) { vm.dismissRankUp(rank); }
      vm.dismissFinaleDestination(revision);
      repository.server = result.assignment;
      await vm.refresh();
      expect(vm.finaleStage).assertEqual('idle');
      expect(vm.rankUp).assertNull();
      expect(repository.answers.length).assertEqual(1);
    });

    it('narrativeClueOpenRequiresTheCurrentOwnersExactGrantAndDoesNotConsumeTheDraft', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      const vm: GameplayViewModel = viewModel(repository);
      await vm.open('assignment1');
      expect(vm.canOpenNarrativeClue('assignment1', 'cue-letter', 'letter')).assertFalse();
      const granted: GameplaySnapshot = choiceSnapshot();
      const clue: GameplayClue = new GameplayClue();
      clue.id = 'cue-letter';
      clue.kind = 'letter';
      clue.narrative = 'letter';
      clue.sessionLevel = granted.levels[0].id;
      granted.clues = [clue];
      repository.server = granted;
      await vm.refresh();
      vm.moveTo(1);
      vm.editAnswer('B');
      expect(vm.canOpenNarrativeClue('assignment1', 'cue-letter', 'letter')).assertTrue();
      expect(vm.canOpenNarrativeClue('assignment1', 'cue-letter', 'other-letter')).assertFalse();
      expect(vm.canOpenNarrativeClue('assignment1', 'other-cue', 'letter')).assertFalse();
      expect(vm.canOpenNarrativeClue('other-assignment', 'cue-letter', 'letter')).assertFalse();
      expect(vm.draftAnswer).assertEqual('B');
      repository.server = choiceSnapshot();
      await vm.refresh();
      expect(vm.canOpenNarrativeClue('assignment1', 'cue-letter', 'letter')).assertFalse();
      vm.bindOwner('another-player');
      expect(vm.canOpenNarrativeClue('assignment1', 'cue-letter', 'letter')).assertFalse();
      expect(repository.answers.length).assertEqual(0);
    });

    it('finaleNarrativeRequiresTheCurrentSettlementAndItsStillAuthorizedTarget', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('B');
      const pending: Promise<void> = vm.submitAnswer();
      const settled: GameplaySnapshot = completedSnapshot();
      settled.presentation.completionStyle = 'finale';
      const target: GameplayCompletionTarget = new GameplayCompletionTarget();
      target.kind = 'narrative';
      target.id = 'letter';
      settled.completionTarget = target;
      repository.answers[0].succeed(withRank(answerResult('correct', settled)));
      await pending;
      expect(vm.canOpenFinaleNarrative('assignment1', 'letter')).assertFalse();
      vm.acknowledgeFinale(vm.completionRevision);
      vm.finishCompletionPresentation(vm.completionRevision);
      expect(vm.canOpenFinaleNarrative('assignment1', 'letter')).assertTrue();
      expect(vm.canOpenFinaleNarrative('another-assignment', 'letter')).assertFalse();
      expect(vm.canOpenFinaleNarrative('assignment1', 'another-letter')).assertFalse();
      vm.cancelAutomaticClues();
      repository.server = settled;
      await vm.refresh();
      expect(vm.canOpenFinaleNarrative('assignment1', 'letter')).assertFalse();
      expect(vm.rankUp).assertNull();
      expect(repository.answers.length).assertEqual(1);
    });

    it('interruptedFinalCluesAndACompletedGetNeverPublishThePendingNotice', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('B');
      const pending: Promise<void> = vm.submitAnswer();
      const result: GameplayAnswerResult = withRank(finalClueResult());
      repository.answers[0].succeed(result);
      await pending;
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(burst?.continuation).assertEqual('clues');
      vm.cancelAutomaticClues();
      if (burst !== null) { vm.finishAnswerBurst(burst, false); }
      vm.finishAutomaticClue(result.assignment.clues[0], true);
      expect(vm.answerBurst).assertNull();
      expect(vm.automaticClue).assertNull();
      expect(vm.completionRevision).assertEqual(0);
      repository.server = result.assignment;
      await vm.reload();
      expect(vm.automaticClue).assertNull();
      expect(vm.completionRevision).assertEqual(0);
      expect(vm.completionClues.length).assertEqual(0);
      expect(vm.rankUp).assertNull();
      expect(vm.snapshot?.detail.status).assertEqual('completed');
      expect(repository.answers.length).assertEqual(1);
    });

    it('discardingAHiddenBurstCancelsTheEntireQueuedPresentation', 0, async () => {
      const repository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      const result: GameplayAnswerResult = withRank(finalClueResult());
      await submitClueAnswer(vm, repository, result, 'B');
      const burst: GameplayAnswerBurst | null = vm.answerBurst;
      expect(burst?.continuation).assertEqual('clues');
      vm.discardAnswerBurst();
      if (burst !== null) { vm.finishAnswerBurst(burst, true); }
      expect(vm.answerBurst).assertNull();
      expect(vm.automaticClue).assertNull();
      expect(vm.completionRevision).assertEqual(0);
      expect(vm.rankUp).assertNull();
      vm.leave();
    });

    it('alreadyCompletedAndLatestCancelledSettlementDoNotCelebrate', 0, async () => {
      const repository: AnswerRepository = new AnswerRepository();
      repository.server = choiceSnapshot();
      const vm: GameplayViewModel = viewModelWithRank(repository);
      await vm.open('assignment1');
      vm.editAnswer('B');
      const pending: Promise<void> = vm.submitAnswer();
      repository.answers[0].succeed(withRank(answerResult('already_completed', completedSnapshot(), 100)));
      await pending;
      expect(vm.completionRevision).assertEqual(0);
      expect(vm.feedback).assertEqual('');
      expect(vm.rankUp).assertNull();
      expect(vm.answerBurst).assertNull();
      vm.leave();
      repository.server = textSnapshot();
      await vm.open('assignment1');
      vm.editAnswer('星辰大海');
      const cancelled: Promise<void> = vm.submitAnswer();
      const latest: GameplaySnapshot = choiceSnapshot();
      latest.detail.status = 'cancelled';
      repository.answers[1].succeed(withRank(answerResult('correct', latest), 3));
      await cancelled;
      expect(vm.completionRevision).assertEqual(0);
      expect(vm.rankUp).assertNull();
      expect(vm.answerBurst).assertNull();
      expect(vm.answerAllowed()).assertFalse();
      expect(vm.retryAnswer).assertFalse();
      vm.leave();
    });
  });
}
