import { StarwardImageOrigins } from '../../ui/media/StarwardImageOrigins';
import { common } from '@kit.AbilityKit';
import { isNarrativeClue, nextNarrativeAttention } from '../../business/GameplayClues';
import { GameplayClue, GameplayCompletionTarget, GameplaySnapshot } from '../../business/GameplayModels';
import { isLegacyInternalLink, LegacyRichBlock, LegacyRichSpan, legacyRichBlocks } from '../../business/LegacyRichContent';
import { externalClueLinkHref, openExternalClueLink } from '../../platform/network/ExternalClueLink';
import { QuestNarrativeAttentionPreference } from '../../platform/storage/QuestNarrativeAttentionPreference';
import { StarwardFeedback } from '../../ui/core/StarwardFeedback';
import { StarwardKeyboard } from '../../ui/core/StarwardKeyboard';
import { ExternalLinkHandoff, ExternalLinkHandoffOutcome } from '../ExternalLinkHandoff';
import { GameplayViewModel } from '../GameplayViewModel';
import { ClueDialogRequest, GameplayDialogHost } from './GameplayDialogHost';
import { GameplayMediaController } from './GameplayMediaController';
import { GameplayOverlayGate } from './GameplayOverlayGate';
import { GameplayPageInputs, GameplayPageSources } from './GameplayPageInputs';
import { cluesForLevel, legacyQuestionText, readableQuestionId, resolveFinalDestination } from './GameplayQuestionProjection';

@ObservedV2
export class GameplayClueFlow {
  @Trace openedNarrativeIds: string[] = [];
  @Trace attentionHeight: number = 80;
  @Trace attentionReserveOwner: string = '';
  @Trace destinationHeight: number = 0;
  @Trace destinationLaunching: boolean = false;
  private attentionAccount: string = '';
  private attentionAssignment: string = '';
  private readonly clueLinkHandoff: ExternalLinkHandoff = new ExternalLinkHandoff(
    () => { this.destinationLaunching = false; }, () => this.showClueLinkFailure());
  private readonly inputs: GameplayPageInputs;
  private readonly sources: GameplayPageSources;
  private readonly gate: GameplayOverlayGate;
  private readonly dialogs: GameplayDialogHost;
  private readonly media: GameplayMediaController;
  private readonly positionKey: () => string;

  constructor(inputs: GameplayPageInputs, sources: GameplayPageSources, gate: GameplayOverlayGate,
    dialogs: GameplayDialogHost, media: GameplayMediaController, positionKey: () => string) {
    this.inputs = inputs;
    this.sources = sources;
    this.gate = gate;
    this.dialogs = dialogs;
    this.media = media;
    this.positionKey = positionKey;
  }

  private get play(): GameplayViewModel { return this.sources.play(); }

  validateHandoffOwner(): void {
    if (this.attentionReserveOwner !== this.positionKey()) { this.attentionReserveOwner = ''; }
    this.clueLinkHandoff.validateOwner();
  }

  updateHandoff(foreground: boolean): ExternalLinkHandoffOutcome {
    return foreground ? this.clueLinkHandoff.resumeForeground() : this.clueLinkHandoff.suspendForBackground();
  }

  clearHandoff(): void { this.clueLinkHandoff.clear(); }

  releaseReading(request: ClueDialogRequest): void {
    if (this.clueLinkHandoff.ownsReading(request)) { this.clueLinkHandoff.clear(); }
  }

  dismissFinalDestination(): void {
    if (this.gate.imageCoverVisible()) { return; }
    this.clearHandoff();
    this.play.dismissFinaleDestination(this.play.completionRevision);
  }

  automaticClueReady(): boolean {
    return this.inputs.foreground && this.inputs.viewportWidth > 0 && this.inputs.viewportHeight > 0 &&
      this.gate.questionInteractionReady();
  }

  validateAutomaticClueOwner(): void {
    const clue: GameplayClue | null = this.play.automaticClue;
    if (clue !== null && !this.isClueCurrent(this.media.imageOwner(), clue)) { this.play.cancelAutomaticClues(); }
  }

  openInlineClueMedia(request: ClueDialogRequest, partIndex: number, inline: boolean = false,
    origins?: StarwardImageOrigins): void {
    const clue: GameplayClue | null = this.dialogs.textClue;
    if (clue === null) { return; }
    this.media.openInlineClueMedia(clue, partIndex, inline, request.combination, () =>
      this.inputs.foreground && this.dialogs.isClueDialog(request) && this.dialogs.textClue === clue &&
      this.dialogs.currentTextClueOwner(request.owner), origins);
  }

  loadNarrativeAttention(): void {
    const assignment = this.play.snapshot?.detail;
    const account: string = this.inputs.playerId;
    const id: string = this.play.visible && assignment?.player === account ? assignment.id : '';
    if (this.attentionAccount === account && this.attentionAssignment === id) { return; }
    this.attentionAccount = account;
    this.attentionAssignment = id;
    const context = this.sources.uiContext().getHostContext() as common.UIAbilityContext | undefined;
    this.openedNarrativeIds = context && account.length > 0 && id.length > 0 ?
      QuestNarrativeAttentionPreference.load(context, account, id) : [];
  }

  attentionClue(): GameplayClue | null {
    const snapshot: GameplaySnapshot | null = this.play.snapshot;
    if (!this.inputs.foreground || this.inputs.narrativeCovered || this.inputs.playerId.length === 0 ||
      snapshot?.detail.player !== this.inputs.playerId || !this.play.visible || this.play.error.length > 0 ||
      !this.gate.questionPresentationReady() || this.play.automaticClue !== null || this.play.finaleStage !== 'idle' ||
      this.inputs.viewportWidth - this.inputs.leftInset - this.inputs.rightInset < 250 || this.inputs.viewportHeight <= 0) { return null; }
    return nextNarrativeAttention(snapshot, this.play.currentLevel(), this.openedNarrativeIds);
  }

  openPendingNarrative(id: string): void {
    if (!this.gate.questionInteractionReady()) { return; }
    const pending: GameplayClue | null = this.attentionClue();
    if (pending?.id === id) { this.openGrantedNarrative(pending, true); }
  }

  private openGrantedNarrative(clue: GameplayClue, fromAttention: boolean): void {
    const assignment = this.play.snapshot?.detail;
    const account: string = this.inputs.playerId;
    if (!this.inputs.foreground || this.inputs.narrativeCovered || assignment === undefined || account.length === 0 ||
      assignment.player !== account || !this.sources.openNarrativeClue(assignment.id, clue.id, clue.narrative)) { return; }
    if (fromAttention) { this.attentionReserveOwner = this.positionKey(); }
    this.loadNarrativeAttention();
    if (!this.openedNarrativeIds.includes(clue.id)) {
      this.openedNarrativeIds = this.openedNarrativeIds.concat([clue.id]).slice(-128);
      const context = this.sources.uiContext().getHostContext() as common.UIAbilityContext | undefined;
      if (context) { QuestNarrativeAttentionPreference.save(context, account, assignment.id, this.openedNarrativeIds); }
    }
  }

  isClueCurrent(owner: string, clue: GameplayClue): boolean {
    if (this.media.imageOwner() !== owner || !this.play.visible || this.play.error.length > 0) { return false; }
    const snapshot: GameplaySnapshot | null = this.play.snapshot;
    if (snapshot === null || snapshot.detail.player !== this.inputs.playerId) { return false; }
    const canUseSessionGrants: boolean = snapshot.detail.status === 'completed' ||
      (snapshot.detail.status === 'active' && this.play.isEntryClue(clue));
    const grants: GameplayClue[] = this.play.automaticClue === clue && canUseSessionGrants ?
      snapshot.clues : cluesForLevel(this.play, this.inputs.playerId, this.play.currentLevel());
    return grants.some((actual: GameplayClue) =>
      actual.id === clue.id && JSON.stringify(actual) === JSON.stringify(clue));
  }

  openClue(id: string): void {
    if (!this.gate.questionInteractionReady() || this.dialogs.hasClueDialog() || this.play.automaticClue !== null) { return; }
    const grants: GameplayClue[] = cluesForLevel(this.play, this.inputs.playerId, this.play.currentLevel());
    const clue: GameplayClue | undefined = grants.find((item: GameplayClue) => item.id === id);
    if (clue === undefined) { return; }
    const owner: string = this.media.imageOwner();
    if (clue.kind === 'text') {
      this.dialogs.openClueDialog(clue, owner);
    } else if (clue.kind === 'image') {
      this.media.openClueImage(clue, () => this.isClueCurrent(owner, clue));
    } else if (clue.kind === 'link') {
      this.launchClueLink(clue.content.url, null, () => this.isClueCurrent(owner, clue));
    } else if (isNarrativeClue(clue)) {
      this.openGrantedNarrative(clue, false);
    } else if (clue.kind === 'video' && this.inputs.foreground) {
      if (this.media.openClueVideo(clue, () => this.inputs.foreground && this.isClueCurrent(owner, clue))) {
        this.play.cancelAutoAdvance();
      }
    }
  }

  automaticClueChanged(): void {
    const clue: GameplayClue | null = this.play.automaticClue;
    if (clue === null || !this.inputs.foreground || this.inputs.viewportWidth <= 0 || this.inputs.viewportHeight <= 0) { return; }
    const owner: string = this.media.imageOwner();
    const current = (): boolean => this.inputs.foreground && this.play.automaticClue === clue &&
      this.isClueCurrent(owner, clue);
    if (!current()) {
      this.play.cancelAutomaticClues();
      return;
    }
    if (!this.automaticClueReady()) { return; }
    const finish = (allowAdvance: boolean): void => {
      if (current()) { this.play.finishAutomaticClue(clue, allowAdvance); }
    };
    if (clue.kind === 'text') {
      this.dialogs.openClueDialog(clue, owner, false, false, (dismissed: boolean) => {
        if (!current()) { return; }
        if (dismissed) { finish(true); } else { this.play.cancelAutomaticClues(); }
      });
      return;
    }
    if (clue.kind === 'image') {
      if (!this.media.openClueImage(clue, current, () => finish(true))) {
        this.play.cancelAutomaticClues();
      }
      return;
    }
    if (!this.media.openClueVideo(clue, current, finish)) {
      this.play.cancelAutomaticClues();
    }
  }

  openQuestionLegacyLink(levelId: string, index: number, hint: boolean, href: string): void {
    if (levelId !== readableQuestionId(this.play) || !this.gate.questionMediaReady(hint ? 'hint' : null)) { return; }
    const source: string = legacyQuestionText(this.play.snapshot, levelId, index, hint);
    if (!legacyRichBlocks(source).some((part: LegacyRichBlock) =>
      part.spans.some((span: LegacyRichSpan) => span.linkTarget === href))) { return; }
    const owner: string = this.media.imageOwner();
    StarwardKeyboard.dismiss(this.sources.uiContext());
    if (isLegacyInternalLink(href)) {
      this.media.stopInlineVideo();
      if (hint) { this.dialogs.closeGameplaySheet(); }
      if (!this.sources.openJourneyLink(href)) { this.showClueLinkFailure(); }
    } else {
      this.launchClueLink(href, null, () => this.play.visible && owner === this.media.imageOwner() &&
        levelId === readableQuestionId(this.play) && source === legacyQuestionText(this.play.snapshot, levelId, index, hint));
    }
  }

  openClueLink(request: ClueDialogRequest, href: string): void {
    if (this.media.viewer.visible || this.media.viewer.closing ||
      this.media.videoViewer.visible || this.media.videoViewer.closing) { return; }
    this.launchClueLink(href, request, () => this.dialogs.isClueDialog(request) && this.dialogs.currentTextClueOwner(request.owner));
  }

  showClueLinkFailure(): void {
    StarwardFeedback.toast(this.sources.uiContext(), '暂时无法打开链接，请重试。');
  }

  private launchClueLink(href: string, dialog: ClueDialogRequest | null,
    isCurrent: () => boolean, destination: boolean = false): void {
    void this.clueLinkHandoff.start({
      readingOwner: dialog,
      isCurrent: isCurrent,
      isForeground: () => this.inputs.foreground,
      open: () => {
        this.media.stopInlineVideo();
        this.destinationLaunching = destination;
        this.play.cancelAutoAdvance();
        const context = this.sources.uiContext().getHostContext() as common.UIAbilityContext | undefined;
        return openExternalClueLink(context, href);
      }
    });
  }

  finalDestination(): GameplayCompletionTarget | null {
    return resolveFinalDestination(this.play.finaleStage, this.play.visible, this.play.error, this.play.currentFinaleTarget());
  }

  openFinalDestination(): void {
    if (this.gate.imageCoverVisible()) { return; }
    const target: GameplayCompletionTarget | null = this.finalDestination();
    if (target === null) { return; }
    if (target.kind === 'narrative') {
      const assignmentId: string = this.play.snapshot?.detail.id ?? '';
      this.sources.openNarrative(assignmentId, target.id);
      return;
    }
    const href: string = externalClueLinkHref(target.url);
    const revision: number = this.play.completionRevision;
    const owner: string = this.play.imageOwnerKey();
    this.launchClueLink(href, null, () => this.play.completionRevision === revision &&
      this.play.imageOwnerKey() === owner && externalClueLinkHref(this.finalDestination()?.url ?? '') === href, true);
  }
}
