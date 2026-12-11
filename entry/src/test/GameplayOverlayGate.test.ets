import { describe, expect, it } from '@ohos/hypium';
import { GameNotification } from '../main/ets/business/GameNotification';
import { GameplayAnswerResult, GameplayClue, GameplaySnapshot } from '../main/ets/business/GameplayModels';
import { decodeGameplay } from '../main/ets/data/GameplayDecoder';
import { UnavailableGameRepository } from '../main/ets/data/UnavailableGameRepository';
import { GameplayViewModel } from '../main/ets/features/GameplayViewModel';
import { JourneyNotificationsViewModel } from '../main/ets/features/JourneyNotificationsViewModel';
import { GameplayBackActions, GameplayDialogExposure, GameplayMediaExposure, GameplayOverlayGate } from
  '../main/ets/features/gameplay/GameplayOverlayGate';
import { GameplayPageInputs, GameplaySheet } from '../main/ets/features/gameplay/GameplayPageInputs';
import { GameplayAnswerBurst, GameplayAnswerJudgment } from '../main/ets/features/gameplay/GameplayTypes';
import { QuestionImageCache } from '../main/ets/platform/media/QuestionImageCache';
import { StarwardImageViewerState } from '../main/ets/ui/media/StarwardImageViewerState';
import { StarwardVideoViewerState } from '../main/ets/ui/media/StarwardVideoViewer';
import { GAMEPLAY_CHOICE_JSON, GAMEPLAY_STARTED_JSON } from './fixtures/GameplayFixture';

class DialogExposure implements GameplayDialogExposure {
  sheet: GameplaySheet | null = null;
  sheetVisible: boolean = false;
  textClue: Object | null = null;
  completionNotice: Object | null = null;
  rankNotice: Object | null = null;
  combinationSequenceActive: boolean = false;
  seenCompletionRevision: number = 0;
  sheetOwnerCurrent: boolean = true;

  gameplaySheetOwnerCurrent(): boolean { return this.sheetOwnerCurrent; }
}

class MediaExposure implements GameplayMediaExposure {
  readonly viewer: StarwardImageViewerState = new StarwardImageViewerState(new QuestionImageCache(() => 'fixture'));
  readonly videoViewer: StarwardVideoViewerState = new StarwardVideoViewerState();
  readonly inlineVideo: StarwardVideoViewerState = new StarwardVideoViewerState(true);
}

class GateRepository extends UnavailableGameRepository {
  receipt: GameplayAnswerResult | null = null;

  constructor() { super('测试不发送请求'); }

  async gameplay(id: string): Promise<GameplaySnapshot> { return decodeGameplay(GAMEPLAY_STARTED_JSON); }

  async answerAssignment(id: string, levelId: string, answer: string, requestId: string): Promise<GameplayAnswerResult> {
    return this.receipt ?? super.answerAssignment(id, levelId, answer, requestId);
  }
}

class GateFixture {
  readonly repository: GateRepository = new GateRepository();
  readonly inputs: GameplayPageInputs = new GameplayPageInputs();
  readonly play: GameplayViewModel = new GameplayViewModel(this.repository);
  readonly journey: JourneyNotificationsViewModel = new JourneyNotificationsViewModel(this.repository, () => {});
  readonly dialogs: DialogExposure = new DialogExposure();
  readonly media: MediaExposure = new MediaExposure();
  readonly gate: GameplayOverlayGate =
    new GameplayOverlayGate(this.inputs, () => this.play, () => this.journey, () => this.dialogs, this.media);

  constructor() {
    const snapshot = decodeGameplay(GAMEPLAY_CHOICE_JSON);
    this.inputs.playerId = snapshot.detail.player;
    this.inputs.viewportWidth = 376;
    this.inputs.viewportHeight = 742;
    this.inputs.journeyPollingAllowed = true;
    this.play.bindOwner(this.inputs.playerId);
    this.play.snapshot = snapshot;
    this.play.visible = true;
    this.journey.bindOwner(this.inputs.playerId);
    this.journey.gameplayReady = true;
  }

  offerJourney(): GameNotification {
    const note = new GameNotification('journey-1', '旅途来信', '', '', '', '', '', '');
    this.journey.entries = [note];
    return note;
  }
}

export default function gameplayOverlayGateTests(): void {
  describe('GameplayOverlayGate', () => {
    it('consumesBackInOrderBeforeDelegatingToTheJourney', 0, () => {
      const f = new GateFixture();
      const calls: string[] = [];
      const levelId: string = f.play.currentLevel()?.id ?? '';
      const burst = new GameplayAnswerBurst(1, f.play.imageOwnerKey(), levelId, false, 50, 1, 'manual', 3000);
      const judgment: GameplayAnswerJudgment = { levelId, correct: false, message: '再想一想' };
      f.play.answerBurst = burst;
      f.gate.incorrectAnswer = judgment;
      f.dialogs.sheet = 'hint';
      f.play.minigame.busy = true;
      let gameAcceptsBack: boolean = true;
      let mediaAcceptsBack: boolean = true;
      let journeyAcceptsBack: boolean = true;
      const actions: GameplayBackActions = {
        requestMinigameExit: () => {
          if (gameAcceptsBack) { calls.push('小游戏'); }
          return gameAcceptsBack;
        },
        resetMinigame: () => { calls.push('启动'); f.play.minigame.reset(); },
        closeClueMedia: () => {
          if (mediaAcceptsBack) { calls.push('媒体'); }
          return mediaAcceptsBack;
        },
        closeGameplaySheet: () => { calls.push('抽屉'); f.dialogs.sheet = null; },
        finishAnswerBurst: (current: GameplayAnswerBurst, advance: boolean) => {
          expect(current.id).assertEqual(burst.id);
          expect(advance).assertFalse();
          calls.push('答对');
          f.play.finishAnswerBurst(current, advance);
        },
        journeyBack: () => { calls.push('来信'); return journeyAcceptsBack; }
      };
      expect(f.gate.handleBack(actions)).assertTrue();
      expect(f.play.minigame.busy).assertTrue();
      gameAcceptsBack = false;
      expect(f.gate.handleBack(actions)).assertTrue();
      expect(f.play.minigame.busy).assertFalse();
      expect(f.gate.handleBack(actions)).assertTrue();
      expect(f.dialogs.sheet).assertEqual('hint');
      mediaAcceptsBack = false;
      expect(f.gate.handleBack(actions)).assertTrue();
      expect(f.gate.incorrectAnswer?.message).assertEqual(judgment.message);
      expect(f.gate.handleBack(actions)).assertTrue();
      expect(f.gate.incorrectAnswer).assertNull();
      expect(f.play.answerBurst?.id).assertEqual(burst.id);
      expect(f.gate.handleBack(actions)).assertTrue();
      expect(f.play.answerBurst).assertNull();
      expect(f.gate.handleBack(actions)).assertTrue();
      expect(calls.join(',')).assertEqual('小游戏,启动,媒体,抽屉,答对,来信');
      journeyAcceptsBack = false;
      expect(f.gate.handleBack(actions)).assertFalse();
    });

    it('backReleasesTheClueGateAndPreservesAdvanceAfterTheVideoEnds', 0, async () => {
      const f = new GateFixture();
      const result = new GameplayAnswerResult();
      result.result = 'correct';
      result.assignment = decodeGameplay(GAMEPLAY_CHOICE_JSON);
      result.player.id = result.assignment.detail.player;
      const answered = result.assignment.levels[0];
      answered.autoNext = true;
      const video = new GameplayClue();
      video.id = 'answer-video';
      video.kind = 'video';
      video.sessionLevel = answered.id;
      video.autoPlay = true;
      video.content.url = 'https://media.example/clue.mp4';
      result.assignment.clues = [video];
      f.repository.receipt = result;

      await f.play.open(result.assignment.detail.id);
      f.play.editAnswer('星辰大海');
      await f.play.submitAnswer();
      expect(f.gate.visibleAnswerBurst()?.continuation).assertEqual('clues');
      expect(f.play.automaticClue).assertNull();
      expect(f.gate.questionInteractionReady()).assertFalse();
      expect(f.gate.handleBack({
        requestMinigameExit: () => false, resetMinigame: () => {}, closeClueMedia: () => false,
        closeGameplaySheet: () => {}, finishAnswerBurst: (burst, advance) => f.play.finishAnswerBurst(burst, advance),
        journeyBack: () => false
      })).assertTrue();
      expect(f.gate.visibleAnswerBurst()).assertNull();
      expect(f.play.automaticClue === video).assertTrue();
      expect(f.gate.questionInteractionReady()).assertTrue();
      expect(f.play.activeIndex).assertEqual(0);
      f.play.finishAutomaticClue(video, true);
      expect(f.play.activeIndex).assertEqual(1);
      expect(f.play.automaticClue).assertNull();
      f.play.leave();
    });

    it('waitsForAccountNarrativeAndTheDisplayedJourneyNote', 0, async () => {
      const f = new GateFixture();
      const assignmentId: string = f.play.snapshot?.detail.id ?? '';
      expect(f.gate.questionInteractionReady()).assertTrue();
      f.inputs.accountCovered = true;
      expect(f.gate.questionInteractionReady(true)).assertFalse();
      expect(f.gate.minigameOwnerReady()).assertFalse();
      f.inputs.accountCovered = false;
      f.inputs.narrativeCovered = true;
      const note: GameNotification = f.offerJourney();
      expect(f.gate.displayedJourneyNotification()).assertNull();
      expect(f.gate.questionInteractionReady()).assertFalse();
      f.inputs.narrativeCovered = false;
      expect(f.gate.displayedJourneyNotification()?.id).assertEqual(note.id);
      expect(f.gate.questionInteractionReady()).assertFalse();
      expect(f.gate.inlineVideoBlocked()).assertTrue();
      await f.journey.closeRouteNote(assignmentId, note.id, false);
      expect(f.gate.questionInteractionReady()).assertTrue();
      expect(f.gate.inlineVideoBlocked()).assertFalse();
      f.journey.openRouteArchive(assignmentId, note.id);
      expect(f.gate.questionInteractionReady()).assertFalse();
      f.journey.clearRouteArchive();
      expect(f.gate.questionInteractionReady()).assertTrue();
    });

    it('honorsKeyboardSheetAndMediaClosingGates', 0, () => {
      const f = new GateFixture();
      f.inputs.keyboardVisible = true;
      expect(f.gate.questionInteractionReady()).assertFalse();
      expect(f.gate.questionInteractionReady(true)).assertTrue();
      f.dialogs.sheet = 'choice';
      f.dialogs.sheetVisible = true;
      expect(f.gate.questionMediaReady()).assertFalse();
      expect(f.gate.questionMediaReady('hint')).assertFalse();
      expect(f.gate.questionMediaReady('choice')).assertTrue();
      f.dialogs.sheetOwnerCurrent = false;
      expect(f.gate.questionMediaReady('choice')).assertFalse();
      f.dialogs.sheet = null;
      f.inputs.keyboardVisible = false;
      f.media.viewer.closing = true;
      expect(f.gate.questionInteractionReady()).assertFalse();
      f.media.viewer.closing = false;
      f.dialogs.completionNotice = new Object();
      expect(f.gate.questionInteractionReady()).assertFalse();
      f.dialogs.completionNotice = null;
      f.dialogs.rankNotice = new Object();
      expect(f.gate.questionInteractionReady()).assertFalse();
      f.dialogs.rankNotice = null;
      f.play.refreshing = true;
      expect(f.gate.interactionReady()).assertFalse();
      f.play.refreshing = false;
      expect(f.gate.questionInteractionReady()).assertTrue();
    });

    it('showsBgmOnlyWithRoomAndWithoutIncompatibleMediaOrInput', 0, () => {
      const f = new GateFixture();
      f.inputs.leftInset = 5;
      f.inputs.rightInset = 5;
      f.inputs.viewportWidth = 90;
      expect(f.gate.showBgmControl(false, 60)).assertFalse();
      expect(f.gate.showBgmControl(true, 60)).assertTrue();
      f.inputs.viewportWidth = 89;
      expect(f.gate.showBgmControl(true, 60)).assertFalse();
      f.inputs.viewportWidth = 90;
      f.media.inlineVideo.visible = true;
      expect(f.gate.showBgmControl(true, 60)).assertFalse();
      f.media.inlineVideo.visible = false;
      f.inputs.keyboardVisible = true;
      expect(f.gate.showBgmControl(true, 60)).assertFalse();
      f.inputs.keyboardVisible = false;
      expect(f.gate.showBgmControl(true, 663)).assertFalse();
    });

    it('gatesCombinationAndJourneyLaunchersOnTheirOwnPresentation', 0, async () => {
      const f = new GateFixture();
      expect(f.gate.showCombinationLauncher(false)).assertFalse();
      expect(f.gate.showCombinationLauncher(true)).assertTrue();
      f.play.finaleStage = 'combination';
      expect(f.gate.showCombinationLauncher(true)).assertFalse();
      f.play.finaleStage = 'idle';
      const note: GameNotification = f.offerJourney();
      expect(f.gate.showCombinationLauncher(true)).assertFalse();
      expect(f.gate.showJourneyLauncher(60)).assertFalse();
      await f.journey.closeRouteNote(f.play.snapshot?.detail.id ?? '', note.id, false);
      expect(f.gate.showCombinationLauncher(true)).assertTrue();
      expect(f.gate.showJourneyLauncher(60)).assertTrue();
      expect(f.gate.showJourneyLauncher(665)).assertFalse();
      f.inputs.accountCovered = true;
      expect(f.gate.showJourneyLauncher(60)).assertFalse();
      expect(f.gate.showCombinationLauncher(true)).assertFalse();
    });
  });
}
