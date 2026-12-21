import { Binding } from '@kit.ArkUI';
import { GameNotification } from '../business/GameNotification';
import { GameplayAnswerBlock } from '../business/GameplayRules';
import { StarwardAnswerDock, StarwardAnswerDockLayout } from './gameplay/ui/StarwardAnswerDock';
import { StarwardAnswerRecovery } from './gameplay/ui/StarwardAnswerRecovery';
import { StarwardAnswerToast } from './gameplay/ui/StarwardAnswerToast';
import { StarwardAssignmentRequest } from '../ui/primitives/StarwardAssignmentRequest';
import { StarwardCelebrationTone } from '../ui/primitives/StarwardCelebrationBackdrop';
import { StarwardGlassDialog } from '../ui/primitives/StarwardGlassDialog';
import { StarwardModalBackdropState } from '../ui/primitives/StarwardGlassBackdrop';
import { StarwardMediaCover } from '../ui/media/StarwardMediaCover';
import { StarwardIncorrectAnswer } from './gameplay/ui/StarwardIncorrectAnswer';
import { StarwardJourneyNotificationDialog } from '../ui/primitives/StarwardJourneyNotificationDialog';
import { StarwardPenaltyPill } from './gameplay/ui/StarwardPenaltyPill';
import { StarwardRefresh } from '../ui/primitives/StarwardRefresh';
import { StarwardStarBurstOverlay } from './gameplay/ui/StarwardStarBurstOverlay';
import { AssignmentAtmosphereState } from './AssignmentAtmosphereState';
import { GameplayAnswerAction, GameplayAnswerComposer, GameplayComposerAction, GameplayComposerView } from './GameplayAnswerComposer';
import { GAMEPLAY_COMPOSER_SIDE_GUTTER } from './GameplayChrome';
import { GameplayMinigameSession } from './GameplayMinigameSession';
import { GameplayViewModel } from './GameplayViewModel';
import { JourneyNotificationsViewModel } from './JourneyNotificationsViewModel';
import { MiniGameHostOverlay } from './MiniGameHostOverlay';
import { GameplayAnswerToastMessage } from './gameplay/GameplayAnswerToastState';
import { GameplayClueDialogContent, GameplayCompletionNoticeContent, GameplayRankNoticeContent } from
  './gameplay/GameplayDialogContent';
import { ClueDialogRequest, CompletionNoticeRequest, RankDialogRequest } from './gameplay/GameplayDialogHost';
import { GameplayFloatingLayer } from './gameplay/GameplayFloatingLayer';
import { GameplayPageCoordinator } from './gameplay/GameplayPageCoordinator';
import { GameplayPageInputs } from './gameplay/GameplayPageInputs';
import { GameplayQuestionCard } from './gameplay/GameplayQuestionCard';
import { choicePopupStatus, GameplayQuestionSeal, questionBlockNotice, questionSeal } from './gameplay/GameplayQuestionProjection';
import { clueDialogHeight, foregroundTopInset, safeBottom } from './gameplay/GameplayScrollCoordinator';
import { GameplayChoiceOptionsContent, GameplayHintSheetContent, gameplaySheetMediaCovers } from
  './gameplay/GameplaySheetContent';
import { GameplayAnswerBurst } from './gameplay/GameplayTypes';

@ComponentV2
export struct GameplayPage {
  @Consumer('starwardModalBackdrop') private modalBackdrop: StarwardModalBackdropState =
    new StarwardModalBackdropState();
  @Event journeyBackHandlerChanged: (handler: (() => boolean) | null) => void = () => {};
  @Event titleVisibilityChanged: (hidden: boolean, covered: boolean) => void = () => {};
  @Event profilePollingChanged: (active: boolean) => void = () => {};
  @Require @Param play: GameplayViewModel;
  @Require @Param journey: JourneyNotificationsViewModel;
  @Require @Param atmosphere: AssignmentAtmosphereState;
  @Require @Param atmosphereOwner: string;
  @Require @Param playerId: string;
  @Param autoNextDelay: number = 0;
  @Param answerHapticsEnabled: boolean = true;
  @Param displayFont: string = 'serif';
  @Param bottomClearance: number = 24;
  @Param statusInset: number = 0;
  @Param leftInset: number = 0;
  @Param rightInset: number = 0;
  @Param windowHeight: number = 0;
  @Param keyboardVisible: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param narrativeCovered: boolean = false;
  @Param accountCovered: boolean = false;
  @Param minigameAccess: boolean = true;
  @Param journeyPollingAllowed: boolean = false;
  @Event leave: () => void = () => {};
  @Event openNarrative: (assignmentId: string, contentId: string) => void = () => {};
  @Event openNarrativeClue: (assignmentId: string, clueId: string, contentId: string) => boolean = () => false;
  @Event openJourneyLink: (href: string) => boolean = () => false;
  @Event openInbox: () => void = () => {};
  @Event celebrationBackdropChanged: (tone: StarwardCelebrationTone) => void = () => {};

  @Local private scene: GameplayPageCoordinator = new GameplayPageCoordinator({
    play: () => this.play, journey: () => this.journey, atmosphere: () => this.atmosphere,
    uiContext: () => this.getUIContext(), modalBackdrop: () => this.modalBackdrop,
    openNarrative: (assignmentId: string, contentId: string) => this.openNarrative(assignmentId, contentId),
    openNarrativeClue: (assignmentId: string, clueId: string, contentId: string) =>
      this.openNarrativeClue(assignmentId, clueId, contentId),
    openJourneyLink: (href: string) => this.openJourneyLink(href),
    celebrationBackdropChanged: (tone: StarwardCelebrationTone) => this.celebrationBackdropChanged(tone),
    profilePollingChanged: (active: boolean) => this.profilePollingChanged(active)
  }, {
    clue: (request: ClueDialogRequest) => { this.clueDialogContent(request); },
    completion: (request: CompletionNoticeRequest) => { this.completionNoticeContent(request); },
    rank: (request: RankDialogRequest) => { this.rankNoticeContent(request); }
  }, () => this.autoNextDelay);
  private appeared: boolean = false;

  private get inputs(): GameplayPageInputs { return this.scene.inputs; }

  aboutToAppear(): void {
    this.syncInputs();
    this.scene.prepareToAppear();
    this.journeyBackHandlerChanged(() => this.handleBack());
    this.publishTitleVisibility();
    this.scene.start();
    this.appeared = true;
  }

  aboutToDisappear(): void {
    this.appeared = false;
    this.scene.disappear(() => this.journeyBackHandlerChanged(null));
  }

  @Monitor('playerId', 'atmosphereOwner', 'keyboardVisible', 'accountCovered', 'narrativeCovered', 'reducedMotion',
    'minigameAccess', 'journeyPollingAllowed', 'displayFont', 'statusInset', 'bottomClearance', 'leftInset', 'rightInset',
    'windowHeight')
  private syncInputs(): void {
    const wasNarrativeCovered: boolean = this.inputs.narrativeCovered;
    this.inputs.playerId = this.playerId;
    this.inputs.atmosphereOwner = this.atmosphereOwner;
    this.inputs.keyboardVisible = this.keyboardVisible;
    this.inputs.accountCovered = this.accountCovered;
    this.inputs.narrativeCovered = this.narrativeCovered;
    this.inputs.reducedMotion = this.reducedMotion;
    this.inputs.minigameAccess = this.minigameAccess;
    this.inputs.journeyPollingAllowed = this.journeyPollingAllowed;
    this.inputs.displayFont = this.displayFont;
    this.inputs.statusInset = this.statusInset;
    this.inputs.bottomClearance = this.bottomClearance;
    this.inputs.leftInset = this.leftInset;
    this.inputs.rightInset = this.rightInset;
    this.inputs.windowHeight = this.windowHeight;
    if (this.appeared) {
      if (wasNarrativeCovered !== this.inputs.narrativeCovered) { this.scene.narrativeCoverChanged(); }
      this.scene.syncPenaltyVisibility();
    }
  }

  @Computed private get scenePlayerId(): string { return this.inputs.playerId; }
  @Computed private get foreground(): boolean { return this.inputs.foreground; }
  @Computed private get titleCovered(): boolean { return this.scene.gate.titleCovered(); }
  @Computed private get titleHidden(): boolean { return this.scene.scroll.titleHidden; }
  @Computed private get readingNeedsTitle(): boolean { return this.scene.answerFocused || this.inputs.keyboardVisible; }
  @Computed private get profilePollingReady(): boolean { return this.scene.profilePollingReady(); }
  @Computed private get minigameReady(): boolean { return this.scene.gate.minigameOwnerReady(); }
  @Computed private get positionReady(): boolean { return this.scene.questionPositionReady(); }
  @Computed private get completionReady(): boolean { return this.scene.dialogs.completionReady(); }
  @Computed private get rankReady(): boolean { return this.scene.dialogs.rankReady(); }
  @Computed private get activeRankCurrent(): boolean { return this.scene.dialogs.activeRankCurrent(); }
  @Computed private get automaticClueReady(): boolean { return this.scene.clues.automaticClueReady(); }
  @Computed private get journeyCandidate(): GameNotification | null { return this.scene.gate.journeyNotificationCandidate(); }
  @Computed private get composerView(): GameplayComposerView { return this.scene.composerView; }
  @Computed private get imageCovered(): boolean { return this.scene.gate.imageCoverVisible(); }

  @Computed private get videoVisible(): boolean { return this.scene.media.videoViewer.visible; }
  @Computed private get videoClosing(): boolean { return this.scene.media.videoViewer.closing; }
  @Computed private get inlineVideoVisible(): boolean { return this.scene.media.inlineVideo.visible; }

  @Computed
  private get inlineVideoObscured(): boolean {
    return this.scene.media.inlineVideo.visible && this.scene.gate.inlineVideoBlocked();
  }

  @Computed
  private get questionCovered(): boolean {
    return this.inputs.accountCovered || this.inputs.narrativeCovered || this.scene.gate.recoveryVisible;
  }

  @Computed private get answerToast(): GameplayAnswerToastMessage | null { return this.scene.visibleAnswerToast(); }
  @Computed private get floatingPenalty(): GameplayAnswerBlock | null { return this.scene.visibleFloatingPenalty(); }
  @Computed private get penaltyKind(): GameplayQuestionSeal | null { return questionSeal(questionBlockNotice(this.play)); }

  @Computed
  private get recoveryReady(): boolean {
    return !this.play.submitting && !this.play.loading && !this.imageCovered;
  }

  @Monitor('scenePlayerId', 'play.visible', 'play.snapshot', 'play.activeIndex', 'play.error')
  private ownerChanged(): void {
    this.scene.validateOwners();
    this.scene.clues.loadNarrativeAttention();
  }

  @Monitor('titleHidden', 'titleCovered')
  private publishTitleVisibility(): void {
    this.titleVisibilityChanged(this.titleHidden, this.titleCovered);
  }

  @Monitor('readingNeedsTitle')
  private revealTitleForInput(): void { if (this.readingNeedsTitle) { this.scene.scroll.revealTitle(); } }

  @Monitor('profilePollingReady')
  private profilePollingReadyChanged(): void { if (this.appeared) { this.scene.updateProfilePolling(); } }

  @Monitor('imageCovered')
  private imageCoverChanged(): void { if (this.appeared) { this.scene.updateQuestionPolling(); } }

  @Monitor('minigameReady', 'play.minigame.session')
  private minigameChanged(): void { this.scene.minigameChanged(); }

  @Monitor('positionReady')
  private scheduleQuestionPosition(): void { this.scene.scheduleQuestionPosition(); }

  @Monitor('penaltyKind')
  private resetPenaltyMeasurement(): void { this.scene.scroll.resetPenaltyKind(this.positionKey(), this.penaltyKind); }

  @Monitor('questionCovered', 'play.answerBurst')
  private questionCoversChanged(): void { this.scene.questionCoversChanged(); }

  @Monitor('play.answerJudgment')
  private answerJudgmentChanged(): void { this.scene.answerJudgmentChanged(() => this.answerHapticsEnabled); }

  @Monitor('recoveryReady', 'play.retryAnswer', 'play.visible', 'play.snapshot')
  private recoveryChanged(): void { this.scene.recoveryChanged(); }

  @Monitor('videoVisible', 'videoClosing', 'inlineVideoVisible')
  private bgmInputsChanged(): void { this.scene.media.updateBgm(); }

  @Monitor('inlineVideoObscured')
  private inlineVideoOverlayChanged(): void { if (this.inlineVideoObscured) { this.scene.media.stopInlineVideo(); } }

  @Monitor('automaticClueReady', 'play.automaticClue', 'play.answerBurst', 'journeyCandidate')
  private automaticClueChanged(): void { this.scene.clues.automaticClueChanged(); }

  @Monitor('completionReady', 'play.completionRevision')
  private completionChanged(): void { this.scene.dialogs.completionChanged(); }

  @Monitor('play.finaleStage', 'play.snapshot', 'foreground', 'imageCovered')
  private finaleAdvanced(): void { this.scene.dialogs.finaleAdvanced(); }

  @Monitor('rankReady', 'activeRankCurrent', 'play.rankUp', 'journeyCandidate')
  private rankChanged(): void { this.scene.dialogs.rankChanged(); }

  private handleBack(): boolean { return this.scene.handleBack(); }

  private positionKey(): string { return this.scene.positionKey(); }

  private visibleAnswerBursts(): GameplayAnswerBurst[] {
    const burst: GameplayAnswerBurst | null = this.scene.gate.visibleAnswerBurst();
    return burst === null ? [] : [burst];
  }

  @Builder
  private clueDialogContent(request: ClueDialogRequest) {
    GameplayClueDialogContent({ request: request, inputs: this.inputs, dialogs: this.scene.dialogs,
      clues: this.scene.clues, media: this.scene.media })
  }

  @Builder
  private completionNoticeContent(request: CompletionNoticeRequest) {
    GameplayCompletionNoticeContent({ request: request, inputs: this.inputs, dialogs: this.scene.dialogs })
  }

  @Builder
  private rankNoticeContent(request: RankDialogRequest) {
    GameplayRankNoticeContent({ request: request, inputs: this.inputs, dialogs: this.scene.dialogs })
  }

  @Builder
  private answerRecovery() {
    StarwardAnswerRecovery({ pending: this.play.submitting, displayFont: this.displayFont,
      reducedMotion: this.reducedMotion, maxHeight: clueDialogHeight(this.inputs),
      motionEnabled: this.foreground && !this.reducedMotion && this.scene.gate.recoveryVisible,
      retry: () => this.scene.retryAnswer(), stay: () => this.scene.stayOnQuestion() })
  }

  @Builder
  private choicePopupContent() {
    if (this.scene.dialogs.sheet === 'choice' && this.scene.dialogs.gameplaySheetOwnerCurrent()) {
      GameplayChoiceOptionsContent({ play: this.play, inputs: this.inputs, dialogs: this.scene.dialogs,
        media: this.scene.media, gate: this.scene.gate })
      gameplaySheetMediaCovers(this.scene.media, this.inputs)
    }
  }

  @Builder
  private hintSheet() {
    GameplayHintSheetContent({ play: this.play, inputs: this.inputs, dialogs: this.scene.dialogs,
      media: this.scene.media, gate: this.scene.gate, clues: this.scene.clues })
  }

  @Builder
  private gameplayScroll() {
    Scroll(this.scene.scroll.scroller) {
      GameplayQuestionCard({ play: this.play, inputs: this.inputs, media: this.scene.media, gate: this.scene.gate,
        dialogs: this.scene.dialogs, scroll: this.scene.scroll, clues: this.scene.clues, titleCovered: this.titleCovered,
        topPadding: this.scene.readingTopInset(), bottomPadding: this.scene.scrollBottomClearance(),
        selectQuestion: (index: number) => this.scene.selectQuestion(index),
        selectSwipedQuestion: (id: string) => this.scene.selectSwipedQuestion(id),
        questionSwiperSettled: (id: string) => this.scene.questionSwiperSettled(id),
        measurePenalty: (owner: string, kind: GameplayQuestionSeal, area: Area) =>
          this.scene.measurePenalty(owner, kind, area),
        leave: () => this.leave() })
    }.id('gameplay-page').width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Off)
      .clipContent(ContentClipMode.BOUNDARY)
      .onDidScroll(() => this.scene.readingScrolled())
      .onAreaChange((_previous: Area, current: Area) => {
        this.inputs.measureViewport(current);
        this.scene.scheduleQuestionPosition();
        this.scene.syncPenaltyVisibility();
      })
  }

  @Builder
  private gameplayContent() {
    Stack() {
      StarwardRefresh({ refreshEnabled: !this.imageCovered && this.play.canRefresh(), request: () => this.scene.refreshQuestion(),
        content: () => { this.gameplayScroll(); } })
      StarwardMediaCover({ model: this.scene.media.videoViewer, active: this.foreground, reducedMotion: this.reducedMotion,
        acceptsPresentation: this.scene.dialogs.textClue === null && this.scene.dialogs.sheet === null })
      GameplayFloatingLayer({ scene: this.scene, play: this.play, journey: this.journey, atmosphere: this.atmosphere,
        openInbox: () => this.openInbox() })
    }.width('100%').height(LayoutPolicy.matchParent).alignContent(Alignment.Top)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP])
  }

  private minigameHostCoverOptions(): ContentCoverOptions {
    const session: GameplayMinigameSession | null = this.play.minigame.session;
    return {
      backgroundColor: $r('app.color.canvas'),
      enableSafeArea: false,
      modalTransition: this.reducedMotion ? ModalTransition.NONE : ModalTransition.ALPHA,
      onWillDismiss: (action: DismissContentCoverAction) => {
        if (session !== null && this.play.minigame.session === session &&
          session.requestExit() && this.play.minigame.session === null) {
          action.dismiss();
        }
      },
      onDisappear: () => {
        // 系统关闭全屏层时只清理对应回合，宿主销毁时恢复窗口。
        if (session !== null && this.play.minigame.session === session) { session.close(); }
      }
    };
  }

  @Builder
  private minigameHostCover() {
    if (this.play.minigame.session !== null) {
      MiniGameHostOverlay({ session: this.play.minigame.session, viewportWidth: this.inputs.viewportWidth,
        reducedMotion: this.reducedMotion, muted: !this.atmosphere.musicEnabled,
        playbackReady: () => this.scene.minigamePlaybackReady() })
    }
  }

  @Builder
  private incorrectAnswerContent() {
    if (this.scene.gate.incorrectAnswer !== null) {
      StarwardIncorrectAnswer({ message: this.scene.gate.incorrectAnswer.message, reducedMotion: this.reducedMotion,
        dismiss: () => { this.scene.gate.incorrectAnswer = null; } })
    }
  }

  @Builder
  private answerComposer(layout: Binding<StarwardAnswerDockLayout>) {
    ForEach([this.positionKey()], (owner: string) => {
      GameplayAnswerComposer({ view: this.composerView, nativeDock: layout.value.fieldGlass,
        reducedMotion: this.reducedMotion, revealOnMount: owner === this.scene.scroll.composerRevealOwner,
        choicesOpen: this.scene.dialogs.sheet === 'choice' && this.scene.dialogs.sheetVisible,
        choiceRevision: this.scene.dialogs.sheetRevision,
        choiceStatus: choicePopupStatus(this.play.currentLevel(), this.play.draftAnswer, this.play.answerEditable(),
          this.scene.dialogs.choicePrompted),
        choicePrompted: this.scene.dialogs.choicePrompted,
        popupWidth: layout.value.popupWidth, popupAnchorLeft: layout.value.popupAnchorLeft,
        choiceMaxHeight: Math.max(112, Math.min(620, this.inputs.viewportHeight - foregroundTopInset(this.inputs) -
          this.scene.composerClearance() - 10)),
        choicesContent: () => { this.choicePopupContent() }, openChoices: () => {
          if (this.scene.gate.imageCoverVisible() || !this.scene.composerOwnerCurrent(owner)) { return; }
          if (this.scene.dialogs.sheet === 'choice' && this.scene.dialogs.sheetVisible) {
            this.scene.dialogs.dismissChoicePopup(this.scene.dialogs.sheetRevision);
          } else {
            this.scene.dialogs.openGameplaySheet('choice');
          }
        }, closeChoices: (revision: number) => this.scene.dialogs.dismissChoicePopup(revision),
        replay: () => { if (this.scene.composerOwnerCurrent(owner)) { this.scene.performComposerAction('replay'); } },
        choiceStateChanged: (revision: number, visible: boolean) => this.scene.dialogs.choicePopupStateChanged(revision, visible),
        changeAnswer: (value: string) => this.scene.editAnswer(owner, value),
        focusChanged: (focused: boolean) => {
          if ((!focused || !this.imageCovered) && this.scene.composerOwnerCurrent(owner)) { this.scene.answerFocused = focused; }
        }, editingChanged: (editing: boolean) => {
          if ((!editing || !this.imageCovered) && this.scene.composerOwnerCurrent(owner)) { this.scene.answerEditing = editing; }
        }, heightChanged: (height: number) => {
          if (this.scene.composerOwnerCurrent(owner) && height !== this.scene.composerHeight) {
            this.scene.composerHeight = height;
          }
        } })
    }, (owner: string) => owner)
  }

  @Builder
  private answerAction(layout: Binding<StarwardAnswerDockLayout>) {
    ForEach([this.positionKey()], (owner: string) => {
      GameplayAnswerAction({ view: this.composerView, maxWidth: layout.value.actionMaxWidth,
        fullWidth: layout.value.fullWidthAction,
        reducedMotion: this.reducedMotion,
        revealOnMount: owner === this.scene.scroll.composerRevealOwner, primaryAction: (action: GameplayComposerAction) => {
          if (this.scene.composerOwnerCurrent(owner)) { this.scene.performComposerAction(action); }
        } })
    }, (owner: string) => owner)
  }

  @Builder
  private gameplayForeground() {
    Stack() {
      StarwardAnswerDock({ nativeGlass: this.scene.nativeAnswerDock, visible: this.scene.showComposer(),
        active: this.foreground && !this.narrativeCovered && !this.accountCovered,
        hasAction: this.composerView.buttonOnly ? this.composerView.replayInField : this.composerView.action !== 'none',
        fullWidthAction: this.composerView.buttonOnly && !this.composerView.replayInField &&
          this.composerView.action !== 'replay', actionEnabled: this.composerView.actionEnabled,
        placementLocked: this.scene.answerFocused || this.keyboardVisible || this.scene.dialogs.sheet !== null || this.titleCovered ||
          this.imageCovered || this.play.submitting || this.play.advancing,
        editing: this.scene.answerEditing && this.composerView.editable, reducedMotion: this.reducedMotion,
        viewportWidth: this.inputs.viewportWidth, leftMargin: Math.max(GAMEPLAY_COMPOSER_SIDE_GUTTER, this.leftInset),
        rightMargin: Math.max(GAMEPLAY_COMPOSER_SIDE_GUTTER, this.rightInset), bottomMargin: this.scene.dockBottomMargin(),
        content: () => { this.gameplayContent() },
        composer: (layout: Binding<StarwardAnswerDockLayout>) => { this.answerComposer(layout) },
        action: (layout: Binding<StarwardAnswerDockLayout>) => { this.answerAction(layout) } })
    }.width('100%').height(LayoutPolicy.matchParent).alignContent(Alignment.Top)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP])
      .hitTestBehavior(this.imageCovered ? HitTestMode.Block : HitTestMode.Default)
      .focusable(!this.imageCovered)
      .accessibilityLevel(this.titleCovered || this.imageCovered ? 'no-hide-descendants' : 'auto')
      .bindSheet(this.scene.dialogs.sheet === 'hint' && this.scene.dialogs.sheetVisible, this.hintSheet,
        this.scene.dialogs.gameplaySheetOptions())
  }

  private feedbackMaxWidth(): number {
    const available: number = this.inputs.viewportWidth - this.leftInset - this.rightInset;
    return Math.min(460, Math.max(40, available - 32));
  }

  @Builder
  private topFeedback() {
    if (this.answerToast !== null || this.floatingPenalty !== null) {
      Column({ space: 8 }) {
        ForEach(this.answerToast === null ? [] : [this.answerToast], (toast: GameplayAnswerToastMessage) => {
          StarwardAnswerToast({ toast: toast, maxWidth: this.feedbackMaxWidth(), reducedMotion: this.reducedMotion,
            dismiss: (id: number) => { if (!this.scene.gate.imageCoverVisible()) { this.play.answerToast.dismiss(id); } } })
        }, (toast: GameplayAnswerToastMessage) => toast.id.toString())
        if (this.floatingPenalty !== null) {
          StarwardPenaltyPill({ notice: this.floatingPenalty, maxWidth: this.feedbackMaxWidth(),
            reducedMotion: this.reducedMotion, returnToQuestion: () => this.scene.returnToPenalty() })
        }
      }.width('100%').alignItems(HorizontalAlign.Center).position({ left: 0, top: 0 })
        .padding({ top: this.scene.topFeedbackInset(), left: this.leftInset, right: this.rightInset })
        .hitTestBehavior(this.imageCovered ? HitTestMode.Block : HitTestMode.Transparent)
        .focusable(!this.imageCovered)
        .accessibilityLevel(this.imageCovered ? 'no-hide-descendants' : 'auto')
    }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (this.play.loading && this.play.snapshot === null && this.play.error.length === 0) {
        StarwardAssignmentRequest({ loadingId: 'gameplay-loading', loadingLabel: '正在展开你的旅程…',
          motionEnabled: this.foreground &&
          !this.reducedMotion && !this.narrativeCovered && !this.accountCovered, fullScreen: true,
          topInset: this.statusInset, bottomInset: safeBottom(this.inputs), reducedMotion: this.reducedMotion })
      } else {
        this.gameplayForeground()
      }
      this.topFeedback()
      StarwardGlassDialog({ visible: this.scene.gate.recoveryVisible && clueDialogHeight(this.inputs) > 0 &&
        this.inputs.viewportWidth > 40,
        panelWidth: Math.min(460, this.inputs.viewportWidth - 40), reducedMotion: this.reducedMotion,
        content: () => { this.answerRecovery() }, back: () => this.scene.stayOnQuestion(),
        failed: () => this.scene.stayOnQuestion() })
      StarwardJourneyNotificationDialog({ note: this.scene.gate.displayedJourneyNotification(), playerId: this.playerId,
        active: this.scene.gate.journeyPresentationReady(), displayFont: this.displayFont, reducedMotion: this.reducedMotion,
        queuedCount: this.scene.gate.manualJourneyNotification() === null ? this.journey.unreadCount : 1,
        pending: this.journey.readingId.length > 0, error: this.scene.journeyReadError(),
        close: (id: string) => { this.scene.closeJourneyNotification(id, false); },
        acknowledge: (id: string) => { this.scene.closeJourneyNotification(id, true); },
        openInternalLink: (href: string) => this.scene.openGameplayJourneyLink(href),
        backHandlerChanged: (handler: (() => boolean) | null) => { this.scene.setJourneyBack(handler); },
        playingChanged: (open: boolean) => this.scene.media.setJourneyVideo(open),
        playbackReady: () => this.atmosphere.whenQuiet(this.atmosphereOwner) })
      if (this.scene.gate.incorrectAnswerVisible()) {
        this.incorrectAnswerContent()
      }
      if (this.scene.gate.visibleAnswerBurst() !== null) {
        Stack() {
          ForEach(this.visibleAnswerBursts(), (burst: GameplayAnswerBurst) => {
            StarwardStarBurstOverlay({ burst: burst, reducedMotion: this.reducedMotion,
              proceed: () => this.scene.finishAnswerBurst(burst, true),
              dismiss: () => this.scene.finishAnswerBurst(burst, false) })
          }, (burst: GameplayAnswerBurst) => burst.id.toString())
        }.width('100%').height('100%')
      }
      // 题图模态独立于浮动作答栏的焦点、命中和读屏隔离。弹窗和抽屉仍使用各自宿主。
      StarwardMediaCover({ model: this.scene.media.viewer, active: this.foreground, reducedMotion: this.reducedMotion,
        acceptsPresentation: this.scene.dialogs.textClue === null && this.scene.dialogs.sheet === null })
      Column() {}.width(0).height(0)
        .bindContentCover(this.play.minigame.session !== null && this.minigameReady,
          this.minigameHostCover(), this.minigameHostCoverOptions())
    }.width('100%').height('100%').ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP])
  }
}
