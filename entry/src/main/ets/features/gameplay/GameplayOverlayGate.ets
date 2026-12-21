import { GameNotification } from '../../business/GameNotification';
import { GameplaySnapshot } from '../../business/GameplayModels';
import { QUEST_BGM_MARGIN, QUEST_BGM_SIZE } from '../../business/QuestBgmDock';
import { StarwardImageViewerState } from '../../ui/media/StarwardImageViewerState';
import { JOURNEY_LAUNCHER_SIZE } from '../../ui/primitives/StarwardJourneyLauncher';
import { StarwardVideoViewerState } from '../../ui/media/StarwardVideoViewer';
import { GameplayViewModel } from '../GameplayViewModel';
import { JourneyNotificationsViewModel } from '../JourneyNotificationsViewModel';
import { GameplayPageInputs, GameplaySheet } from './GameplayPageInputs';
import { clueDialogHeight, clueDialogWidth, foregroundTopInset } from './GameplayScrollCoordinator';
import { GameplayAnswerBurst, GameplayAnswerJudgment } from './GameplayTypes';

export interface GameplayDialogExposure {
  readonly sheet: GameplaySheet | null;
  readonly sheetVisible: boolean;
  readonly textClue: Object | null;
  readonly completionNotice: Object | null;
  readonly rankNotice: Object | null;
  readonly combinationSequenceActive: boolean;
  readonly seenCompletionRevision: number;
  gameplaySheetOwnerCurrent(): boolean;
}

export interface GameplayMediaExposure {
  readonly viewer: StarwardImageViewerState;
  readonly videoViewer: StarwardVideoViewerState;
  readonly inlineVideo: StarwardVideoViewerState;
}

export interface GameplayBackActions {
  requestMinigameExit: () => boolean;
  resetMinigame: () => void;
  closeClueMedia: () => boolean;
  closeGameplaySheet: () => void;
  finishAnswerBurst: (burst: GameplayAnswerBurst, advance: boolean) => void;
  journeyBack: () => boolean;
}

/** 统一答题页的交互条件和返回顺序，读取原始状态以保持 V2 依赖。 */
@ObservedV2
export class GameplayOverlayGate {
  @Trace recoveryVisible: boolean = false;
  @Trace incorrectAnswer: GameplayAnswerJudgment | null = null;
  private readonly inputs: GameplayPageInputs;
  private readonly playSource: () => GameplayViewModel;
  private readonly journeySource: () => JourneyNotificationsViewModel;
  private readonly dialogsSource: () => GameplayDialogExposure;
  private readonly media: GameplayMediaExposure;

  constructor(inputs: GameplayPageInputs, play: () => GameplayViewModel, journey: () => JourneyNotificationsViewModel,
    dialogs: () => GameplayDialogExposure, media: GameplayMediaExposure) {
    this.inputs = inputs;
    this.playSource = play;
    this.journeySource = journey;
    this.dialogsSource = dialogs;
    this.media = media;
  }

  private get play(): GameplayViewModel { return this.playSource(); }
  private get journey(): JourneyNotificationsViewModel { return this.journeySource(); }
  private get dialogs(): GameplayDialogExposure { return this.dialogsSource(); }

  interactionReady(): boolean {
    return this.play.minigame.session === null && !this.play.minigameLaunching &&
      !this.play.loading && !this.play.starting && !this.play.submitting && !this.play.refreshing;
  }

  gameplayOverlayReady(allowsKeyboard: boolean = false, allowsSheet: boolean = false): boolean {
    return !this.imageCoverVisible() && this.overlayBaseReady(allowsKeyboard, allowsSheet);
  }

  // 图片只是覆盖底页。绘制仍反映视频、业务禁用和其它弹层，操作另查图片的完整生命周期。
  private overlayBaseReady(allowsKeyboard: boolean = false, allowsSheet: boolean = false): boolean {
    return !this.inputs.accountCovered && !this.inputs.narrativeCovered && this.interactionReady() &&
      (allowsKeyboard || !this.inputs.keyboardVisible) && !this.recoveryVisible &&
      this.play.answerBurst === null && this.incorrectAnswer === null &&
      (allowsSheet || this.dialogs.sheet === null) && this.dialogs.textClue === null && !this.videoCoverVisible() &&
      !this.dialogs.combinationSequenceActive && this.dialogs.completionNotice === null && this.dialogs.rankNotice === null;
  }

  questionPresentationReady(allowsKeyboard: boolean = false): boolean {
    return this.overlayBaseReady(allowsKeyboard) && this.eligibleJourneyNotification() === null;
  }

  questionInteractionReady(allowsKeyboard: boolean = false): boolean {
    return this.gameplayOverlayReady(allowsKeyboard) && this.eligibleJourneyNotification() === null;
  }

  gameplayOwnerCurrent(): boolean {
    const snapshot: GameplaySnapshot | null = this.play.snapshot;
    return this.inputs.playerId.length > 0 && this.play.visible && this.play.error.length === 0 &&
      snapshot !== null && snapshot.detail.player === this.inputs.playerId && snapshot.detail.status !== 'cancelled';
  }

  minigameOwnerReady(): boolean {
    return this.inputs.minigameAccess && this.inputs.foreground && !this.inputs.accountCovered &&
      !this.inputs.narrativeCovered && this.gameplayOwnerCurrent();
  }

  questionMediaPresentationReady(fromSheet: GameplaySheet | null = null): boolean {
    return this.inputs.foreground && !this.inputs.accountCovered && this.play.automaticClue === null &&
      (fromSheet === null ? this.questionPresentationReady(true) : this.dialogs.sheet === fromSheet &&
      this.dialogs.sheetVisible && this.dialogs.gameplaySheetOwnerCurrent() && this.overlayBaseReady(true, true));
  }

  questionMediaReady(fromSheet: GameplaySheet | null = null): boolean {
    return !this.imageCoverVisible() && this.questionMediaPresentationReady(fromSheet);
  }

  isAnswerJudgmentCurrent(judgment: GameplayAnswerJudgment): boolean {
    return this.gameplayOwnerCurrent() && this.play.answerJudgment === judgment &&
      this.play.currentLevel()?.id === judgment.levelId;
  }

  incorrectAnswerVisible(): boolean {
    return this.incorrectAnswer !== null && this.isAnswerJudgmentCurrent(this.incorrectAnswer) &&
      this.inputs.foreground && !this.inputs.accountCovered && !this.inputs.narrativeCovered &&
      !this.inputs.keyboardVisible && !this.play.submitting && !this.recoveryVisible &&
      this.dialogs.sheet === null && this.inputs.viewportWidth > 40;
  }

  visibleAnswerBurst(): GameplayAnswerBurst | null {
    const burst: GameplayAnswerBurst | null = this.play.answerBurst;
    if (burst === null || this.play.automaticClue !== null || !this.inputs.foreground ||
      this.inputs.accountCovered || this.inputs.narrativeCovered ||
      this.inputs.keyboardVisible || this.recoveryVisible || this.dialogs.sheet !== null || !this.interactionReady() ||
      this.dialogs.textClue !== null || this.mediaCoverVisible() || this.dialogs.completionNotice !== null ||
      this.dialogs.rankNotice !== null || !this.gameplayOwnerCurrent() || !this.play.answerBurstCurrent(burst)) {
      return null;
    }
    return burst;
  }

  titleCovered(): boolean {
    return this.play.minigame.session !== null || this.visibleAnswerBurst() !== null || this.incorrectAnswerVisible();
  }

  journeyPresentationReady(): boolean {
    return !this.imageCoverVisible() && this.journeyBaseReady();
  }

  private journeyBaseReady(): boolean {
    return this.inputs.journeyPollingAllowed && this.inputs.foreground && !this.inputs.accountCovered &&
      this.journey.gameplayReady && this.gameplayOwnerCurrent() && this.overlayBaseReady() &&
      !this.play.advancing && this.play.automaticClue === null && this.play.finaleStage === 'idle' &&
      this.play.rankUp === null && this.dialogs.seenCompletionRevision === this.play.completionRevision &&
      this.inputs.viewportWidth - this.inputs.leftInset - this.inputs.rightInset >= 160 &&
      this.inputs.viewportHeight - foregroundTopInset(this.inputs) >= 120;
  }

  manualJourneyNotification(): GameNotification | null {
    return this.journey.archivedOnRoute(this.play.snapshot?.detail.id ?? '');
  }

  journeyNotificationCandidate(): GameNotification | null {
    return this.journey.gameplayReady ? this.manualJourneyNotification() ??
      this.journey.automaticUnreadOnRoute(this.play.snapshot?.detail.id ?? '') : null;
  }

  private eligibleJourneyNotification(): GameNotification | null {
    return this.journeyBaseReady() ? this.journeyNotificationCandidate() : null;
  }

  displayedJourneyNotification(): GameNotification | null {
    return this.imageCoverVisible() ? null : this.eligibleJourneyNotification();
  }

  answerMotionEnabled(): boolean {
    return this.inputs.foreground && !this.inputs.reducedMotion && !this.recoveryVisible &&
      this.dialogs.textClue === null && !this.mediaCoverVisible() && !this.dialogs.combinationSequenceActive &&
      this.dialogs.completionNotice === null && this.dialogs.rankNotice === null &&
      this.displayedJourneyNotification() === null;
  }

  showBgmControl(hasBgm: boolean, layoutBottom: number): boolean {
    const minimum: number = QUEST_BGM_SIZE + 2 * QUEST_BGM_MARGIN;
    return this.inputs.foreground && this.dialogs.sheet === null && !this.inputs.keyboardVisible &&
      !this.videoCoverVisible() && !this.media.inlineVideo.visible && hasBgm &&
      this.inputs.viewportWidth - this.inputs.leftInset - this.inputs.rightInset >= minimum &&
      this.inputs.viewportHeight - foregroundTopInset(this.inputs) - layoutBottom >= minimum;
  }

  showCombinationLauncher(hasCombinations: boolean): boolean {
    return this.inputs.foreground && this.play.finaleStage !== 'notice' && this.play.finaleStage !== 'combination' &&
      this.play.automaticClue === null && this.questionPresentationReady() &&
      clueDialogWidth(this.inputs) >= 160 && clueDialogHeight(this.inputs) >= 120 && hasCombinations;
  }

  showJourneyLauncher(layoutBottom: number): boolean {
    return this.journeyBaseReady() && this.journey.unreadCount > 0 &&
      this.journeyNotificationCandidate() === null &&
      this.inputs.viewportHeight - foregroundTopInset(this.inputs) - layoutBottom >= JOURNEY_LAUNCHER_SIZE + 24;
  }

  inlineVideoBlocked(): boolean {
    return this.inputs.accountCovered || this.inputs.narrativeCovered || this.recoveryVisible ||
      this.imageCoverVisible() || this.dialogs.completionNotice !== null ||
      this.dialogs.rankNotice !== null || this.displayedJourneyNotification() !== null;
  }

  imageCoverVisible(): boolean { return this.media.viewer.visible || this.media.viewer.closing; }

  private videoCoverVisible(): boolean { return this.media.videoViewer.visible || this.media.videoViewer.closing; }

  private mediaCoverVisible(): boolean { return this.imageCoverVisible() || this.videoCoverVisible(); }

  handleBack(actions: GameplayBackActions): boolean {
    if (actions.requestMinigameExit()) { return true; }
    if (this.play.minigameLaunching) { actions.resetMinigame(); return true; }
    if (actions.closeClueMedia()) { return true; }
    if (this.dialogs.sheet !== null) {
      actions.closeGameplaySheet();
      return true;
    }
    if (this.incorrectAnswer !== null) {
      this.incorrectAnswer = null;
      return true;
    }
    const burst: GameplayAnswerBurst | null = this.visibleAnswerBurst();
    if (burst !== null) {
      actions.finishAnswerBurst(burst, false);
      return true;
    }
    return actions.journeyBack();
  }
}
