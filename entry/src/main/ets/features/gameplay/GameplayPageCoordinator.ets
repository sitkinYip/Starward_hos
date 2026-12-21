import { GameplayLevel } from '../../business/GameplayModels';
import { GameplayAnswerBlock } from '../../business/GameplayRules';
import { QUEST_BGM_SIZE } from '../../business/QuestBgmDock';
import { AppLifecycle } from '../../platform/window/AppLifecycle';
import { playAnswerHaptics } from '../../platform/window/AnswerHaptics';
import { STARWARD_ANSWER_BAR_HEIGHT, STARWARD_ANSWER_BAR_VERTICAL_PADDING } from './ui/StarwardAnswerDock';
import { StarwardKeyboard } from '../../ui/core/StarwardKeyboard';
import { JOURNEY_LAUNCHER_SIZE } from '../../ui/primitives/StarwardJourneyLauncher';
import { STARWARD_SESSION_TITLE_HEIGHT } from '../../ui/primitives/StarwardGlassHeader';
import { starwardImmersiveTabsAvailable } from '../../ui/primitives/StarwardTabs';
import { ExternalLinkHandoffOutcome } from '../ExternalLinkHandoff';
import { GameplayComposerAction, GameplayComposerView } from '../GameplayAnswerComposer';
import { GAMEPLAY_COMPOSER_MIN_HEIGHT } from '../GameplayChrome';
import { GameplayViewModel } from '../GameplayViewModel';
import { JourneyNotificationsViewModel } from '../JourneyNotificationsViewModel';
import { GameplayAnswerToastMessage } from './GameplayAnswerToastState';
import { GameplayClueFlow } from './GameplayClueFlow';
import { GameplayDialogBuilders, GameplayDialogHost } from './GameplayDialogHost';
import { GameplayMediaController } from './GameplayMediaController';
import { GameplayOverlayGate } from './GameplayOverlayGate';
import { GameplayPageInputs, GameplayPageSources, GameplaySheet } from './GameplayPageInputs';
import { buildGameplayComposerView, currentOption, GameplayQuestionSeal, questionBlockNotice, questionSeal, readableQuestionId } from
  './GameplayQuestionProjection';
import { bgmLayoutBottomInset, composerClearance, dockBottomMargin, foregroundTopInset, GameplayFloatingClearance,
  GameplayScrollCoordinator, readingTopInset, scrollBottomClearance, titleTopInset } from './GameplayScrollCoordinator';
import { GameplayAnswerBurst, GameplayAnswerJudgment } from './GameplayTypes';

/** 装配页面的控制器，按原生页面生命周期协调释放顺序。 */
@ObservedV2
export class GameplayPageCoordinator {
  readonly inputs: GameplayPageInputs = new GameplayPageInputs();
  readonly scroll: GameplayScrollCoordinator = new GameplayScrollCoordinator();
  readonly nativeAnswerDock: boolean = starwardImmersiveTabsAvailable();
  readonly media: GameplayMediaController;
  readonly gate: GameplayOverlayGate;
  readonly dialogs: GameplayDialogHost;
  readonly clues: GameplayClueFlow;
  @Trace answerFocused: boolean = false;
  @Trace answerEditing: boolean = false;
  @Trace composerHeight: number = GAMEPLAY_COMPOSER_MIN_HEIGHT;
  private recoveryDismissed: boolean = false;
  private handledJudgment: GameplayAnswerJudgment | null = null;
  private readonly sources: GameplayPageSources;
  private readonly autoNextDelay: () => number;
  private journeyBack: (() => boolean) | null = null;

  constructor(sources: GameplayPageSources, builders: GameplayDialogBuilders, autoNextDelay: () => number) {
    this.sources = sources;
    this.autoNextDelay = autoNextDelay;
    this.media = new GameplayMediaController(this.inputs, sources.play, {
      uiContext: sources.uiContext,
      questionMediaReady: (sheet: GameplaySheet | null) => this.gate.questionMediaReady(sheet),
      sheetCurrent: (kind: GameplaySheet) => this.dialogs.sheet === kind && this.dialogs.sheetVisible &&
        this.dialogs.gameplaySheetOwnerCurrent(),
      setVideo: (open: boolean) => sources.atmosphere().setVideo(this.inputs.atmosphereOwner, 'gameplay', open),
      whenQuiet: () => sources.atmosphere().whenQuiet(this.inputs.atmosphereOwner)
    });
    this.gate = new GameplayOverlayGate(this.inputs, sources.play, sources.journey, () => this.dialogs, this.media);
    this.dialogs = new GameplayDialogHost(this.inputs, sources, this.gate, this.media, builders, {
      positionKey: () => this.positionKey(),
      isClueCurrent: (owner, clue) => this.clues.isClueCurrent(owner, clue),
      onClueReleased: (request) => this.clues.releaseReading(request)
    });
    this.clues = new GameplayClueFlow(this.inputs, sources, this.gate, this.dialogs, this.media, () => this.positionKey());
  }

  private get play(): GameplayViewModel { return this.sources.play(); }
  private get journey(): JourneyNotificationsViewModel { return this.sources.journey(); }

  prepareToAppear(): void {
    this.inputs.foreground = AppLifecycle.isForeground();
    if (!this.inputs.foreground) { this.play.cancelAutomaticClues(); }
    this.media.mount();
    // 只在新的作答回执后演出。
    this.dialogs.seenCompletionRevision = this.play.completionRevision;
    this.handledJudgment = this.play.answerJudgment;
    this.recoveryChanged();
    this.clues.loadNarrativeAttention();
  }

  start(): void {
    this.trackQuestionPosition();
    AppLifecycle.subscribe(this.clueLifecycle);
    this.updateQuestionPolling();
    this.updateProfilePolling();
    this.media.updateBgm();
  }

  disappear(releaseBackHandler: () => void): void {
    AppLifecycle.unsubscribe(this.clueLifecycle);
    this.play.minigame.reset();
    this.sources.atmosphere().setMinigamePaused(this.inputs.atmosphereOwner, false);
    this.inputs.foreground = false;
    this.play.answerToast.clear();
    this.gate.incorrectAnswer = null;
    this.dialogs.closeGameplaySheet(true);
    releaseBackHandler();
    this.play.setPollingActive(false);
    this.journey.setQuestPollingPaused(false);
    this.sources.profilePollingChanged(false);
    this.media.resetForDisappear(() => {
      this.play.cancelAutomaticClues();
      this.media.imageCache.validateOwner();
      this.clues.clearHandoff();
      this.dialogs.cancelCompletionNotice();
      this.dialogs.cancelRankNotice();
      this.dialogs.interruptCombinationSequence();
      this.dialogs.closeClueDialog(true);
    });
    this.scroll.resetForDisappear();
  }

  private readonly clueLifecycle: (foreground: boolean) => void = (foreground: boolean) => {
    this.inputs.foreground = foreground;
    if (!foreground) {
      this.play.minigame.reset();
      this.play.answerToast.clear();
      this.gate.incorrectAnswer = null;
      this.play.setPollingActive(false);
      this.dialogs.closeGameplaySheet(true);
      this.media.stopInlineVideo();
      this.media.updateBgm();
    }
    const handoff: ExternalLinkHandoffOutcome = this.clues.updateHandoff(foreground);
    if (!foreground) {
      if (handoff.keepReading) {
        this.play.suspendClueReading();
      } else {
        this.play.cancelAutomaticClues(handoff.keepHandoff);
      }
      this.dialogs.cancelRankNotice();
    }
    this.media.validateOwners(false);
    if (foreground) {
      if (this.play.visible && !this.inputs.narrativeCovered && !this.gate.imageCoverVisible()) {
        if (handoff.keepHandoff) {
          this.play.refresh(handoff.keepReading ? this.dialogs.textClue ?? undefined : undefined);
          if (handoff.failed) { this.clues.showClueLinkFailure(); }
        } else if (this.play.canRefresh()) {
          this.play.refresh();
        } else {
          // 回到前台后继续处理结果未知的提交。
          if (this.play.retryAnswer) { this.play.reload(); }
        }
      }
      this.updateQuestionPolling();
    } else if (!handoff.keepHandoff) {
      this.dialogs.cancelCompletionNotice();
      this.dialogs.interruptCombinationSequence();
      this.dialogs.closeClueDialog(true);
      this.media.videoViewer.close(this.media.videoViewer.sessionId, true);
    }
  };

  validateOwners(): void {
    if (this.gate.incorrectAnswer !== null && !this.gate.isAnswerJudgmentCurrent(this.gate.incorrectAnswer)) {
      this.gate.incorrectAnswer = null;
    }
    this.clues.validateHandoffOwner();
    this.dialogs.validateSheetOwner();
    this.clues.validateAutomaticClueOwner();
    this.media.validateOwners();
    this.dialogs.validateDialogOwners();
    this.trackQuestionPosition();
  }

  async refreshQuestion(): Promise<void> {
    if (this.gate.imageCoverVisible() || !this.play.canRefresh()) { return; }
    this.media.stopInlineVideo();
    const owner: string = this.media.imageCacheOwner();
    await this.play.refresh();
    if (owner.length > 0 && owner === this.media.imageCacheOwner()) {
      this.sources.atmosphere().retryBackground(this.inputs.atmosphereOwner);
    }
  }

  narrativeCoverChanged(): void {
    this.updateQuestionPolling();
    this.media.updateBgm();
    if (!this.inputs.narrativeCovered) {
      this.dialogs.rankChanged();
      this.scheduleQuestionPosition();
    }
  }

  questionPollingReady(): boolean {
    return this.inputs.foreground && !this.inputs.narrativeCovered && !this.gate.imageCoverVisible();
  }

  updateQuestionPolling(): void {
    this.play.setPollingActive(this.questionPollingReady());
    this.journey.setQuestPollingPaused(this.gate.imageCoverVisible());
  }

  profilePollingReady(): boolean {
    return this.inputs.journeyPollingAllowed && this.questionPollingReady() &&
      this.play.visible && !this.play.refreshing && !this.play.loading && !this.play.starting && this.play.error.length === 0;
  }

  updateProfilePolling(): void { this.sources.profilePollingChanged(this.profilePollingReady()); }

  minigameChanged(): void {
    if (!this.gate.minigameOwnerReady()) { this.play.minigame.reset(); }
    this.sources.atmosphere().setMinigamePaused(this.inputs.atmosphereOwner,
      this.play.minigame.session?.config.bgmPolicy === 'pause_host');
  }

  minigamePlaybackReady(): Promise<boolean> {
    const pause: boolean = this.play.minigame.session?.config.bgmPolicy === 'pause_host';
    const owner: string = this.inputs.atmosphereOwner;
    this.sources.atmosphere().setMinigamePaused(owner, pause);
    return pause && this.hasBgm() ? this.sources.atmosphere().whenQuiet(owner) : Promise.resolve(true);
  }

  questionCoversChanged(): void {
    if (this.inputs.accountCovered || this.inputs.narrativeCovered || this.gate.recoveryVisible) {
      this.gate.incorrectAnswer = null;
      this.play.answerToast.clear();
      this.dialogs.closeGameplaySheet(true);
      this.play.discardAnswerBurst();
    }
  }

  setJourneyBack(handler: (() => boolean) | null): void { this.journeyBack = handler; }

  handleBack(): boolean {
    return this.gate.handleBack({
      requestMinigameExit: () => this.play.minigame.session?.requestExit() ?? false,
      resetMinigame: () => this.play.minigame.reset(),
      closeClueMedia: () => this.media.closeClueMedia(),
      closeGameplaySheet: () => this.dialogs.closeGameplaySheet(),
      finishAnswerBurst: (burst: GameplayAnswerBurst, advance: boolean) => this.play.finishAnswerBurst(burst, advance),
      journeyBack: () => this.journeyBack?.() ?? false
    });
  }

  finishAnswerBurst(burst: GameplayAnswerBurst, advance: boolean): void {
    if (this.gate.visibleAnswerBurst() === burst) { this.play.finishAnswerBurst(burst, advance); }
  }

  hasBgm(): boolean {
    const atmosphere = this.sources.atmosphere();
    return atmosphere.owns(this.inputs.atmosphereOwner) && atmosphere.trackAvailable;
  }

  showBgmControl(): boolean { return this.gate.showBgmControl(this.hasBgm(), this.bgmLayoutBottomInset()); }

  showCombinationLauncher(): boolean {
    return this.gate.showCombinationLauncher(this.dialogs.currentCombinations().length > 0);
  }

  showJourneyLauncher(): boolean { return this.gate.showJourneyLauncher(this.bgmLayoutBottomInset()); }

  get composerView(): GameplayComposerView {
    const minigame = this.play.minigameDock();
    return buildGameplayComposerView(this.play, minigame, this.gate.questionPresentationReady(minigame === null),
      this.gate.minigameOwnerReady());
  }

  showComposer(): boolean {
    return this.play.visible && this.play.error.length === 0 && readableQuestionId(this.play).length > 0 &&
      this.play.snapshot?.detail.status !== 'cancelled' &&
      this.play.minigameDock()?.action !== 'none';
  }

  private dockVerticalPadding(): number { return this.nativeAnswerDock ? STARWARD_ANSWER_BAR_VERTICAL_PADDING : 0; }

  dockBottomMargin(): number { return dockBottomMargin(this.inputs, this.dockVerticalPadding()); }

  composerClearance(): number {
    const height: number = this.nativeAnswerDock ? STARWARD_ANSWER_BAR_HEIGHT : this.composerHeight;
    return composerClearance(this.inputs, this.showComposer(), height, this.dockVerticalPadding());
  }

  readingTopInset(): number {
    const titlePresent: boolean = (this.play.snapshot?.detail.title.length ?? 0) > 0 && this.play.error.length === 0;
    return readingTopInset(this.inputs, titlePresent);
  }

  bgmBottomInset(): number { return this.composerClearance(); }

  private floatingClearance(): GameplayFloatingClearance {
    return {
      destination: this.clues.finalDestination() !== null, destinationHeight: this.clues.destinationHeight,
      attention: this.clues.attentionClue() !== null, attentionHeight: this.clues.attentionHeight,
      attentionReserved: this.clues.attentionReserveOwner.length > 0 &&
        this.clues.attentionReserveOwner === this.positionKey()
    };
  }

  bgmLayoutBottomInset(): number { return bgmLayoutBottomInset(this.bgmBottomInset(), this.floatingClearance()); }

  scrollBottomClearance(): number {
    const floatingControl: number = this.hasBgm() ? QUEST_BGM_SIZE : this.journey.unreadCount > 0 ? JOURNEY_LAUNCHER_SIZE : 0;
    return scrollBottomClearance(this.bgmBottomInset(), floatingControl, this.floatingClearance());
  }

  positionKey(): string {
    return this.play.visible && this.play.snapshot?.detail.status !== 'cancelled' && readableQuestionId(this.play).length > 0 ?
      this.media.imageOwner() : '';
  }

  composerOwnerCurrent(owner: string): boolean {
    return owner.length > 0 && owner === this.positionKey() && this.gate.gameplayOwnerCurrent();
  }

  private trackQuestionPosition(): void {
    if (this.scroll.trackQuestionPosition(this.positionKey())) {
      this.answerFocused = false;
      this.answerEditing = false;
    }
    this.scheduleQuestionPosition();
  }

  questionPositionReady(): boolean {
    return this.scroll.questionPositionReady(this.positionKey(), (this.play.snapshot?.detail.totalLevels || 0) > 1,
      this.inputs.viewportHeight, this.gate.questionInteractionReady());
  }

  scheduleQuestionPosition(): void {
    this.scroll.scheduleQuestionPosition(() => this.questionPositionReady(), () => this.positionKey());
  }

  questionSwiperSettled(id: string): void {
    this.scroll.questionSwiperSettled(id, readableQuestionId(this.play), this.positionKey());
    this.scheduleQuestionPosition();
  }

  private topFeedbackReady(): boolean {
    return this.inputs.foreground && this.inputs.viewportWidth > 40 &&
      this.gate.gameplayOwnerCurrent() && this.gate.questionPresentationReady(true);
  }

  visibleAnswerToast(): GameplayAnswerToastMessage | null {
    return this.topFeedbackReady() ? this.play.answerToast.current : null;
  }

  visibleFloatingPenalty(): GameplayAnswerBlock | null {
    const notice: GameplayAnswerBlock | null = questionBlockNotice(this.play);
    const kind: GameplayQuestionSeal | null = questionSeal(notice);
    return kind !== null && this.topFeedbackReady() && this.scroll.penaltyFloating(this.positionKey(), kind) ? notice : null;
  }

  private penaltyViewportTop(): number {
    const safeTop: number = foregroundTopInset(this.inputs);
    const titleTop: number = !this.scroll.titleHidden && (this.play.snapshot?.detail.title.length ?? 0) > 0 ?
      titleTopInset(this.inputs) + STARWARD_SESSION_TITLE_HEIGHT : safeTop;
    return this.inputs.viewportTop + Math.max(safeTop, titleTop);
  }

  topFeedbackInset(): number {
    return this.penaltyViewportTop() - this.inputs.viewportTop + 12;
  }

  measurePenalty(owner: string, kind: GameplayQuestionSeal, area: Area): void {
    this.scroll.measurePenalty(owner, kind, area, this.penaltyViewportTop());
  }

  syncPenaltyVisibility(): void { this.scroll.syncPenaltyVisibility(this.penaltyViewportTop()); }

  readingScrolled(): void {
    this.scroll.syncTitle(this.answerFocused, this.inputs.keyboardVisible);
    this.syncPenaltyVisibility();
  }

  returnToPenalty(): void {
    if (!this.gate.questionInteractionReady(true)) { return; }
    const kind: GameplayQuestionSeal | null = questionSeal(this.visibleFloatingPenalty());
    if (kind !== null) {
      this.scroll.returnToQuestionTop(this.positionKey(), kind, this.inputs.viewportTop + this.readingTopInset(),
        this.inputs.reducedMotion);
    }
  }

  selectQuestion(index: number): void {
    if (!this.gate.questionInteractionReady(true) || !this.play.canMoveTo(index) || index === this.play.activeIndex) {
      return;
    }
    this.media.stopInlineVideo();
    if (this.inputs.keyboardVisible || this.answerFocused) { StarwardKeyboard.dismiss(this.sources.uiContext()); }
    this.play.moveTo(index);
    this.trackQuestionPosition();
  }

  selectSwipedQuestion(id: string): boolean {
    const index: number = this.play.snapshot?.levels.findIndex((level: GameplayLevel) => level.id === id) ?? -1;
    if (!this.gate.questionInteractionReady() || Math.abs(index - this.play.activeIndex) !== 1 || !this.play.canMoveTo(index)) {
      return false;
    }
    this.selectQuestion(index);
    return readableQuestionId(this.play) === id;
  }

  recoveryChanged(): void {
    if (!this.play.retryAnswer || !this.play.visible || this.play.snapshot === null) {
      this.gate.recoveryVisible = false;
      this.recoveryDismissed = false;
    } else if (!this.recoveryDismissed && !this.play.submitting && !this.play.loading &&
      !this.gate.imageCoverVisible()) {
      this.dismissEditingKeyboard();
      this.gate.recoveryVisible = true;
    }
  }

  showRecovery(): void {
    if (this.play.retryAnswer && this.gate.questionInteractionReady(true)) {
      this.recoveryDismissed = false;
      this.gate.recoveryVisible = true;
    }
  }

  stayOnQuestion(): void {
    if (!this.play.submitting && !this.gate.imageCoverVisible()) {
      this.recoveryDismissed = true;
      this.gate.recoveryVisible = false;
    }
  }

  editAnswer(owner: string, value: string): void {
    if (this.composerOwnerCurrent(owner) && this.gate.questionInteractionReady(true)) {
      this.play.editAnswer(value);
    }
  }

  performComposerAction(action: GameplayComposerAction): void {
    // 视觉投影在图片下保留可用样式，不能用它授权提交、切题或小游戏启动。
    const view = this.composerView;
    if (!this.gate.gameplayOwnerCurrent() || !this.gate.questionInteractionReady(!view.buttonOnly)) { return; }
    if (action === 'replay' && view.replayInField) {
      if (view.minigameLaunchEnabled) { void this.play.startMinigame('replay', this.autoNextDelay()); }
      return;
    }
    if (action !== view.action || !view.actionEnabled) { return; }
    if (action === 'launch' || action === 'replay') {
      void this.play.startMinigame(action === 'launch' ? 'play' : 'replay', this.autoNextDelay());
    } else if (action === 'submit') {
      const level = this.play.currentLevel();
      if (level?.question?.kind === 'choice' && this.play.answerAllowed() &&
        currentOption(level, this.play.draftAnswer) === undefined) {
        this.play.answerToast.clear();
        this.dialogs.openGameplaySheet('choice', true);
        return;
      }
      void this.play.submitAnswer(this.autoNextDelay());
    } else if (action === 'retry') {
      this.showRecovery();
    } else if (action === 'next') {
      if (view.buttonOnly) { this.selectQuestion(this.play.activeIndex + 1); }
      else { this.play.nextQuestion(); }
    }
  }

  private dismissEditingKeyboard(): void {
    if (this.inputs.keyboardVisible || this.answerFocused) { StarwardKeyboard.dismiss(this.sources.uiContext()); }
  }

  retryAnswer(): void {
    if (!this.gate.recoveryVisible || this.gate.imageCoverVisible() || !this.gate.gameplayOwnerCurrent()) { return; }
    StarwardKeyboard.dismiss(this.sources.uiContext());
    this.play.retrySubmission(this.autoNextDelay());
  }

  answerJudgmentChanged(hapticsEnabled: () => boolean): void {
    const judgment: GameplayAnswerJudgment | null = this.play.answerJudgment;
    if (this.handledJudgment === judgment) { return; }
    this.handledJudgment = judgment;
    this.gate.incorrectAnswer = null;
    if (judgment === null || !this.inputs.foreground || this.inputs.accountCovered || this.inputs.narrativeCovered ||
      !this.gate.isAnswerJudgmentCurrent(judgment)) { return; }
    this.dismissEditingKeyboard();
    if (hapticsEnabled()) {
      void playAnswerHaptics(judgment.correct, () => hapticsEnabled() && this.inputs.foreground &&
        !this.inputs.accountCovered && !this.inputs.narrativeCovered && this.gate.isAnswerJudgmentCurrent(judgment));
    }
    if (!judgment.correct) { this.gate.incorrectAnswer = judgment; }
  }

  openManualJourney(id: string): void {
    if (this.gate.journeyPresentationReady() && this.showJourneyLauncher()) {
      this.media.stopInlineVideo();
      this.journey.openRouteArchive(this.play.snapshot?.detail.id ?? '', id);
    }
  }

  async closeJourneyNotification(id: string, retry: boolean): Promise<void> {
    if (this.gate.displayedJourneyNotification()?.id !== id) { return; }
    await this.journey.closeRouteNote(this.play.snapshot?.detail.id ?? '', id, retry);
  }

  openGameplayJourneyLink(href: string): boolean {
    if (this.gate.displayedJourneyNotification() === null || !this.sources.openJourneyLink(href)) { return false; }
    this.journey.clearRouteArchive();
    return true;
  }

  journeyReadError(): string {
    const id: string = this.gate.displayedJourneyNotification()?.id ?? '';
    return id.length > 0 && this.journey.readErrorId === id ? this.journey.readErrorMessage : '';
  }
}
