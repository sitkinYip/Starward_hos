import { common } from '@kit.AbilityKit';
import { UIContext } from '@kit.ArkUI';
import { clueImageSources } from '../../business/GameplayClues';
import { GameplayClue, GameplayContentBlock, GameplayOption, GameplaySnapshot } from '../../business/GameplayModels';
import { LegacyRichBlock, legacyImageSources, legacyRichBlocks } from '../../business/LegacyRichContent';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { QuestionImageResult } from '../../platform/media/QuestionImageLoader';
import { StarwardImageViewerState } from '../../ui/media/StarwardImageViewerState';
import { StarwardKeyboard } from '../../ui/core/StarwardKeyboard';
import { starwardMediaCoverOptions } from '../../ui/media/StarwardMediaCover';
import { StarwardVideoViewerState } from '../../ui/media/StarwardVideoViewer';
import { GameplayViewModel } from '../GameplayViewModel';
import { GameplayMediaExposure } from './GameplayOverlayGate';
import { GameplayPageInputs, GameplaySheet } from './GameplayPageInputs';
import { blockImages, currentOption, legacyQuestionText, questionLegacyNodeId, readableQuestionId } from
  './GameplayQuestionProjection';

export interface GameplayMediaBindings {
  uiContext: () => UIContext;
  questionMediaReady: (fromSheet: GameplaySheet | null) => boolean;
  sheetCurrent: (kind: GameplaySheet) => boolean;
  setVideo: (open: boolean) => void;
  whenQuiet: () => Promise<boolean>;
}

/** 管理答题页的媒体会话、题图所有者以及播放前的配乐暂停。 */
@ObservedV2
export class GameplayMediaController implements GameplayMediaExposure {
  readonly imageCache: QuestionImageCache;
  @Trace viewer: StarwardImageViewerState;
  @Trace videoViewer: StarwardVideoViewerState;
  @Trace inlineVideo: StarwardVideoViewerState;
  @Trace inlineVideoSlot: string = '';
  @Trace journeyVideoOpen: boolean = false;
  private inlineVideoRevision: number = 0;
  private bgmMounted: boolean = false;
  private readonly inputs: GameplayPageInputs;
  private readonly playSource: () => GameplayViewModel;
  private readonly bindings: GameplayMediaBindings;

  constructor(inputs: GameplayPageInputs, play: () => GameplayViewModel, bindings: GameplayMediaBindings,
    videoViewer: StarwardVideoViewerState = new StarwardVideoViewerState(false, true),
    inlineVideo: StarwardVideoViewerState = new StarwardVideoViewerState(true, true)) {
    this.inputs = inputs;
    this.playSource = play;
    this.bindings = bindings;
    this.imageCache = new QuestionImageCache(() => this.imageCacheOwner());
    this.viewer = new StarwardImageViewerState(this.imageCache);
    this.videoViewer = videoViewer;
    this.inlineVideo = inlineVideo;
  }

  private get play(): GameplayViewModel { return this.playSource(); }

  questionImageOwner(id: string): string { return `${this.play.imageOwnerKey()}:${id}`; }

  imageOwner(): string { return this.questionImageOwner(this.play.currentLevel()?.id || ''); }

  imageCacheOwner(): string {
    const snapshot: GameplaySnapshot | null = this.play.snapshot;
    return this.inputs.foreground && this.play.visible && this.play.error.length === 0 && snapshot !== null &&
      snapshot.detail.status !== 'cancelled' ? this.play.imageOwnerKey() : '';
  }

  mount(): void { this.bgmMounted = true; }

  updateBgm(videoOpening: boolean = false): void {
    if (!this.bgmMounted) { return; }
    this.bindings.setVideo(videoOpening || this.videoViewer.visible || this.videoViewer.closing ||
      this.inlineVideo.visible || this.journeyVideoOpen);
  }

  setJourneyVideo(open: boolean): void {
    this.journeyVideoOpen = open;
    this.updateBgm(open);
  }

  validateOwners(validateVideo: boolean = true): void {
    this.imageCache.validateOwner();
    this.viewer.validateOwner();
    if (validateVideo) {
      this.videoViewer.validateOwner();
      this.inlineVideo.validateOwner();
    }
  }

  resetForDisappear(beforeClosingCovers: () => void = () => {}): void {
    this.bgmMounted = false;
    this.stopInlineVideo();
    this.journeyVideoOpen = false;
    beforeClosingCovers();
    this.viewer.close(this.viewer.sessionId, true);
    this.videoViewer.close(this.videoViewer.sessionId, true);
    this.bindings.setVideo(false);
  }

  openClueImage(clue: GameplayClue, current: () => boolean, onClosed?: () => void): boolean {
    return this.viewer.open(clueImageSources(clue), 0, current, onClosed);
  }

  openClueVideo(clue: GameplayClue, current: () => boolean, finished?: (ended: boolean) => void): boolean {
    const context = this.bindings.uiContext().getHostContext() as common.UIAbilityContext | undefined;
    return !!context &&
      this.openVideoWithBgmSuspended(clue.content.url.trim(), context.cacheDir, current, finished);
  }

  openInlineClueMedia(clue: GameplayClue, partIndex: number, inline: boolean, combination: boolean,
    current: () => boolean): void {
    if (!current() || this.viewer.visible || this.viewer.closing ||
      this.videoViewer.visible || this.videoViewer.closing) { return; }
    const parts: LegacyRichBlock[] = legacyRichBlocks(clue.content.text, 'clueBody');
    const part: LegacyRichBlock | undefined = parts[partIndex];
    if (part?.kind === 'image' && !inline) {
      this.stopInlineVideo();
      this.viewer.open(legacyImageSources(parts), legacyImageSources(parts.slice(0, partIndex)).length, current);
    } else if (part?.kind === 'video') {
      const context = this.bindings.uiContext().getHostContext() as common.UIAbilityContext | undefined;
      if (!context) { return; }
      const poster: QuestionImageResult | undefined =
        part.poster.length > 0 ? this.imageCache.acquire(part.poster) : undefined;
      try {
        const slot: string = inline ? `gameplay-${combination ? 'combination' : 'clue'}-video-${partIndex}` : '';
        this.openVideoWithBgmSuspended(part.url, context.cacheDir, current, undefined, poster, slot);
      } finally {
        poster?.release();
      }
    }
  }

  openImages(blockIndex: number, index: number): void {
    const block: GameplayContentBlock | undefined = this.play.currentLevel()?.question?.content[blockIndex];
    if (!this.bindings.questionMediaReady(null) || this.imageCacheOwner().length === 0 || block === undefined ||
      block.videoUrl.trim().length > 0) { return; }
    const sources: string[] = blockImages(block);
    const owner: string = this.imageOwner();
    this.stopInlineVideo();
    StarwardKeyboard.dismiss(this.bindings.uiContext());
    this.viewer.open(sources, index, () => {
      const current: GameplayContentBlock | undefined = this.play.currentLevel()?.question?.content[blockIndex];
      if (this.imageCacheOwner().length === 0 || this.inputs.accountCovered || this.inputs.narrativeCovered ||
        owner !== this.imageOwner() || current === undefined ||
        current.videoUrl.trim().length > 0) { return false; }
      const actual: string[] = blockImages(current);
      return actual.length === sources.length && actual.every((source: string, position: number) => source === sources[position]);
    });
  }

  openQuestionVideo(levelId: string, blockIndex: number): void {
    const block: GameplayContentBlock | undefined = this.play.currentLevel()?.question?.content[blockIndex];
    if (block === undefined || levelId !== readableQuestionId(this.play)) { return; }
    const source: string = block.videoUrl.trim();
    const poster: string = block.imageUrl;
    const owner: string = this.imageOwner();
    this.openManualVideo(source, poster, () => {
      const current: GameplayContentBlock | undefined = this.play.currentLevel()?.question?.content[blockIndex];
      return current !== undefined && this.imageOwner() === owner && readableQuestionId(this.play) === levelId &&
        current.videoUrl.trim() === source && current.imageUrl === poster;
    });
  }

  openQuestionLegacyMedia(levelId: string, index: number, hint: boolean, partIndex: number,
    inline: boolean = false): void {
    const fromSheet: GameplaySheet | null = hint ? 'hint' : null;
    if (levelId !== readableQuestionId(this.play) || !this.bindings.questionMediaReady(fromSheet)) { return; }
    const source: string = legacyQuestionText(this.play.snapshot, levelId, index, hint);
    const blocks: LegacyRichBlock[] = legacyRichBlocks(source);
    const part: LegacyRichBlock | undefined = blocks[partIndex];
    if (part === undefined) { return; }
    const owner: string = this.imageOwner();
    const current = (): boolean => this.imageCacheOwner().length > 0 && !this.inputs.accountCovered && !this.inputs.narrativeCovered &&
      (!hint || this.bindings.sheetCurrent('hint')) &&
      owner === this.imageOwner() &&
      levelId === readableQuestionId(this.play) && source === legacyQuestionText(this.play.snapshot, levelId, index, hint);
    if (part.kind === 'image' && !inline) {
      this.stopInlineVideo();
      StarwardKeyboard.dismiss(this.bindings.uiContext());
      this.viewer.open(legacyImageSources(blocks), legacyImageSources(blocks.slice(0, partIndex)).length, current);
    } else if (part.kind === 'video') {
      const slot: string = `${questionLegacyNodeId(this.play.snapshot, levelId,
        readableQuestionId(this.play), index, hint)}-video-${partIndex}`;
      this.openManualVideo(part.url, part.poster, current, inline ? slot : '', inline ? '' : slot, fromSheet);
    }
  }

  private openManualVideo(source: string, posterSource: string, mediaIsCurrent: () => boolean,
    inlineSlot: string = '', returnSlot: string = '', fromSheet: GameplaySheet | null = null): void {
    if (!this.bindings.questionMediaReady(fromSheet) || source.length === 0) { return; }
    const current = (): boolean => this.imageCacheOwner().length > 0 && !this.inputs.accountCovered && !this.inputs.narrativeCovered &&
      this.play.snapshot?.detail.player === this.inputs.playerId &&
      mediaIsCurrent();
    const context = this.bindings.uiContext().getHostContext() as common.UIAbilityContext | undefined;
    if (!context || !current()) { return; }
    const position: number = returnSlot.length > 0 && returnSlot === this.inlineVideoSlot ?
      this.inlineVideo.pausePosition() : 0;
    let returnRevision: number = -1;
    const restore: ((ended: boolean) => void) | undefined = position > 0 ? (): void => {
      if (returnRevision !== this.inlineVideoRevision || !current() || !this.bindings.questionMediaReady(fromSheet)) { return; }
      const cached: QuestionImageResult | undefined = posterSource.length > 0 ? this.imageCache.acquire(posterSource) : undefined;
      try {
        this.openVideoWithBgmSuspended(source, context.cacheDir, current, undefined, cached, returnSlot, position);
      } finally {
        cached?.release();
      }
    } : undefined;
    const poster: QuestionImageResult | undefined = posterSource.length > 0 ? this.imageCache.acquire(posterSource) : undefined;
    try {
      StarwardKeyboard.dismiss(this.bindings.uiContext());
      if (this.openVideoWithBgmSuspended(source, context.cacheDir, current, restore, poster, inlineSlot)) {
        returnRevision = this.inlineVideoRevision;
      }
    } finally {
      poster?.release();
    }
  }

  videoViewerOptions(): ContentCoverOptions {
    const sessionId: number = this.videoViewer.sessionId;
    return starwardMediaCoverOptions(this.inputs.reducedMotion, (action: DismissContentCoverAction) => {
      if (!this.videoViewer.exitFullscreen(sessionId)) {
        this.videoViewer.close(sessionId);
        action.dismiss();
      }
    }, () => this.videoViewer.disappeared(sessionId));
  }

  openVideoWithBgmSuspended(source: string, cacheDir: string, ownerCurrent: () => boolean,
    finished?: (ended: boolean) => void, poster?: QuestionImageResult, inlineSlot: string = '', pausedAt: number = 0): boolean {
    if (inlineSlot.length > 0 && this.inlineVideo.visible && this.inlineVideoSlot === inlineSlot) { return false; }
    this.updateBgm(true);
    this.stopInlineVideo();
    this.inlineVideoSlot = inlineSlot;
    const model: StarwardVideoViewerState = inlineSlot.length > 0 ? this.inlineVideo : this.videoViewer;
    const opened: boolean = model.open(source, cacheDir, ownerCurrent, finished,
      () => this.bindings.whenQuiet(), poster, pausedAt);
    if (!opened) { this.updateBgm(); }
    return opened;
  }

  stopInlineVideo(): void {
    this.inlineVideoRevision++;
    this.inlineVideo.close(this.inlineVideo.sessionId, true);
    this.inlineVideoSlot = '';
  }

  closeClueMedia(): boolean {
    if (this.inlineVideo.exitFullscreen(this.inlineVideo.sessionId)) { return true; }
    if (this.videoViewer.visible || this.videoViewer.closing) {
      const sessionId: number = this.videoViewer.sessionId;
      if (this.videoViewer.visible && !this.videoViewer.exitFullscreen(sessionId)) { this.videoViewer.close(sessionId); }
      return true;
    }
    if (!this.viewer.visible && !this.viewer.closing) { return false; }
    if (this.viewer.visible) { this.viewer.close(this.viewer.sessionId); }
    return true;
  }

  currentOption(key: string): GameplayOption | undefined {
    return currentOption(this.play.currentLevel(), key);
  }

  optionImage(key: string): string {
    return this.currentOption(key)?.imageUrl || '';
  }

  optionVideo(key: string): string {
    return this.currentOption(key)?.videoUrl.trim() || '';
  }

  optionOwner(key: string): string { return `${this.imageOwner()}:option:${key}`; }

  choiceMediaCurrent(owner: string, key: string): boolean {
    return this.bindings.sheetCurrent('choice') &&
      this.optionOwner(key) === owner && this.currentOption(key) !== undefined;
  }

  openOptionImage(key: string): void {
    const source: string = this.optionImage(key);
    const owner: string = this.optionOwner(key);
    if (!this.bindings.questionMediaReady('choice') || source.length === 0 ||
      this.optionVideo(key).length > 0) { return; }
    this.stopInlineVideo();
    StarwardKeyboard.dismiss(this.bindings.uiContext());
    this.viewer.open([source], 0, () => this.choiceMediaCurrent(owner, key) && this.optionImage(key) === source &&
      this.optionVideo(key).length === 0);
  }

  openOptionVideo(key: string): void {
    const owner: string = this.optionOwner(key);
    const source: string = this.optionVideo(key);
    const poster: string = this.optionImage(key);
    this.openManualVideo(source, poster, () => this.choiceMediaCurrent(owner, key) &&
      this.optionVideo(key) === source && this.optionImage(key) === poster, '', '', 'choice');
  }
}
