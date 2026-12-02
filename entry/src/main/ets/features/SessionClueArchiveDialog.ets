import { common } from '@kit.AbilityKit';
import { GameplayClue } from '../business/GameplayModels';
import { LegacyRichBlock, legacyImageSources, legacyRichBlocks } from '../business/LegacyRichContent';
import { openExternalClueLink } from '../platform/ExternalClueLink';
import { QuestionImageCache } from '../platform/QuestionImageCache';
import { QuestionImageResult } from '../platform/QuestionImageLoader';
import { StarwardCombinationDialog } from '../ui/StarwardCombinationDialog';
import { StarwardFeedback } from '../ui/StarwardFeedback';
import { StarwardGlassDialog } from '../ui/StarwardGlassDialog';
import { StarwardImageViewerCover } from '../ui/StarwardImageViewer';
import { StarwardImageViewerState } from '../ui/StarwardImageViewerState';
import { starwardMediaCoverOptions } from '../ui/StarwardMediaCover';
import { StarwardVideoViewer, StarwardVideoViewerState } from '../ui/StarwardVideoViewer';

class ArchiveCluePresentation {
  readonly clue: GameplayClue;
  readonly ownerKey: string;
  readonly blocks: LegacyRichBlock[];

  constructor(clue: GameplayClue, ownerKey: string) {
    this.clue = clue;
    this.ownerKey = ownerKey;
    this.blocks = legacyRichBlocks(clue.content.text, 'clueBody');
  }
}

class ArchiveClueLinkHandoff {
  timeout: number = -1;
  backgrounded: boolean = false;
  failed: boolean = false;
  readonly request: ArchiveCluePresentation;

  constructor(request: ArchiveCluePresentation) { this.request = request; }
}

/** Presents an already-authorized clue with the same reading view and media controls as gameplay. */
@ComponentV2
export struct SessionClueArchiveDialog {
  @Require @Param clue: GameplayClue | null;
  @Require @Param ownerKey: string;
  @Require @Param scopeActive: boolean;
  @Param active: boolean = false;
  @Param panelWidth: number = 0;
  @Param maxHeight: number = 0;
  @Param reducedMotion: boolean = true;
  @Event close: () => void = () => {};
  @Event linkHandoffChanged: (active: boolean) => void = () => {};
  @Event revalidateAfterLink: () => void = () => {};
  @Local private presented: ArchiveCluePresentation[] = [];
  @Local private inlineSlot: string = '';
  @Local private linkHandoff: ArchiveClueLinkHandoff | null = null;
  private readonly imageCache: QuestionImageCache = new QuestionImageCache(() =>
    this.canPresent() ? this.ownerKey : '');
  @Local private image: StarwardImageViewerState = new StarwardImageViewerState(this.imageCache);
  @Local private video: StarwardVideoViewerState = new StarwardVideoViewerState(false, true);
  @Local private inlineVideo: StarwardVideoViewerState = new StarwardVideoViewerState(true, true);

  aboutToAppear(): void { this.syncPresentation(); }

  aboutToDisappear(): void {
    this.presented = [];
    this.clearLinkHandoff();
    this.clearMedia();
  }

  private canPresent(): boolean {
    // Keep the native reading pane mounted while its link owns the foreground handoff.
    return this.scopeActive && this.clue !== null && this.ownerKey.length > 0 &&
      this.panelWidth >= 160 && this.maxHeight >= 120 &&
      (this.active || (this.linkHandoff !== null && this.matchesSelection(this.linkHandoff.request)));
  }

  @Monitor('clue', 'ownerKey', 'scopeActive', 'active', 'panelWidth', 'maxHeight')
  private syncPresentation(): void {
    const request: ArchiveCluePresentation | undefined = this.presented[0];
    const clue: GameplayClue | null = this.clue;
    if (request !== undefined && this.current(request)) {
      this.syncLinkHandoff();
      return;
    }
    this.clearLinkHandoff();
    this.clearMedia();
    this.presented = clue !== null && this.canPresent() ? [new ArchiveCluePresentation(clue, this.ownerKey)] : [];
    if (request !== undefined && (!this.active || !this.scopeActive) && this.matchesSelection(request)) {
      this.close();
    }
  }

  private matchesSelection(request: ArchiveCluePresentation): boolean {
    return this.clue === request.clue && this.ownerKey === request.ownerKey;
  }

  private current(request: ArchiveCluePresentation): boolean {
    return this.canPresent() && this.presented[0] === request && this.matchesSelection(request);
  }

  private stopInlineVideo(): void {
    this.inlineVideo.close(this.inlineVideo.sessionId, true);
    this.inlineSlot = '';
  }

  private stopMedia(): void {
    this.stopInlineVideo();
    this.image.close(this.image.sessionId, true);
    this.image.disappeared(this.image.sessionId);
    this.video.close(this.video.sessionId, true);
  }

  private clearMedia(): void {
    this.stopMedia();
    this.imageCache.clear();
  }

  private back(): void {
    if (!this.active) { return; }
    if (this.inlineVideo.exitFullscreen(this.inlineVideo.sessionId)) { return; }
    if (this.video.visible) {
      if (!this.video.exitFullscreen(this.video.sessionId)) { this.video.close(this.video.sessionId); }
      return;
    }
    if (this.image.visible) {
      this.image.close(this.image.sessionId);
      return;
    }
    const request: ArchiveCluePresentation | undefined = this.presented[0];
    if (request !== undefined && this.current(request) && !this.video.closing && !this.image.closing) { this.close(); }
  }

  private clearLinkHandoff(): void {
    const handoff: ArchiveClueLinkHandoff | null = this.linkHandoff;
    if (handoff === null) { return; }
    clearTimeout(handoff.timeout);
    this.linkHandoff = null;
    this.linkHandoffChanged(false);
  }

  private syncLinkHandoff(): void {
    const handoff: ArchiveClueLinkHandoff | null = this.linkHandoff;
    if (handoff === null) { return; }
    if (!this.active && !handoff.backgrounded) {
      handoff.backgrounded = true;
      clearTimeout(handoff.timeout);
      this.stopMedia();
    } else if (this.active && handoff.backgrounded) {
      this.revalidateAfterLink();
      this.clearLinkHandoff();
      if (handoff.failed && this.current(handoff.request)) { this.showLinkFailure(); }
    }
  }

  private showLinkFailure(): void {
    StarwardFeedback.toast(this.getUIContext(), '暂时无法打开链接，请重试。');
  }

  private async openLink(request: ArchiveCluePresentation, href: string): Promise<void> {
    if (!this.active || !this.current(request) || this.image.visible || this.image.closing ||
      this.video.visible || this.video.closing || this.linkHandoff !== null) { return; }
    this.stopInlineVideo();
    const handoff: ArchiveClueLinkHandoff = new ArchiveClueLinkHandoff(request);
    this.linkHandoff = handoff;
    this.linkHandoffChanged(true);
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
      const opened: boolean = await openExternalClueLink(context, href);
      if (this.active && this.linkHandoff === handoff) {
        if (!opened) {
          this.clearLinkHandoff();
        } else {
          // Some targets open without sending this window to the background.
          handoff.timeout = setTimeout(() => {
            if (this.linkHandoff === handoff && this.active) { this.clearLinkHandoff(); }
          }, 8000);
        }
      }
    } catch {
      if (this.linkHandoff !== handoff) { return; }
      if (!this.active) { handoff.failed = true; return; }
      this.clearLinkHandoff();
      if (this.current(request)) { this.showLinkFailure(); }
    }
  }

  private openMedia(request: ArchiveCluePresentation, index: number, inline: boolean = false): void {
    const current = (): boolean => this.active && this.current(request);
    if (!current() || this.image.visible || this.image.closing || this.video.visible || this.video.closing) { return; }
    const block: LegacyRichBlock | undefined = request.blocks[index];
    if (block?.kind === 'image' && !inline) {
      this.stopInlineVideo();
      this.image.open(legacyImageSources(request.blocks), legacyImageSources(request.blocks.slice(0, index)).length,
        current);
    } else if (block?.kind === 'video') {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
      const slot: string = inline ? `gameplay-combination-video-${index}` : '';
      if (context === undefined || (inline && this.inlineVideo.visible && this.inlineSlot === slot)) { return; }
      this.stopInlineVideo();
      const model: StarwardVideoViewerState = inline ? this.inlineVideo : this.video;
      const poster: QuestionImageResult | undefined =
        block.poster.length > 0 ? this.imageCache.acquire(block.poster) : undefined;
      try {
        if (model.open(block.url, context.cacheDir, current, undefined, undefined, poster) && inline) {
          this.inlineSlot = slot;
        }
      } finally {
        poster?.release();
      }
    }
  }

  private videoOptions(): ContentCoverOptions {
    const sessionId: number = this.video.sessionId;
    return starwardMediaCoverOptions(this.reducedMotion, (action: DismissContentCoverAction) => {
      if (!this.video.exitFullscreen(sessionId)) { this.video.close(sessionId); action.dismiss(); }
    }, () => this.video.disappeared(sessionId));
  }

  @Builder
  private videoCover() {
    StarwardVideoViewer({ model: this.video, sessionId: this.video.sessionId, reducedMotion: this.reducedMotion,
      motionEnabled: this.active && !this.reducedMotion && this.video.visible && !this.video.closing })
  }

  @Builder
  private readingPane() {
    Stack({ alignContent: Alignment.Center }) {
      ForEach(this.presented, (request: ArchiveCluePresentation) => {
        StarwardCombinationDialog({ clue: request.clue, ownerKey: request.ownerKey,
          ownerIsCurrent: (key: string) => key === request.ownerKey && this.current(request),
          imageCache: this.imageCache, inlineVideo: this.inlineVideo, inlineVideoSlot: this.inlineSlot,
          panelWidth: this.panelWidth, maxHeight: this.maxHeight, reducedMotion: this.reducedMotion, archiveReading: true,
          motionEnabled: this.active && !this.reducedMotion && !this.image.visible && !this.image.closing &&
            !this.video.visible && !this.video.closing,
          acknowledge: () => { if (this.active && this.current(request)) { this.back(); } },
          openImage: (index: number) => this.openMedia(request, index),
          openVideo: (index: number) => this.openMedia(request, index),
          playVideo: (index: number) => this.openMedia(request, index, true),
          openLink: (href: string) => { void this.openLink(request, href); } })
      }, (request: ArchiveCluePresentation) => request.ownerKey)
      StarwardImageViewerCover({ model: this.image, active: this.active, reducedMotion: this.reducedMotion })
      Column() {}.width(0).height(0).bindContentCover(this.video.visible, this.videoCover(), this.videoOptions())
    }.width(this.panelWidth).hitTestBehavior(this.active ? HitTestMode.Default : HitTestMode.None)
      .accessibilityLevel(this.active ? 'auto' : 'no-hide-descendants')
  }

  build() {
    StarwardGlassDialog({ visible: this.canPresent() && this.presented.length > 0, panelWidth: this.panelWidth,
      dismissOnTapOutside: false, reducedMotion: this.reducedMotion, content: () => { this.readingPane() },
      back: () => this.back(), failed: () => {
        if (this.canPresent()) {
          this.clearLinkHandoff();
          this.close();
          if (this.active) { StarwardFeedback.toast(this.getUIContext(), '暂时无法打开本场线索，请重试。'); }
        }
      } })
  }
}
