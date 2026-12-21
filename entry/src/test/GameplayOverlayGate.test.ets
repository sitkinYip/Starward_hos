import { UIContext } from '@kit.ArkUI';
import { describe, expect, it } from '@ohos/hypium';
import { GameNotification } from '../main/ets/business/GameNotification';
import { GameplayAnswerResult, GameplayClue, GameplayContentBlock, GameplaySnapshot } from '../main/ets/business/GameplayModels';
import { decodeGameplay } from '../main/ets/data/GameplayDecoder';
import { UnavailableGameRepository } from '../main/ets/data/UnavailableGameRepository';
import { AssignmentAtmosphereState } from '../main/ets/features/AssignmentAtmosphereState';
import { GameplayViewModel } from '../main/ets/features/GameplayViewModel';
import { JourneyNotificationsViewModel } from '../main/ets/features/JourneyNotificationsViewModel';
import { GameplayBackActions, GameplayDialogExposure, GameplayMediaExposure, GameplayOverlayGate } from
  '../main/ets/features/gameplay/GameplayOverlayGate';
import { GameplayPageInputs, GameplaySheet } from '../main/ets/features/gameplay/GameplayPageInputs';
import { GameplayPageCoordinator } from '../main/ets/features/gameplay/GameplayPageCoordinator';
import { buildQuestionNavigationItems, choicePopupStatus } from '../main/ets/features/gameplay/GameplayQuestionProjection';
import { GameplayAnswerBurst, GameplayAnswerJudgment } from '../main/ets/features/gameplay/GameplayTypes';
import { QuestionImageCache } from '../main/ets/platform/media/QuestionImageCache';
import { StarwardImageViewerState } from '../main/ets/ui/media/StarwardImageViewerState';
import { StarwardVideoViewerState } from '../main/ets/ui/media/StarwardVideoViewer';
import { StarwardModalBackdropState } from '../main/ets/ui/primitives/StarwardGlassBackdrop';
import { GAMEPLAY_CHOICE_JSON, GAMEPLAY_COMPLETED_JSON, GAMEPLAY_STARTED_JSON } from './fixtures/GameplayFixture';
import { MINIGAME_ACTIVE, MINIGAME_COMPLETED } from './fixtures/MinigameFixture';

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
  writes: number = 0;
  submitted: string = '';

  constructor() { super('测试不发送请求'); }

  async gameplay(id: string): Promise<GameplaySnapshot> { return decodeGameplay(GAMEPLAY_STARTED_JSON); }

  async answerAssignment(id: string, levelId: string, answer: string, requestId: string): Promise<GameplayAnswerResult> {
    this.writes++;
    this.submitted = answer;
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

  constructor(body: string = GAMEPLAY_CHOICE_JSON, index: number = 0) {
    const snapshot = decodeGameplay(body);
    this.inputs.playerId = snapshot.detail.player;
    this.inputs.viewportWidth = 376;
    this.inputs.viewportHeight = 742;
    this.inputs.journeyPollingAllowed = true;
    this.play.bindOwner(this.inputs.playerId);
    this.play.snapshot = snapshot;
    this.play.now = Date.parse(snapshot.detail.serverTime);
    this.play.activeIndex = index;
    this.play.visible = true;
    this.journey.bindOwner(this.inputs.playerId);
    this.journey.gameplayReady = true;
  }

  page(context?: UIContext): GameplayPageCoordinator {
    const scene = new GameplayPageCoordinator({
      play: () => this.play, journey: () => this.journey,
      atmosphere: (): AssignmentAtmosphereState => { throw new Error('看图时不应调用场次氛围'); },
      uiContext: (): UIContext => {
        if (context) { return context; }
        throw new Error('看图时不应操作底页窗口');
      },
      modalBackdrop: () => new StarwardModalBackdropState(), openNarrative: () => {},
      openNarrativeClue: () => false, openJourneyLink: () => false, celebrationBackdropChanged: () => {},
      profilePollingChanged: () => {}
    }, { clue: () => {}, rank: () => {}, completion: () => {} }, () => 0);
    scene.inputs.playerId = this.inputs.playerId;
    scene.inputs.viewportWidth = this.inputs.viewportWidth;
    scene.inputs.viewportHeight = this.inputs.viewportHeight;
    scene.inputs.journeyPollingAllowed = true;
    return scene;
  }

  offerJourney(): GameNotification {
    const note = new GameNotification('journey-1', '旅途来信', '', '', '', '', '', '');
    this.journey.entries = [note];
    return note;
  }
}

export default function gameplayOverlayGateTests(): void {
  describe('GameplayPageCoordinator', () => {
    it('opensPromptedChoicesInsteadOfSubmittingAnEmptyOrInvalidDraft', 0, () => {
      const f = new GateFixture(GAMEPLAY_CHOICE_JSON, 1);
      const scene = f.page(new UIContext());
      for (const draft of ['', '失效选项']) {
        f.play.draftAnswer = draft;
        f.play.answerToast.show('旧校验提示', 'validation');
        scene.performComposerAction('submit');
        expect(f.repository.writes).assertEqual(0);
        expect(f.play.answerToast.current).assertNull();
        expect(scene.dialogs.sheet).assertEqual('choice');
        expect(scene.dialogs.sheetVisible).assertTrue();
        expect(scene.dialogs.choicePrompted).assertTrue();
        expect(choicePopupStatus(f.play.currentLevel(), draft, f.play.answerEditable(), scene.dialogs.choicePrompted))
          .assertEqual('请先选择一个选项');
        expect(scene.handleBack()).assertTrue();
        expect(scene.dialogs.choicePrompted).assertFalse();
        scene.dialogs.openGameplaySheet('choice');
        expect(scene.dialogs.sheetVisible).assertTrue();
        expect(scene.dialogs.choicePrompted).assertFalse();
        expect(choicePopupStatus(f.play.currentLevel(), draft, f.play.answerEditable(), scene.dialogs.choicePrompted))
          .assertEqual('请选择一个选项');
        scene.dialogs.dismissChoicePopup(scene.dialogs.sheetRevision);
      }
    });

    it('fillsTheDraftAndClosesBeforeTheNextSubmitSendsOneChoice', 0, () => {
      const f = new GateFixture(GAMEPLAY_CHOICE_JSON, 1);
      const scene = f.page(new UIContext());
      scene.performComposerAction('submit');
      scene.dialogs.chooseOption('失效选项');
      expect(scene.dialogs.choicePrompted).assertTrue();
      scene.dialogs.chooseOption('B');
      expect(f.play.draftAnswer).assertEqual('B');
      expect(scene.dialogs.sheet).assertNull();
      expect(scene.dialogs.choicePrompted).assertFalse();
      expect(f.repository.writes).assertEqual(0);
      scene.performComposerAction('submit');
      expect(f.repository.writes).assertEqual(1);
      expect(f.repository.submitted).assertEqual('B');
      expect(scene.dialogs.sheet).assertNull();
      f.play.leave();
    });

    it('retainsTheValidationToastForEmptyText', 0, () => {
      const f = new GateFixture(GAMEPLAY_STARTED_JSON);
      const scene = f.page();
      scene.performComposerAction('submit');
      expect(f.play.answerToast.current?.message).assertEqual('请先输入或选择答案。');
      expect(scene.dialogs.sheet).assertNull();
      expect(scene.dialogs.choicePrompted).assertFalse();
      expect(f.repository.writes).assertEqual(0);
      f.play.leave();
    });

    it('doesNotPromptForCoveredOrBlockedChoices', 0, () => {
      const f = new GateFixture(GAMEPLAY_CHOICE_JSON, 1);
      const scene = f.page();
      const level = f.play.currentLevel();
      if (!level) { throw new Error('缺少选择测试题'); }
      scene.media.viewer.visible = true;
      scene.performComposerAction('submit');
      scene.media.viewer.visible = false;
      scene.media.viewer.closing = true;
      scene.performComposerAction('submit');
      scene.media.viewer.closing = false;
      f.play.submitting = true;
      scene.performComposerAction('submit');
      f.play.submitting = false;
      level.locked = true;
      scene.performComposerAction('submit');
      level.locked = false;
      level.cooldownUntil = new Date(f.play.now + 2000).toISOString();
      scene.performComposerAction('submit');
      expect(scene.dialogs.sheetRevision).assertEqual(0);
      expect(scene.dialogs.choicePrompted).assertFalse();
      expect(f.play.answerToast.current).assertNull();
      expect(f.repository.writes).assertEqual(0);
    });
  });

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

    it('keepsTheDocksBehindImagesWhileBlockingInteractionAndAutomaticPresentation', 0, async () => {
      const f = new GateFixture();
      const note = f.offerJourney();
      await f.journey.closeRouteNote(f.play.snapshot?.detail.id ?? '', note.id, false);
      for (const closing of [false, true]) {
        f.media.viewer.visible = !closing;
        f.media.viewer.closing = closing;
        expect(f.gate.imageCoverVisible()).assertTrue();
        expect(f.gate.showBgmControl(true, 60)).assertTrue();
        expect(f.gate.showCombinationLauncher(true)).assertTrue();
        expect(f.gate.showJourneyLauncher(60)).assertTrue();
        expect(f.gate.questionInteractionReady(true)).assertFalse();
        expect(f.gate.gameplayOverlayReady(true, true)).assertFalse();
        expect(f.gate.journeyPresentationReady()).assertFalse();
        expect(f.gate.inlineVideoBlocked()).assertTrue();
        expect(f.gate.answerMotionEnabled()).assertFalse();
      }
      f.media.viewer.closing = false;
      expect(f.gate.questionInteractionReady()).assertTrue();
      expect(f.gate.journeyPresentationReady()).assertTrue();
      for (const closing of [false, true]) {
        f.media.videoViewer.visible = !closing;
        f.media.videoViewer.closing = closing;
        expect(f.gate.showBgmControl(true, 60)).assertFalse();
        expect(f.gate.showCombinationLauncher(true)).assertFalse();
        expect(f.gate.showJourneyLauncher(60)).assertFalse();
      }
    });

    it('keepsNavigationFeedbackAndDockAppearanceWithoutAuthorizingCoveredActions', 0, () => {
      const f = new GateFixture();
      const scene = f.page();
      const current = f.play.currentLevel();
      if (!current?.question || !f.play.snapshot) { throw new Error('缺少题目'); }
      const image = new GameplayContentBlock();
      image.imageUrl = 'https://media.example/question.jpg';
      image.hint = '提示';
      const video = new GameplayContentBlock();
      video.videoUrl = 'https://media.example/question.mp4';
      current.question.content = [image, video];
      const nextId = f.play.snapshot.levels[1].id;
      scene.scroll.trackQuestionPosition(scene.positionKey());
      scene.scroll.questionSwiperSettled(current.id, current.id, scene.positionKey());
      expect(scene.questionPositionReady()).assertTrue();
      expect(scene.profilePollingReady()).assertTrue();
      expect(scene.clues.automaticClueReady()).assertTrue();
      f.play.answerToast.show('请输入答案', 'validation');
      try {
        for (const closing of [false, true]) {
          scene.media.viewer.visible = !closing;
          scene.media.viewer.closing = closing;
          expect(buildQuestionNavigationItems(f.play, scene.gate.questionPresentationReady())[1].enabled).assertTrue();
          expect(scene.gate.questionMediaPresentationReady()).assertTrue();
          expect(scene.gate.questionMediaReady()).assertFalse();
          expect(scene.composerView.action).assertEqual('next');
          expect(scene.composerView.actionEnabled).assertTrue();
          expect(scene.visibleAnswerToast()?.message).assertEqual('请输入答案');
          expect(scene.questionPositionReady()).assertFalse();
          expect(scene.questionPollingReady()).assertFalse();
          expect(scene.profilePollingReady()).assertFalse();
          expect(scene.clues.automaticClueReady()).assertFalse();
          scene.selectQuestion(1);
          expect(scene.selectSwipedQuestion(nextId)).assertFalse();
          scene.performComposerAction('next');
          expect(f.play.activeIndex).assertEqual(0);
          scene.dialogs.openGameplaySheet('hint');
          expect(scene.dialogs.sheet).assertNull();
          scene.media.openImages(0, 0);
          scene.media.openQuestionVideo(current.id, 1);
          scene.media.openQuestionLegacyMedia(current.id, 0, false, 0);
          expect(scene.media.viewer.sessionId).assertEqual(0);
          expect(scene.media.videoViewer.visible).assertFalse();
        }
        scene.media.viewer.closing = false;
        expect(scene.questionPositionReady()).assertTrue();
        expect(scene.questionPollingReady()).assertTrue();
        expect(scene.profilePollingReady()).assertTrue();
        expect(scene.gate.questionMediaReady()).assertTrue();
        scene.performComposerAction('next');
        expect(f.play.activeIndex).assertEqual(1);
      } finally {
        f.play.answerToast.clear();
      }
    });

    it('blocksClueCombinationAndJourneyLaunchersWhileKeepingThemVisible', 0, async () => {
      const f = new GateFixture(GAMEPLAY_COMPLETED_JSON);
      const scene = f.page();
      const snapshot = f.play.snapshot;
      if (!snapshot) { throw new Error('缺少已完成场次'); }
      const clue = new GameplayClue();
      clue.id = 'ordinary';
      clue.kind = 'text';
      clue.sessionLevel = snapshot.levels[0].id;
      const combination = new GameplayClue();
      combination.id = 'combination';
      combination.kind = 'text';
      combination.trigger = 'session_completed';
      snapshot.clues = [clue, combination];
      const note = f.offerJourney();
      await f.journey.closeRouteNote(snapshot.detail.id, note.id, false);
      for (const closing of [false, true]) {
        scene.media.viewer.visible = !closing;
        scene.media.viewer.closing = closing;
        expect(scene.showCombinationLauncher()).assertTrue();
        expect(scene.gate.showJourneyLauncher(60)).assertTrue();
        scene.clues.openClue(clue.id);
        scene.dialogs.openLatestCombination();
        scene.openManualJourney(note.id);
        expect(scene.dialogs.hasClueDialog()).assertFalse();
        expect(f.journey.routeArchive).assertNull();
      }
    });

    it('protectsDraftChoiceAndSubmitUntilImageDisappearance', 0, () => {
      for (const body of [GAMEPLAY_STARTED_JSON, GAMEPLAY_CHOICE_JSON]) {
        const f = new GateFixture(body, body === GAMEPLAY_CHOICE_JSON ? 1 : 0);
        const scene = f.page();
        const owner = scene.positionKey();
        scene.editAnswer(owner, 'B');
        expect(f.play.draftAnswer).assertEqual('B');
        for (const closing of [false, true]) {
          scene.media.viewer.visible = !closing;
          scene.media.viewer.closing = closing;
          expect(scene.composerView.choiceEnabled).assertTrue();
          expect(scene.composerView.actionEnabled).assertTrue();
          expect(scene.composerView.editable).assertTrue();
          scene.editAnswer(owner, 'A');
          scene.dialogs.openGameplaySheet('choice');
          scene.performComposerAction('submit');
          expect(scene.dialogs.sheet).assertNull();
          expect(f.play.draftAnswer).assertEqual('B');
          expect(f.play.submitting).assertFalse();
          expect(f.repository.writes).assertEqual(0);
        }
        f.play.submitting = true;
        expect(scene.composerView.actionEnabled).assertFalse();
        expect(scene.composerView.editable).assertFalse();
        f.play.submitting = false;
        const level = f.play.currentLevel();
        if (!level) { throw new Error('缺少题目'); }
        level.cooldownUntil = new Date(f.play.now + 2000).toISOString();
        expect(scene.composerView.actionEnabled).assertFalse();
        expect(scene.composerView.editable).assertFalse();
        level.cooldownUntil = '';
        level.locked = true;
        expect(scene.composerView.actionEnabled).assertFalse();
        level.locked = false;
        scene.media.viewer.closing = false;
        scene.editAnswer(owner, 'A');
        expect(f.play.draftAnswer).assertEqual('A');
      }
    });

    it('keepsMinigameAppearanceButBlocksLaunchAndReplay', 0, () => {
      for (const body of [MINIGAME_ACTIVE, MINIGAME_COMPLETED]) {
        const f = new GateFixture(body, 1);
        const scene = f.page();
        for (const closing of [false, true]) {
          scene.media.viewer.visible = !closing;
          scene.media.viewer.closing = closing;
          expect(scene.composerView.actionEnabled).assertTrue();
          scene.performComposerAction(body === MINIGAME_ACTIVE ? 'launch' : 'replay');
          expect(f.play.minigameLaunching).assertFalse();
          expect(f.play.minigame.session).assertNull();
        }
        scene.inputs.minigameAccess = false;
        expect(scene.composerView.actionEnabled).assertFalse();
      }
    });

    it('keepsSheetMediaAppearanceButRetainsRealDisabledStates', 0, () => {
      const f = new GateFixture();
      f.media.viewer.visible = true;
      for (const sheet of ['hint', 'choice'] as GameplaySheet[]) {
        f.dialogs.sheet = sheet;
        f.dialogs.sheetVisible = true;
        expect(f.gate.questionMediaPresentationReady(sheet)).assertTrue();
        expect(f.gate.questionMediaReady(sheet)).assertFalse();
        expect(f.gate.questionPresentationReady()).assertFalse();
        f.dialogs.sheetOwnerCurrent = false;
        expect(f.gate.questionMediaPresentationReady(sheet)).assertFalse();
        f.dialogs.sheetOwnerCurrent = true;
      }
      f.dialogs.sheet = null;
      f.inputs.accountCovered = true;
      expect(f.gate.questionPresentationReady(true)).assertFalse();
      f.inputs.accountCovered = false;
      f.inputs.narrativeCovered = true;
      expect(f.gate.questionMediaPresentationReady()).assertFalse();
      f.inputs.narrativeCovered = false;
      f.media.videoViewer.visible = true;
      expect(f.gate.questionPresentationReady()).assertFalse();
      f.media.videoViewer.visible = false;
      f.media.videoViewer.closing = true;
      expect(f.gate.questionPresentationReady()).assertFalse();
      f.media.videoViewer.closing = false;
      f.play.minigame.busy = true;
      expect(f.gate.questionPresentationReady()).assertFalse();
      f.play.minigame.busy = false;
      expect(f.gate.questionPresentationReady()).assertTrue();
      f.offerJourney();
      expect(f.gate.displayedJourneyNotification()).assertNull();
      f.media.viewer.visible = false;
      expect(f.gate.displayedJourneyNotification()?.id).assertEqual('journey-1');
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
