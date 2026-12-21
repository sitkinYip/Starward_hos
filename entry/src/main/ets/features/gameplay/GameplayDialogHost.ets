import { curves, PromptAction, promptAction, uiMaterial } from '@kit.ArkUI';
import { combinationClues } from '../../business/GameplayClues';
import { GameplayClue, GameplaySnapshot } from '../../business/GameplayModels';
import { StarwardKeyboard } from '../../ui/core/StarwardKeyboard';
import { STARWARD_RADIUS_PANEL } from '../../ui/core/StarwardRadii';
import { StarwardCelebrationTone } from '../../ui/primitives/StarwardCelebrationBackdrop';
import { StarwardSheetStyle } from '../../ui/primitives/StarwardSheet';
import { GameplayViewModel } from '../GameplayViewModel';
import { GameplayMediaController } from './GameplayMediaController';
import { GameplayDialogExposure, GameplayOverlayGate } from './GameplayOverlayGate';
import { GameplayPageInputs, GameplayPageSources, GameplaySheet } from './GameplayPageInputs';
import { hasHints, readableQuestionId, resolveFinalDestination } from './GameplayQuestionProjection';
import { celebrationNoticeWidth, clueDialogHeight, clueDialogWidth } from './GameplayScrollCoordinator';
import { GameplayRankUp } from './GameplayTypes';

export interface GameplayDialogAction {
  openCustomDialog: (options: promptAction.CustomDialogOptions) => Promise<number>;
  closeCustomDialog: (id: number) => void;
}

class GameplayDialogRequest {
  id: number = -1;
  closing: boolean = false;
  nativeDismissed: boolean = false;
  readonly action: GameplayDialogAction;
  readonly owner: string;

  constructor(action: GameplayDialogAction, owner: string) {
    this.action = action;
    this.owner = owner;
  }
}

export class ClueDialogRequest extends GameplayDialogRequest {
  readonly combination: boolean;
  readonly sequence: boolean;
  readonly onClosed?: (dismissed: boolean) => void;

  constructor(action: GameplayDialogAction, owner: string, combination: boolean, sequence: boolean,
    onClosed?: (dismissed: boolean) => void) {
    super(action, owner);
    this.combination = combination;
    this.sequence = sequence;
    this.onClosed = onClosed;
  }
}

export class CompletionNoticeRequest extends GameplayDialogRequest {
  acknowledged: boolean = false;
  readonly count: number;
  readonly hasResults: boolean;
  readonly revision: number;
  readonly finale: boolean;

  constructor(action: GameplayDialogAction, owner: string, count: number, hasResults: boolean, revision: number, finale: boolean) {
    super(action, owner);
    this.count = count;
    this.hasResults = hasResults;
    this.revision = revision;
    this.finale = finale;
  }
}

export class RankDialogRequest extends GameplayDialogRequest {
  readonly rank: GameplayRankUp;

  constructor(action: GameplayDialogAction, owner: string, rank: GameplayRankUp) {
    super(action, owner);
    this.rank = rank;
  }
}

export function starwardDialogTransition(reducedMotion: boolean): TransitionEffect {
  return reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.asymmetric(
    TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 14 }))
      .combine(TransitionEffect.scale({ x: 0.96, y: 0.96 }))
      .animation({ duration: 320, curve: curves.cubicBezierCurve(0.16, 1, 0.3, 1) }),
    TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 14 }))
      .combine(TransitionEffect.scale({ x: 0.96, y: 0.96 }))
      .animation({ duration: 240, curve: curves.cubicBezierCurve(0.4, 0, 0.8, 0.4) }));
}

export function starwardMaskTransition(reducedMotion: boolean): TransitionEffect {
  return reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.asymmetric(
    TransitionEffect.opacity(0).animation({ duration: 320, curve: Curve.EaseOut }),
    TransitionEffect.opacity(0).animation({ duration: 240, curve: Curve.EaseIn }));
}

export interface GameplayDialogBuilders {
  clue: (request: ClueDialogRequest) => void;
  completion: (request: CompletionNoticeRequest) => void;
  rank: (request: RankDialogRequest) => void;
}

export interface GameplayDialogBindings {
  positionKey: () => string;
  isClueCurrent: (owner: string, clue: GameplayClue) => boolean;
  onClueReleased: (request: ClueDialogRequest) => void;
}

/** 原生弹层保留各自的宿主、所有者和确认语义。 */
@ObservedV2
export class GameplayDialogHost implements GameplayDialogExposure {
  @Trace textClue: GameplayClue | null = null;
  @Trace combinationSequenceActive: boolean = false;
  @Trace completionNotice: CompletionNoticeRequest | null = null;
  @Trace seenCompletionRevision: number = 0;
  @Trace rankNotice: RankDialogRequest | null = null;
  @Trace sheet: GameplaySheet | null = null;
  @Trace sheetVisible: boolean = false;
  @Trace sheetRevision: number = 0;
  @Trace choicePrompted: boolean = false;
  @Trace private clueDialog: ClueDialogRequest | null = null;
  private combinationQueue: GameplayClue[] = [];
  private combinationOwner: string = '';
  private combinationRevision: number = 0;
  private sheetOwner: string = '';
  private sheetMounted: boolean = false;
  private readonly hintBackdropOwner: Object = new Object();
  private readonly hintSheetStyle: StarwardSheetStyle = new StarwardSheetStyle();
  private readonly inputs: GameplayPageInputs;
  private readonly sources: GameplayPageSources;
  private readonly gate: GameplayOverlayGate;
  private readonly media: GameplayMediaController;
  private readonly builders: GameplayDialogBuilders;
  private readonly bindings: GameplayDialogBindings;
  private readonly promptSource: () => GameplayDialogAction;

  constructor(inputs: GameplayPageInputs, sources: GameplayPageSources, gate: GameplayOverlayGate,
    media: GameplayMediaController, builders: GameplayDialogBuilders, bindings: GameplayDialogBindings,
    promptSource: () => GameplayDialogAction = (): GameplayDialogAction => {
      const action: PromptAction = sources.uiContext().getPromptAction();
      const dialogAction: GameplayDialogAction = {
        openCustomDialog: (options: promptAction.CustomDialogOptions) => action.openCustomDialog(options),
        closeCustomDialog: (id: number) => action.closeCustomDialog(id)
      };
      return dialogAction;
    }) {
    this.inputs = inputs;
    this.sources = sources;
    this.gate = gate;
    this.media = media;
    this.builders = builders;
    this.bindings = bindings;
    this.promptSource = promptSource;
  }

  private get play(): GameplayViewModel { return this.sources.play(); }

  private prompt(): GameplayDialogAction | null {
    try { return this.promptSource(); } catch { return null; }
  }

  private async openDialog(request: GameplayDialogRequest, options: promptAction.CustomDialogOptions,
    isCurrent: () => boolean, onFailure: () => void): Promise<void> {
    try {
      request.id = await request.action.openCustomDialog(options);
      if (request.closing || !isCurrent()) { this.closeDialog(request, onFailure); }
    } catch {
      onFailure();
    }
  }

  private closeDialog(request: GameplayDialogRequest, onFailure: () => void): void {
    // 打开尚未返回时保留关闭意图，取得 ID 后再清理原生窗口。
    if (request.id < 0 || request.nativeDismissed) { return; }
    try { request.action.closeCustomDialog(request.id); } catch { onFailure(); }
  }

  gameplaySheetOwnerCurrent(): boolean {
    return this.inputs.foreground && !this.inputs.accountCovered && !this.inputs.narrativeCovered && this.gate.gameplayOwnerCurrent() &&
      this.sheetOwner.length > 0 && this.sheetOwner === this.bindings.positionKey() && (this.sheet === 'choice' ?
      this.play.currentLevel()?.question?.kind === 'choice' : hasHints(this.play.snapshot, readableQuestionId(this.play)));
  }

  openGameplaySheet(kind: GameplaySheet, prompted: boolean = false): void {
    if (!this.inputs.foreground || this.inputs.accountCovered || !this.gate.questionInteractionReady(true) ||
      this.play.automaticClue !== null || this.bindings.positionKey().length === 0 || (kind === 'hint' &&
      !hasHints(this.play.snapshot, readableQuestionId(this.play)))) { return; }
    this.media.stopInlineVideo();
    StarwardKeyboard.dismiss(this.sources.uiContext());
    this.sheetOwner = this.bindings.positionKey();
    this.sheetRevision++;
    this.sheet = kind;
    this.choicePrompted = kind === 'choice' && prompted;
    this.sheetVisible = true;
  }

  closeGameplaySheet(invalidOwner: boolean = false): void {
    if (this.sheet === null || (!invalidOwner && this.media.closeClueMedia())) { return; }
    if (invalidOwner) {
      this.sheetOwner = '';
      this.media.viewer.close(this.media.viewer.sessionId, true);
      this.media.videoViewer.close(this.media.videoViewer.sessionId, true);
      if (this.media.viewer.closing) { this.media.viewer.disappeared(this.media.viewer.sessionId); }
      if (this.media.videoViewer.closing) { this.media.videoViewer.disappeared(this.media.videoViewer.sessionId); }
    }
    this.media.stopInlineVideo();
    this.sheetVisible = false;
    this.choicePrompted = false;
    if (invalidOwner || !this.sheetMounted) { this.finishGameplaySheet(this.sheetRevision); }
  }

  private finishGameplaySheet(revision: number): void {
    if (revision !== this.sheetRevision) { return; }
    if (this.sheet === 'hint') { this.sources.modalBackdrop().hide(this.hintBackdropOwner); }
    this.sheetMounted = false;
    this.sheetOwner = '';
    this.sheet = null;
    this.sheetVisible = false;
    this.choicePrompted = false;
  }

  gameplaySheetOptions(): SheetOptions {
    const revision: number = this.sheetRevision;
    return this.hintSheetStyle.apply({ height: SheetSize.FIT_CONTENT, preferType: SheetType.BOTTOM,
      maskColor: Color.Transparent,
      onWillAppear: () => {
        if (revision === this.sheetRevision && this.sheet === 'hint' && this.sheetVisible) {
          this.sheetMounted = true;
          this.sources.modalBackdrop().show(this.hintBackdropOwner);
        }
      },
      onWillDismiss: (action: DismissSheetAction) => {
        if (revision !== this.sheetRevision || this.media.closeClueMedia()) { return; }
        this.closeGameplaySheet();
        action.dismiss();
      },
      onDisappear: () => this.finishGameplaySheet(revision) });
  }

  chooseOption(key: string): void {
    if (!this.gate.questionMediaReady('choice') || !this.play.answerEditable() || !this.media.currentOption(key)) { return; }
    this.play.editAnswer(key);
    this.closeGameplaySheet();
  }

  dismissChoicePopup(revision: number): boolean {
    if (revision !== this.sheetRevision || this.sheet !== 'choice' || this.media.closeClueMedia()) { return false; }
    this.closeGameplaySheet();
    return true;
  }

  choicePopupStateChanged(revision: number, visible: boolean): void {
    if (revision !== this.sheetRevision || this.sheet !== 'choice') { return; }
    if (visible) { this.sheetMounted = true; } else { this.finishGameplaySheet(revision); }
  }

  currentCombinations(): GameplayClue[] {
    return this.play.visible && this.play.error.length === 0 ? combinationClues(this.play.snapshot) : [];
  }

  private isCombinationCurrent(owner: string, clue: GameplayClue): boolean {
    return this.play.imageOwnerKey() === owner && this.currentCombinations().some((actual: GameplayClue) =>
      actual.id === clue.id && JSON.stringify(actual) === JSON.stringify(clue));
  }

  private isDialogClueCurrent(request: ClueDialogRequest, clue: GameplayClue): boolean {
    return request.combination ? this.isCombinationCurrent(request.owner, clue) : this.bindings.isClueCurrent(request.owner, clue);
  }

  openLatestCombination(): void {
    const clues: GameplayClue[] = this.currentCombinations();
    if (!this.gate.questionInteractionReady() || !this.gate.showCombinationLauncher(clues.length > 0) || this.clueDialog !== null) { return; }
    const clue: GameplayClue | undefined = clues[clues.length - 1];
    if (clue !== undefined) { this.openClueDialog(clue, this.play.imageOwnerKey(), true); }
  }

  interruptCombinationSequence(): void {
    if (this.play.finaleStage === 'combination') {
      this.play.cancelAutomaticClues();
    } else if (this.combinationRevision > 0) {
      this.play.cancelRankUpPresentation();
    }
    this.clearCombinationSequence();
  }

  private clearCombinationSequence(): void {
    this.combinationQueue = [];
    this.combinationOwner = '';
    this.combinationRevision = 0;
    this.combinationSequenceActive = false;
  }

  private showNextCombination(): void {
    if (!this.combinationSequenceActive) { return; }
    if (!this.inputs.foreground) {
      this.interruptCombinationSequence();
      return;
    }
    while (this.combinationQueue.length > 0) {
      const clue: GameplayClue | undefined = this.combinationQueue.shift();
      if (clue !== undefined && this.isCombinationCurrent(this.combinationOwner, clue)) {
        this.openClueDialog(clue, this.combinationOwner, true, true);
        return;
      }
    }
    const revision: number = this.combinationRevision;
    this.clearCombinationSequence();
    this.play.finishCompletionPresentation(revision);
  }

  hasClueDialog(): boolean { return this.clueDialog !== null; }

  isClueDialog(request: ClueDialogRequest): boolean { return this.clueDialog === request; }

  private failClueDialog(request: ClueDialogRequest): void {
    if (request.sequence && this.clueDialog === request) { this.interruptCombinationSequence(); }
    this.releaseClueDialog(request);
  }

  async openClueDialog(clue: GameplayClue, owner: string, combination: boolean = false, sequence: boolean = false,
    onClosed?: (dismissed: boolean) => void): Promise<void> {
    const width: number = clueDialogWidth(this.inputs);
    const action: GameplayDialogAction | null = width >= 160 && clueDialogHeight(this.inputs) >= 120 &&
      this.clueDialog === null ? this.prompt() : null;
    if (action === null) {
      if (sequence) { this.interruptCombinationSequence(); }
      onClosed?.(false);
      return;
    }
    const request = new ClueDialogRequest(action, owner, combination, sequence, onClosed);
    this.media.stopInlineVideo();
    this.clueDialog = request;
    this.textClue = clue;
    this.sources.modalBackdrop().show(request);
    await this.openDialog(request, {
      builder: () => { this.builders.clue(request); },
      alignment: DialogAlignment.Center, width, cornerRadius: STARWARD_RADIUS_PANEL,
      isModal: true, autoCancel: !combination, showInSubWindow: false,
      keyboardAvoidMode: KeyboardAvoidMode.NONE,
      backgroundColor: $r('app.color.raised'), backgroundBlurStyle: BlurStyle.NONE,
      maskColor: Color.Transparent, dialogTransition: starwardDialogTransition(this.inputs.reducedMotion),
      onWillDismiss: (action: DismissDialogAction) => {
        if (combination && action.reason === DismissReason.TOUCH_OUTSIDE) { return; }
        if (this.clueDialog !== request || !this.media.closeClueMedia()) {
          if (this.clueDialog === request) { this.media.stopInlineVideo(); }
          request.closing = true;
          request.nativeDismissed = true;
          action.dismiss();
        }
      },
      onDidDisappear: () => this.releaseClueDialog(request, true)
    }, () => this.clueDialog === request && this.isDialogClueCurrent(request, clue), () => this.failClueDialog(request));
  }


  closeClueDialog(invalidOwner: boolean = false): void {
    const request: ClueDialogRequest | null = this.clueDialog;
    if (request === null) { return; }
    if (!invalidOwner && this.media.closeClueMedia()) { return; }
    this.media.stopInlineVideo();
    const closing: boolean = request.closing;
    request.closing = true;
    if (invalidOwner) {
      if (request.sequence) { this.interruptCombinationSequence(); }
      this.media.viewer.close(this.media.viewer.sessionId, true);
      this.media.viewer.disappeared(this.media.viewer.sessionId);
      this.media.videoViewer.close(this.media.videoViewer.sessionId, true);
      this.media.videoViewer.disappeared(this.media.videoViewer.sessionId);
      this.releaseClueDialog(request);
    }
    if (!closing) { this.closeDialog(request, () => this.failClueDialog(request)); }
  }

  private releaseClueDialog(request: ClueDialogRequest, dismissed: boolean = false): void {
    this.sources.modalBackdrop().hide(request);
    if (this.clueDialog === request) {
      this.media.stopInlineVideo();
      this.bindings.onClueReleased(request);
      this.clueDialog = null;
      this.textClue = null;
      if (dismissed && request.sequence) { this.showNextCombination(); }
      request.onClosed?.(dismissed);
    }
  }

  currentTextClueOwner(owner: string): boolean {
    return this.clueDialog?.owner === owner && !this.clueDialog.closing && this.textClue !== null &&
      this.isDialogClueCurrent(this.clueDialog, this.textClue);
  }

  private isCompletionNoticeCurrent(request: CompletionNoticeRequest): boolean {
    return this.completionNotice === request && this.inputs.foreground && !this.inputs.accountCovered &&
      !this.inputs.narrativeCovered && this.gate.gameplayOwnerCurrent() &&
      this.play.snapshot?.detail.status === 'completed' && this.play.imageOwnerKey() === request.owner &&
      (request.finale ? this.play.finaleStage === 'notice' : !request.hasResults ||
        this.combinationQueue.some((clue: GameplayClue) => this.isCombinationCurrent(request.owner, clue)));
  }

  private syncCelebrationBackdrop(): void {
    const tone: StarwardCelebrationTone = this.completionNotice !== null ?
      (this.completionNotice.finale ? 'finale' : 'combination') : this.rankNotice !== null ? 'rank' : 'none';
    this.sources.celebrationBackdropChanged(tone);
  }

  private celebrationFits(): boolean {
    return celebrationNoticeWidth(this.inputs) >= 160 && clueDialogHeight(this.inputs) >= 120;
  }

  private celebrationOptions(builder: () => void, autoCancel: boolean, onDidDisappear: () => void,
    onWillDismiss?: (action: DismissDialogAction) => void): promptAction.CustomDialogOptions {
    return {
      builder, alignment: DialogAlignment.Center, width: celebrationNoticeWidth(this.inputs), cornerRadius: 0,
      isModal: true, showInSubWindow: false, keyboardAvoidMode: KeyboardAvoidMode.NONE,
      systemMaterial: uiMaterial.Material.empty,
      backgroundColor: Color.Transparent, backgroundBlurStyle: BlurStyle.NONE, maskColor: Color.Transparent,
      dialogTransition: starwardDialogTransition(this.inputs.reducedMotion),
      maskTransition: starwardMaskTransition(this.inputs.reducedMotion), autoCancel, onWillDismiss, onDidDisappear
    };
  }

  acknowledgeCompletionNotice(request: CompletionNoticeRequest): void {
    if (request.closing || !this.isCompletionNoticeCurrent(request)) { return; }
    request.acknowledged = request.hasResults || request.finale;
    request.closing = true;
    this.closeDialog(request, () => this.releaseCompletionNotice(request));
  }

  private async openCompletionNotice(owner: string, count: number, hasResults: boolean, revision: number,
    finale: boolean = false): Promise<void> {
    const action: GameplayDialogAction | null = this.celebrationFits() ? this.prompt() : null;
    if (action === null) {
      this.syncCelebrationBackdrop();
      this.interruptCombinationSequence();
      if (finale) { this.play.cancelAutomaticClues(); } else { this.play.cancelRankUpPresentation(); }
      return;
    }
    const request = new CompletionNoticeRequest(action, owner, count, hasResults, revision, finale);
    this.completionNotice = request;
    this.syncCelebrationBackdrop();
    const options = this.celebrationOptions(() => { this.builders.completion(request); }, !hasResults && !finale, () => {
      request.nativeDismissed = true;
      this.releaseCompletionNotice(request, true);
    }, hasResults || finale ? () => {} : undefined);
    await this.openDialog(request, options, () => this.isCompletionNoticeCurrent(request),
      () => this.releaseCompletionNotice(request));
  }


  cancelCompletionNotice(): void {
    const request: CompletionNoticeRequest | null = this.completionNotice;
    if (request === null) { return; }
    const closing: boolean = request.closing;
    request.closing = true;
    this.releaseCompletionNotice(request);
    if (!closing) { this.closeDialog(request, () => this.releaseCompletionNotice(request)); }
  }

  private releaseCompletionNotice(request: CompletionNoticeRequest, dismissed: boolean = false): void {
    if (this.completionNotice !== request) { return; }
    const completed: boolean = dismissed && this.isCompletionNoticeCurrent(request);
    this.completionNotice = null;
    this.syncCelebrationBackdrop();
    if (request.finale) {
      if (completed && request.acknowledged) { this.play.acknowledgeFinale(request.revision); }
      else { this.play.cancelAutomaticClues(); }
      return;
    }
    if (completed && request.acknowledged) {
      this.showNextCombination();
    } else {
      this.interruptCombinationSequence();
      if (completed && !request.hasResults) {
        this.play.finishCompletionPresentation(request.revision);
      } else {
        this.play.cancelRankUpPresentation();
      }
    }
  }

  completionReady(): boolean {
    const snapshot: GameplaySnapshot | null = this.play.snapshot;
    if (this.gate.imageCoverVisible() || !this.inputs.foreground || !this.play.visible ||
      snapshot === null || snapshot.detail.status !== 'completed' ||
      this.sheet !== null) { return false; }
    const needsNotice: boolean = this.play.finaleStage === 'notice' ||
      (snapshot.presentation.completionStyle !== 'finale' && snapshot.detail.totalLevels > 1);
    return !needsNotice || (this.gate.questionInteractionReady() && this.celebrationFits());
  }

  validateSheetOwner(): void {
    if (this.sheet !== null && !this.gameplaySheetOwnerCurrent()) { this.closeGameplaySheet(true); }
    if (this.choicePrompted && (!this.play.answerEditable() || this.media.currentOption(this.play.draftAnswer))) {
      this.choicePrompted = false;
    }
  }

  validateDialogOwners(): void {
    if (this.combinationSequenceActive && (this.combinationOwner !== this.play.imageOwnerKey() ||
      this.currentCombinations().length === 0)) { this.interruptCombinationSequence(); }
    if (this.completionNotice !== null && !this.isCompletionNoticeCurrent(this.completionNotice)) {
      this.cancelCompletionNotice();
    }
    if (this.clueDialog !== null && this.textClue !== null &&
      !this.isDialogClueCurrent(this.clueDialog, this.textClue)) { this.closeClueDialog(true); }
  }

  completionChanged(): void {
    const revision: number = this.play.completionRevision;
    if (revision <= 0 || revision === this.seenCompletionRevision) {
      this.seenCompletionRevision = revision;
      return;
    }
    const snapshot: GameplaySnapshot | null = this.play.snapshot;
    if (snapshot === null || !this.completionReady()) { return; }
    if (this.play.finaleStage === 'notice') {
      this.seenCompletionRevision = revision;
      this.openCompletionNotice(this.play.imageOwnerKey(), snapshot.detail.completedLevels, false, revision, true);
    } else if (snapshot.presentation.completionStyle === 'finale') {
      this.seenCompletionRevision = revision;
    } else if (snapshot.detail.totalLevels > 1) {
      this.seenCompletionRevision = revision;
      this.cancelCompletionNotice();
      const owner: string = this.play.imageOwnerKey();
      this.combinationQueue = this.play.completionClues.filter((clue: GameplayClue) =>
        this.isCombinationCurrent(owner, clue));
      const hasResults: boolean = this.combinationQueue.length > 0;
      if (hasResults) {
        this.combinationOwner = owner;
        this.combinationRevision = revision;
        this.combinationSequenceActive = true;
      }
      this.openCompletionNotice(owner, snapshot.detail.completedLevels, hasResults, revision);
    }
  }

  finaleAdvanced(): void {
    if (this.gate.imageCoverVisible() || !this.inputs.foreground || !this.play.visible || this.play.error.length > 0 ||
      this.play.snapshot?.detail.status !== 'completed') { return; }
    const revision: number = this.play.completionRevision;
    if (this.play.finaleStage === 'destination' && resolveFinalDestination(this.play.finaleStage, this.play.visible,
      this.play.error, this.play.currentFinaleTarget()) === null) {
      this.play.dismissFinaleDestination(revision);
    }
    if (this.play.finaleStage !== 'combination' || this.combinationSequenceActive) { return; }
    this.combinationOwner = this.play.imageOwnerKey();
    this.combinationRevision = revision;
    this.combinationQueue = this.play.completionClues.filter((clue: GameplayClue) =>
      this.isCombinationCurrent(this.combinationOwner, clue));
    this.combinationSequenceActive = true;
    this.showNextCombination();
  }

  rankReady(): boolean {
    return this.play.rankUp !== null && this.inputs.foreground && !this.inputs.accountCovered &&
      this.play.visible && this.play.error.length === 0 && this.play.imageOwnerKey().length > 0 &&
      this.play.automaticClue === null && this.seenCompletionRevision === this.play.completionRevision &&
      this.gate.questionInteractionReady() && this.celebrationFits();
  }

  activeRankCurrent(): boolean { return this.rankNotice !== null && this.isRankNoticeCurrent(this.rankNotice); }

  rankChanged(): void {
    if (this.rankNotice !== null) {
      if (!this.activeRankCurrent()) { this.cancelRankNotice(); }
      return;
    }
    const rank: GameplayRankUp | null = this.play.rankUp;
    if (rank !== null && this.rankReady()) {
      void this.openRankNotice(rank);
    }
  }

  private isRankNoticeCurrent(request: RankDialogRequest): boolean {
    return this.rankNotice === request && this.play.rankUp === request.rank && this.inputs.foreground &&
      !this.inputs.accountCovered && !this.inputs.narrativeCovered && this.gate.gameplayOwnerCurrent() &&
      this.play.imageOwnerKey() === request.owner;
  }

  acknowledgeRankNotice(request: RankDialogRequest): void {
    if (request.closing || !this.isRankNoticeCurrent(request)) { return; }
    request.closing = true;
    this.closeDialog(request, () => this.releaseRankNotice(request));
  }

  private async openRankNotice(rank: GameplayRankUp): Promise<void> {
    const action: GameplayDialogAction | null = this.prompt();
    if (action === null) {
      this.syncCelebrationBackdrop();
      this.play.dismissRankUp(rank);
      return;
    }
    const request = new RankDialogRequest(action, this.play.imageOwnerKey(), rank);
    this.rankNotice = request;
    this.syncCelebrationBackdrop();
    const options = this.celebrationOptions(() => { this.builders.rank(request); }, false,
      () => this.releaseRankNotice(request), (action: DismissDialogAction) => {
        if (action.reason === DismissReason.TOUCH_OUTSIDE) { return; }
        request.closing = true;
        request.nativeDismissed = true;
        action.dismiss();
      });
    await this.openDialog(request, options, () => this.isRankNoticeCurrent(request), () => this.releaseRankNotice(request));
  }


  cancelRankNotice(): void {
    const request: RankDialogRequest | null = this.rankNotice;
    if (request === null) { return; }
    const wasClosing: boolean = request.closing;
    request.closing = true;
    this.releaseRankNotice(request);
    if (!wasClosing) { this.closeDialog(request, () => this.releaseRankNotice(request)); }
  }

  private releaseRankNotice(request: RankDialogRequest): void {
    if (this.rankNotice !== request) { return; }
    this.rankNotice = null;
    this.syncCelebrationBackdrop();
    this.play.dismissRankUp(request.rank);
  }
}
