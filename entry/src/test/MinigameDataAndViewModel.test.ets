import { describe, expect, it } from '@ohos/hypium';
import { GameplayAnswerResult, GameplayClue, GameplayEffect, GameplayLevel, GameplayMinigameStartResult,
  GameplayMinigameSubmitInput, GameplaySnapshot } from '../main/ets/business/GameplayModels';
import { parseGameMessage } from '../main/ets/jsapi/MinigameJsapiHandshake';
import { GameFailure, Player } from '../main/ets/business/Models';
import { ReadCancellation } from '../main/ets/business/ReadCancellation';
import { decodePlayer } from '../main/ets/data/DtoDecoder';
import { decodeGameplay, decodeGameplayAnswer, decodeMinigameStart } from '../main/ets/data/GameplayDecoder';
import { MockGameRepository } from '../main/ets/data/MockGameRepository';
import { GameplayMinigameSession } from '../main/ets/features/GameplayMinigameSession';
import { GameplayViewModel } from '../main/ets/features/GameplayViewModel';
import { GAMEPLAY_PLAYER_100_JSON, GAMEPLAY_PLAYER_50_JSON, GAMEPLAY_STARTED_JSON,
  gameplayAnswerFixture } from './fixtures/GameplayFixture';
import { MINIGAME_ACTIVE, MINIGAME_COMPLETED, MINIGAME_CONFIG, MINIGAME_ENTRY, MINIGAME_REPLAY, MINIGAME_START,
  minigameInput, minigameTicket } from './fixtures/MinigameFixture';

function contractFailure(action: () => void): void {
  let code = '';
  try { action(); } catch (error) { code = (error as GameFailure).code; }
  expect(code).assertEqual('CONTRACT_ERROR');
}

function wait(milliseconds: number = 0): Promise<void> {
  return new Promise<void>((resolve: () => void) => { setTimeout(resolve, milliseconds); });
}

class Deferred<T> {
  resolve: (value: T) => void = (_value: T) => {};
  readonly response: Promise<T> = new Promise<T>((resolve: (value: T) => void) => { this.resolve = resolve; });
}

interface MinigameCall {
  input: GameplayMinigameSubmitInput;
  requestId: string;
  cancellation?: ReadCancellation;
}

class MinigameRepository extends MockGameRepository {
  readonly launches: string[] = [];
  readonly submissions: MinigameCall[] = [];
  nextStart: Promise<GameplayMinigameStartResult> | null = null;
  nextAnswer: Promise<GameplayAnswerResult> | null = null;
  startFailure: GameFailure | null = null;
  answerFailure: GameFailure | null = null;

  constructor() { super(0); }

  async startMinigameAttempt(_id: string, _level: string, requestId: string): Promise<GameplayMinigameStartResult> {
    this.launches.push(requestId);
    if (this.startFailure !== null) { throw this.startFailure; }
    return this.nextStart ?? minigameTicket();
  }

  async answerMinigameAssignment(_id: string, _level: string, input: GameplayMinigameSubmitInput, requestId: string,
    cancellation?: ReadCancellation): Promise<GameplayAnswerResult> {
    this.submissions.push({ input, requestId, cancellation });
    if (this.answerFailure !== null) { throw this.answerFailure; }
    return this.nextAnswer ?? settlement('correct');
  }
}

function entrySnapshot(body: string = MINIGAME_ACTIVE): GameplaySnapshot {
  const snapshot = decodeGameplay(body);
  snapshot.detail.serverTime = new Date().toISOString();
  return snapshot;
}

function settlement(result: string): GameplayAnswerResult {
  const answer = decodeGameplayAnswer(gameplayAnswerFixture(result,
    result === 'correct' ? MINIGAME_COMPLETED : MINIGAME_ACTIVE,
    result === 'correct' ? GAMEPLAY_PLAYER_100_JSON : GAMEPLAY_PLAYER_50_JSON, result === 'correct' ? 50 : 0));
  answer.assignment.detail.serverTime = new Date().toISOString();
  if (result === 'correct') {
    answer.player.level.order = 2;
    answer.player.level.name = '同行';
  } else {
    answer.nextAttemptToken = 'rotated-ticket';
    answer.assignment.levels[1].wrongCount = 1;
    answer.rejectedReason = 'MIN_DURATION_NOT_MET';
  }
  return answer;
}

function viewModel(repository: MinigameRepository, completed: boolean = false,
  accepted: (player: Player) => void = () => {}, snapshot?: GameplaySnapshot): GameplayViewModel {
  let sequence = 0;
  const vm = new GameplayViewModel(repository, () => {}, () => {}, () => `command-${++sequence}`,
    accepted, () => decodePlayer(GAMEPLAY_PLAYER_50_JSON));
  vm.bindOwner('playeralice');
  expect(vm.restoreFromBriefing(snapshot ?? entrySnapshot(completed ? MINIGAME_COMPLETED : MINIGAME_ACTIVE))).assertTrue();
  return vm;
}

function singleGame(snapshot: GameplaySnapshot): GameplaySnapshot {
  snapshot.levels = [snapshot.levels[1]];
  snapshot.levels[0].position = 1;
  snapshot.detail.totalLevels = 1;
  snapshot.detail.currentIndex = 0;
  snapshot.detail.completedLevels = snapshot.detail.status === 'completed' ? 1 : 0;
  return snapshot;
}

function receive(session: GameplayMinigameSession, raw: string): void {
  const message = parseGameMessage(raw);
  if (message === null) { throw new Error('测试协议载荷无效'); }
  session.receive(message);
}

function activeSession(vm: GameplayViewModel): GameplayMinigameSession {
  const session = vm.minigame.session;
  if (session === null) { throw new Error('小游戏未启动'); }
  return session;
}

function declareReady(session: GameplayMinigameSession, cooldown: boolean, customExit?: boolean): void {
  const exitFlag = customExit === undefined ? '' : ',"customExit":' + customExit.toString();
  receive(session, '{"type":"game:ready","payload":{"capabilities":{"inGameCooldown":' +
    cooldown.toString() + ',"inGameRetry":true' + exitFlag + '}}}');
  expect(session.status).assertEqual('ready');
}

function ready(vm: GameplayViewModel, replies: string[], cooldown: boolean = true): GameplayMinigameSession {
  const session = activeSession(vm);
  session.attach((message: string) => { replies.push(message); }, () => {});
  declareReady(session, cooldown);
  return session;
}

function callJsapi(session: GameplayMinigameSession, id: string, method: string = 'ui.requestExit',
  params: Record<string, Object> = {}): void {
  const payload = JSON.stringify({ method, params });
  receive(session, '{"type":"game:jsapi","requestId":' + JSON.stringify(id) + ',"payload":' + payload + '}');
}

function submit(session: GameplayMinigameSession, id: string, passed: boolean): void {
  receive(session, '{"type":"game:submit","requestId":"' + id + '","payload":{"outcome":"' +
    (passed ? 'passed' : 'failed') + '"}}');
}

export default function minigameDataAndViewModelTests(): void {
  describe('MinigameDataAndViewModel', () => {
    it('decodesVersionedGameRulesAndCompletedRecordAlongsideLegacyLevels', 0, () => {
      const active = decodeGameplay(MINIGAME_ACTIVE);
      const config = active.levels[1].question?.minigame;
      expect(active.levels[0].question?.minigame).assertNull();
      expect(active.levels[0].hasPenalty).assertFalse();
      expect(active.levels[0].lastSubmissionMeta).assertNull();
      expect(active.levels[1].hasPenalty).assertTrue();
      expect(config?.entryUrl).assertEqual(MINIGAME_ENTRY);
      expect(config?.slug).assertEqual('star-pulse');
      expect(config?.versionHash).assertEqual('0123456789');
      expect(config?.judgeMode).assertEqual('score');
      expect(config?.minScore).assertEqual(42);
      expect(config?.orientation).assertEqual('landscape');
      expect(config?.bgmPolicy).assertEqual('pause_host');
      expect(config?.allowReplay).assertTrue();
      expect(config?.gameConfigJson).assertEqual('{"stars":[1,2],"mode":"练习"}');
      const meta = decodeGameplay(MINIGAME_COMPLETED).levels[1].lastSubmissionMeta;
      expect(meta?.outcome).assertEqual('passed');
      expect(meta?.score).assertEqual(66);
      expect(meta?.summary).assertEqual('星轨连结');
      expect(meta?.durationMs).assertEqual(12345);
      expect(meta?.stats?.['星数']).assertEqual(6);
      expect(decodeGameplay(GAMEPLAY_STARTED_JSON).levels[0].hasPenalty).assertFalse();
    });

    it('keepsTheLaunchActionAcrossCooldownSigningAndReconnect', 0, async () => {
      const repository = new MinigameRepository();
      const snapshot = entrySnapshot(MINIGAME_ACTIVE);
      const level = snapshot.levels[1];
      const vm = viewModel(repository, false, () => {}, snapshot);
      expect(vm.minigameDock()?.action).assertEqual('launch');
      expect(vm.minigameDock()?.actionLabel).assertEqual('开启星轨');
      expect(vm.minigameDock()?.launchEnabled).assertTrue();

      level.cooldownUntil = new Date(vm.now + 2400).toISOString();
      expect(vm.minigameDock()?.actionLabel).assertEqual('3 秒后可挑战');
      expect(vm.minigameDock()?.launchEnabled).assertFalse();
      vm.now = Date.parse(level.cooldownUntil);
      expect(vm.minigameDock()?.actionLabel).assertEqual('开启星轨');
      expect(vm.minigameDock()?.launchEnabled).assertTrue();
      level.cooldownUntil = '';

      const ticket = new Deferred<GameplayMinigameStartResult>();
      repository.nextStart = ticket.response;
      const launch = vm.startMinigame('play');
      expect(vm.minigameDock()?.action).assertEqual('launch');
      expect(vm.minigameDock()?.actionLabel).assertEqual('正在启动…');
      expect(vm.minigameDock()?.launchEnabled).assertFalse();
      ticket.resolve(minigameTicket());
      await launch;
      vm.minigame.session?.close();

      vm.retryAnswer = true;
      expect(vm.minigameDock()?.action).assertEqual('retry');
      vm.retryAnswer = false;
      if (level.question !== null) { level.question.minigame = null; }
      expect(vm.minigameDock()?.action).assertEqual('launch');
      expect(vm.minigameDock()?.actionLabel).assertEqual('开始挑战');
      expect(vm.minigameDock()?.launchEnabled).assertFalse();
      vm.leave();
    });

    it('mapsAllCompletedDockCombinationsAndKeepsNextVisibleDuringTransientBlocks', 0, () => {
      const snapshot = entrySnapshot(MINIGAME_COMPLETED);
      const config = snapshot.levels[1].question?.minigame;
      if (!config) { throw new Error('测试小游戏配置缺失'); }
      const next = new GameplayLevel();
      next.id = 'step2';
      next.position = 3;
      snapshot.levels.push(next);
      snapshot.detail.totalLevels = 3;
      const vm = viewModel(new MinigameRepository(), true, () => {}, snapshot);
      expect(vm.minigameDock()?.action).assertEqual('replay');
      expect(vm.minigameDock()?.replayInField).assertFalse();

      config.allowReplay = false;
      expect(vm.minigameDock()?.action).assertEqual('none');
      next.question = snapshot.levels[0].question;
      expect(vm.minigameDock()?.action).assertEqual('next');
      expect(vm.minigameDock()?.replayInField).assertFalse();
      expect(vm.minigameDock()?.nextEnabled).assertTrue();

      config.allowReplay = true;
      expect(vm.minigameDock()?.action).assertEqual('next');
      expect(vm.minigameDock()?.replayInField).assertTrue();
      vm.minigame.busy = true;
      expect(vm.minigameDock()?.action).assertEqual('next');
      expect(vm.minigameDock()?.nextEnabled).assertFalse();
      expect(vm.minigameDock()?.launchEnabled).assertFalse();
      vm.minigame.busy = false;
      vm.nextQuestion();
      expect(vm.currentLevel()?.id).assertEqual(next.id);
      expect(vm.minigameDock()).assertNull();
      vm.leave();
    });

    it('rejectsMissingOrIncompatibleMinigameConfigurationAndRecord', 0, () => {
      const invalid: string[] = [
        MINIGAME_ACTIVE.replace(',"minigame":' + MINIGAME_CONFIG, ''),
        MINIGAME_ACTIVE.replace(MINIGAME_ENTRY, MINIGAME_ENTRY + '?debug=1'),
        MINIGAME_ACTIVE.replace('"slug":"star-pulse"', '"slug":"other-game"'),
        MINIGAME_ACTIVE.replace('"versionHash":"0123456789"', '"versionHash":"9876543210"'),
        MINIGAME_ACTIVE.replace('"judgeMode":"score"', '"judgeMode":"other"'),
        MINIGAME_ACTIVE.replace('"minScore":42', '"minScore":null'),
        MINIGAME_ACTIVE.replace('"bgmPolicy":"pause_host"', '"bgmPolicy":"mute"'),
        MINIGAME_ACTIVE.replace('"orientation":"landscape"', '"orientation":"horizontal"'),
        MINIGAME_ACTIVE.replace('"hasPenalty":true', '"hasPenalty":"true"'),
        MINIGAME_ACTIVE.replace('"gameConfig":{"stars":[1,2],"mode":"练习"}', '"gameConfig":[]'),
        MINIGAME_ACTIVE.replace('"stars":[1,2]', '"stars":[1e309,2]'),
        MINIGAME_COMPLETED.replace('"stats":{"星数":6,"评级":"良好"}', '"stats":{"bad":true}')
      ];
      invalid.forEach((body: string) => contractFailure(() => { decodeGameplay(body); }));
      expect(decodeGameplay(GAMEPLAY_STARTED_JSON.replace('"kind":"text"', '"kind":"text","minigame":null'))
        .levels[0].question?.minigame).assertNull();
    });

    it('validatesDiscriminatedStartAndOptionalAnswerReceiptFields', 0, () => {
      const start = decodeMinigameStart(MINIGAME_START);
      expect(start.mode).assertEqual('play');
      expect(start.attemptToken).assertEqual('fake-ticket');
      expect(start.expiresAt).assertEqual('2026-12-04T07:00:00Z');
      const replay = decodeMinigameStart(MINIGAME_REPLAY);
      expect(replay.mode).assertEqual('replay');
      expect(replay.attemptToken).assertNull();
      expect(replay.expiresAt).assertNull();
      const invalid: string[] = [
        MINIGAME_START.replace('"play"', '"preview"'), MINIGAME_START.replace('"fake-ticket"', '"   "'),
        MINIGAME_START.replace('"2026-12-04T07:00:00Z"', '"2026-12-04T04:00:00Z"'),
        MINIGAME_START.replace('"2026-12-04T05:00:01Z"', '"2026-02-30T05:00:01Z"'),
        MINIGAME_REPLAY.replace('"attemptToken":null', '"attemptToken":"fake-ticket"'),
        MINIGAME_REPLAY.replace('"expiresAt":null', '"expiresAt":"2026-12-04T07:00:00Z"')
      ];
      invalid.forEach((body: string) => contractFailure(() => { decodeMinigameStart(body); }));
      const body = gameplayAnswerFixture('incorrect', MINIGAME_ACTIVE, GAMEPLAY_PLAYER_50_JSON, 0);
      expect(decodeGameplayAnswer(body).nextAttemptToken).assertEqual('');
      const next = body.replace('"xpDelta"', '"rejectedReason":"MIN_DURATION_NOT_MET","nextAttemptToken":"new","xpDelta"');
      expect(decodeGameplayAnswer(next).rejectedReason).assertEqual('MIN_DURATION_NOT_MET');
      expect(decodeGameplayAnswer(next).nextAttemptToken).assertEqual('new');
      contractFailure(() => { decodeGameplayAnswer(next.replace('"nextAttemptToken":"new"', '"nextAttemptToken":false')); });
      contractFailure(() => { decodeGameplayAnswer(next.replace('"incorrect"', '"correct"')); });
    });

    it('retriesStartAndSubmissionWithTheOriginalCommandsAndCachesGameReceipts', 0, async () => {
      const repository = new MinigameRepository();
      const vm = viewModel(repository);
      repository.startFailure = new GameFailure('TIMEOUT', '暂时超时');
      await vm.startMinigame('play');
      expect(vm.minigame.error).assertEqual('暂时超时');
      repository.startFailure = null;
      await vm.startMinigame('play');
      expect(repository.launches[0]).assertEqual(repository.launches[1]);
      const replies: string[] = [];
      const session = ready(vm, replies);
      repository.answerFailure = new GameFailure('NETWORK_ERROR', '连接暂时中断');
      submit(session, 'first', true);
      await wait();
      repository.answerFailure = null;
      repository.nextAnswer = Promise.resolve(settlement('incorrect'));
      submit(session, 'second', false);
      await wait();
      expect(repository.submissions[0].requestId).assertEqual(repository.submissions[1].requestId);
      expect(repository.submissions[0].input).assertEqual(repository.submissions[1].input);
      expect(repository.submissions[1].input.attemptToken).assertEqual('fake-ticket');
      expect(repository.submissions[1].input.outcome).assertEqual('passed');
      submit(session, 'second', false);
      expect(repository.submissions.length).assertEqual(2);
      expect(replies[replies.length - 1].includes('"result":"incorrect"')).assertTrue();
      submit(session, 'first', true);
      expect(repository.submissions.length).assertEqual(2);
      expect(replies[replies.length - 1].includes('"requestId":"first"')).assertTrue();
      vm.leave();
    });

    it('keepsCapableGamesOpenRotatesTheTokenAndClearsTheCooldownWithoutNativeError', 0, async () => {
      const repository = new MinigameRepository();
      const accepted: Player[] = [];
      const vm = viewModel(repository, false, (player: Player) => { accepted.push(player); });
      await vm.startMinigame('play');
      const replies: string[] = [];
      const session = ready(vm, replies);
      const wrong = settlement('incorrect');
      wrong.assignment.levels[1].cooldownUntil = new Date(Date.now() + 180).toISOString();
      repository.nextAnswer = Promise.resolve(wrong);
      submit(session, 'round-one', false);
      await wait();
      expect(vm.minigame.session === session).assertTrue();
      expect(vm.currentLevel()?.wrongCount).assertEqual(1);
      expect(accepted.length).assertEqual(1);
      expect(vm.answerJudgment).assertNull();
      expect(replies[0].includes('"hostWillClose":false')).assertTrue();
      submit(session, 'too-early', false);
      expect(replies[replies.length - 1].includes('"reason":"COOLING_DOWN"')).assertTrue();
      expect(repository.submissions.length).assertEqual(1);
      await wait(240);
      expect(replies[replies.length - 1].includes('"cooldownUntil":null')).assertTrue();
      repository.nextAnswer = Promise.resolve(settlement('correct'));
      submit(session, 'next-round', true);
      await wait();
      expect(repository.submissions[1].input.attemptToken).assertEqual('rotated-ticket');
      vm.leave();
    });

    it('returnsToNativeFeedbackForUnsupportedCooldownAndForLockedRounds', 0, async () => {
      for (let index = 0; index < 2; index++) {
        const repository = new MinigameRepository();
        const vm = viewModel(repository);
        await vm.startMinigame('play');
        const replies: string[] = [];
        const session = ready(vm, replies, index === 1);
        const wrong = settlement('incorrect');
        wrong.assignment.levels[1].locked = index === 1;
        wrong.assignment.levels[1].cooldownUntil = new Date(Date.now() + 5000).toISOString();
        repository.nextAnswer = Promise.resolve(wrong);
        submit(session, 'round-one', false);
        await wait();
        expect(replies[0].includes('"hostWillClose":true')).assertTrue();
        expect(vm.answerJudgment).assertNull();
        await wait(160);
        expect(vm.minigame.session).assertNull();
        expect(vm.answerJudgment?.correct).assertFalse();
        expect(vm.blockedReason().includes(index === 1 ? '锁定' : '距离再次尝试')).assertTrue();
        vm.leave();
      }
    });

    it('keepsBasicGamesOpenForUnpenalizedIncorrectRounds', 0, async () => {
      const repository = new MinigameRepository();
      const vm = viewModel(repository);
      await vm.startMinigame('play');
      const replies: string[] = [];
      const session = ready(vm, replies, false);
      const wrong = settlement('incorrect');
      wrong.assignment.levels[1].cooldownUntil = '';
      wrong.assignment.levels[1].locked = false;
      repository.nextAnswer = Promise.resolve(wrong);
      submit(session, 'round-one', false);
      await wait();
      expect(replies[0].includes('"hostWillClose":false')).assertTrue();
      expect(vm.minigame.session === session).assertTrue();
      expect(vm.answerJudgment).assertNull();
      repository.nextAnswer = Promise.resolve(settlement('correct'));
      submit(session, 'round-two', true);
      await wait();
      expect(repository.submissions[1].input.attemptToken).assertEqual('rotated-ticket');
      vm.leave();
    });

    it('settlesNativeBurstExperienceAndRankAfterTheHostCloses', 0, async () => {
      const repository = new MinigameRepository();
      const accepted: Player[] = [];
      const vm = viewModel(repository, false, (player: Player) => { accepted.push(player); }, singleGame(entrySnapshot()));
      const result = settlement('correct');
      singleGame(result.assignment);
      repository.nextAnswer = Promise.resolve(result);
      await vm.startMinigame('play');
      const replies: string[] = [];
      const session = ready(vm, replies);
      submit(session, 'win', true);
      await wait();
      expect(replies[0].includes('"result":"correct"')).assertTrue();
      expect(vm.answerBurst).assertNull();
      await wait(160);
      const burst = vm.answerBurst;
      expect(vm.minigame.session).assertNull();
      expect(vm.answerJudgment?.correct).assertTrue();
      expect(burst?.xpDelta).assertEqual(50);
      expect(accepted[0].totalXp).assertEqual(100);
      if (burst !== null) { vm.finishAnswerBurst(burst, false); }
      expect(vm.rankUp?.name).assertEqual('同行');
      vm.leave();
    });

    it('reusesTheNativeAutomaticClueAndFinalePipeline', 0, async () => {
      for (let index = 0; index < 2; index++) {
        const repository = new MinigameRepository();
        const vm = viewModel(repository);
        await vm.startMinigame('play');
        const result = settlement('correct');
        const clue = new GameplayClue();
        clue.id = 'unlocked-clue';
        clue.kind = 'text';
        clue.trigger = 'level_completed';
        clue.sessionLevel = 'step1';
        const effect = new GameplayEffect();
        effect.clueId = clue.id;
        effect.autoPlay = true;
        result.assignment.clues = [clue];
        result.effects = [effect];
        result.effectsProvided = true;
        result.assignment.presentation.completionStyle = index === 0 ? 'normal' : 'finale';
        repository.nextAnswer = Promise.resolve(result);
        submit(ready(vm, []), 'win', true);
        await wait(160);
        expect(vm.minigame.session).assertNull();
        if (index === 0) {
          const burst = vm.answerBurst;
          expect(burst?.continuation).assertEqual('clues');
          expect(burst?.xpDelta).assertEqual(50);
          expect(vm.automaticClue).assertNull();
          if (burst !== null) { vm.finishAnswerBurst(burst, true); }
        }
        expect(vm.answerBurst).assertNull();
        if (index === 0) { expect(vm.automaticClue?.id).assertEqual(clue.id); } else {
          expect(vm.finaleStage).assertEqual('notice');
        }
        vm.leave();
      }
    });

    it('replaysWithoutStartingOrWritingAndHandlesBackBeforeGameplay', 0, async () => {
      const repository = new MinigameRepository();
      const accepted: Player[] = [];
      const vm = viewModel(repository, true, (player: Player) => { accepted.push(player); });
      await vm.startMinigame('replay');
      const replies: string[] = [];
      const session = ready(vm, replies);
      submit(session, 'lose', false);
      expect(replies[0].includes('"hostWillClose":false')).assertTrue();
      submit(session, 'win', true);
      expect(replies[1].includes('"result":"already_completed"')).assertTrue();
      expect(replies[1].includes('"hostWillClose":true')).assertTrue();
      await wait(160);
      expect(vm.minigame.session).assertNull();
      expect(repository.launches.length).assertEqual(0);
      expect(repository.submissions.length).assertEqual(0);
      expect(accepted.length).assertEqual(0);
      expect(vm.answerBurst).assertNull();
      await vm.startMinigame('replay');
      expect(vm.minigame.session?.requestExit()).assertTrue();
      expect(vm.minigame.session).assertNull();
      vm.leave();
    });

    it('resetsCustomExitAcrossLoadFailureRetryAndClose', 0, async () => {
      const vm = viewModel(new MinigameRepository());
      await vm.startMinigame('play');
      const session = activeSession(vm);
      expect(session.status).assertEqual('loading');
      expect(session.customExit).assertFalse();
      let releases = 0;
      session.attach(() => {}, () => { releases++; });
      declareReady(session, true, true);
      expect(session.customExit).assertTrue();
      declareReady(session, true, false);
      expect(session.customExit).assertTrue();
      session.fail();
      expect(session.status).assertEqual('failed');
      expect(session.customExit).assertFalse();
      expect(releases).assertEqual(1);
      session.retryLoad();
      expect(session.status).assertEqual('loading');
      expect(session.customExit).assertFalse();
      declareReady(session, true);
      expect(session.customExit).assertFalse();
      session.fail();
      session.retryLoad();
      declareReady(session, true, true);
      session.close();
      expect(session.customExit).assertFalse();
      expect(vm.minigame.session).assertNull();
      vm.leave();
    });

    it('gatesJsapiAndKeepsPlayConfirmationOpenAcrossRepeatedGameRequests', 0, async () => {
      const repository = new MinigameRepository();
      const vm = viewModel(repository);
      await vm.startMinigame('play');
      const session = activeSession(vm);
      const replies: string[] = [];
      session.attach((message: string) => { replies.push(message); }, () => {});
      callJsapi(session, 'loading');
      expect(replies[0].includes('"requestId":"loading","ok":false,"error":{"code":"NOT_READY"')).assertTrue();
      expect(session.status).assertEqual('loading');
      expect(session.confirming).assertFalse();
      declareReady(session, true, true);
      callJsapi(session, 'invalid-params', 'ui.requestExit', { 'skipConfirm': true });
      expect(replies[1].includes('"requestId":"invalid-params","ok":false,"error":{"code":"INVALID_PARAMS"'))
        .assertTrue();
      callJsapi(session, 'missing', 'ui.other');
      expect(replies[2].includes('"requestId":"missing","ok":false,"error":{"code":"METHOD_NOT_FOUND"')).assertTrue();
      expect(session.confirming).assertFalse();
      for (const id of ['first-exit', 'second-exit']) {
        callJsapi(session, id);
        expect(replies[replies.length - 1]).assertEqual('{"type":"host:jsapiResponse","requestId":"' + id +
          '","ok":true,"data":{"outcome":"confirm_shown"}}');
        expect(session.confirming).assertTrue();
      }
      receive(session, '{"type":"game:event","payload":{"name":"exit_requested"}}');
      expect(session.confirming).assertTrue();
      expect(session.requestExit()).assertTrue();
      expect(session.confirming).assertFalse();
      expect(vm.minigame.session === session).assertTrue();
      expect(repository.submissions.length).assertEqual(0);
      vm.leave();
    });

    it('acknowledgesReplayJsapiExitBeforeClosingAndRejectsRequestsDuringClose', 0, async () => {
      const repository = new MinigameRepository();
      const vm = viewModel(repository, true);
      await vm.startMinigame('replay');
      const session = activeSession(vm);
      const replies: string[] = [];
      let released = false;
      session.attach((message: string) => { replies.push(message); }, () => { released = true; });
      declareReady(session, false, true);
      callJsapi(session, 'replay-exit');
      expect(replies[0]).assertEqual('{"type":"host:jsapiResponse","requestId":"replay-exit","ok":true,' +
        '"data":{"outcome":"closed"}}');
      expect(session.confirming).assertFalse();
      expect(released).assertFalse();
      callJsapi(session, 'closing');
      expect(replies[1].includes('"requestId":"closing","ok":false,"error":{"code":"DISALLOWED"')).assertTrue();
      receive(session, '{"type":"game:event","payload":{"name":"exit_requested"}}');
      expect(released).assertFalse();
      await wait(160);
      expect(released).assertTrue();
      expect(session.customExit).assertFalse();
      expect(vm.minigame.session).assertNull();
      expect(repository.submissions.length).assertEqual(0);
      vm.leave();
    });

    it('confirmsReadyPlayExitAndDiscardsLateStartOrSettlementAcrossOwnershipChanges', 0, async () => {
      const repository = new MinigameRepository();
      const vm = viewModel(repository);
      const start = new Deferred<GameplayMinigameStartResult>();
      repository.nextStart = start.response;
      const launch = vm.startMinigame('play');
      expect(vm.minigameLaunching).assertTrue();
      vm.leave();
      start.resolve(minigameTicket());
      await launch;
      expect(vm.minigame.session).assertNull();
      expect(vm.restoreFromBriefing(entrySnapshot())).assertTrue();
      await vm.startMinigame('play');
      const replies: string[] = [];
      const session = ready(vm, replies);
      receive(session, '{"type":"game:event","payload":{"name":"exit_requested"}}');
      expect(session.confirming).assertTrue();
      expect(session.requestExit()).assertTrue();
      expect(session.confirming).assertFalse();
      const answer = new Deferred<GameplayAnswerResult>();
      repository.nextAnswer = answer.response;
      submit(session, 'pending', true);
      vm.bindOwner('another-player');
      expect(repository.submissions[0].cancellation?.cancelled).assertTrue();
      answer.resolve(settlement('correct'));
      await wait(160);
      expect(replies.length).assertEqual(0);
      expect(vm.snapshot).assertNull();
      expect(vm.answerBurst).assertNull();
    });

    it('mockIssuesAndRotatesTicketsAndReplaysIdempotentReceipts', 0, async () => {
      const config = entrySnapshot().levels[1].question?.minigame ?? null;
      const repository = new MockGameRepository(0, config);
      await repository.login('alice', 'Starward1234');
      await repository.changePassword('Starward1234', 'NewStarward1234', 'NewStarward1234');
      await repository.startAssignment('assignment1', 'start-fixture');
      await repository.answerAssignment('assignment1', 'step0', '星辰大海', 'text-fixture');
      const start = await repository.startMinigameAttempt('assignment1', 'step1', 'start-game');
      expect(start.mode).assertEqual('play');
      const same = await repository.startMinigameAttempt('assignment1', 'step1', 'start-game');
      expect(same.attemptToken).assertEqual(start.attemptToken);
      const input = minigameInput();
      input.attemptToken = start.attemptToken ?? '';
      input.score = 2;
      const wrong = await repository.answerMinigameAssignment('assignment1', 'step1', input, 'wrong');
      const sameWrong = await repository.answerMinigameAssignment('assignment1', 'step1', input, 'wrong');
      expect(sameWrong.nextAttemptToken).assertEqual(wrong.nextAttemptToken);
      input.attemptToken = wrong.nextAttemptToken;
      input.score = 66;
      const passed = await repository.answerMinigameAssignment('assignment1', 'step1', input, 'passed');
      expect(passed.result).assertEqual('correct');
      expect(passed.player.totalXp).assertEqual(100);
      expect(passed.assignment.levels[1].lastSubmissionMeta?.score).assertEqual(66);
      expect((await repository.startMinigameAttempt('assignment1', 'step1', 'replay')).attemptToken).assertNull();
    });
  });
}
