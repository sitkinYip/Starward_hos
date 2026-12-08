import { common } from '@kit.AbilityKit';
import { GameplayClue } from '../business/GameplayModels';
import { LegacyRichBlock, legacyRichBlocks } from '../business/LegacyRichContent';
import { openExternalClueLink } from '../platform/network/ExternalClueLink';
import { StarwardCombinationDialog } from '../ui/primitives/StarwardCombinationDialog';
import { StarwardFeedback } from '../ui/core/StarwardFeedback';
import { StarwardGlassDialog } from '../ui/primitives/StarwardGlassDialog';
import { StarwardImageViewerCover } from '../ui/media/StarwardImageViewer';
import { StarwardRichMediaHost } from '../ui/media/StarwardRichMediaHost';
import { StarwardVideoViewer } from '../ui/media/StarwardVideoViewer';
import { ExternalLinkHandoff, ExternalLinkHandoffOutcome } from './ExternalLinkHandoff';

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
  @Local private linkHandoffRequest: ArchiveCluePresentation | null = null;
  private readonly linkHandoff: ExternalLinkHandoff = new ExternalLinkHandoff(() => {
    this.linkHandoffRequest = null;
    this.linkHandoffChanged(false);
  }, () => this.showLinkFailure());
  @Local private media: StarwardRichMediaHost = new StarwardRichMediaHost(() =>
    this.canPresent() ? this.ownerKey : '', true);

  aboutToAppear(): void { this.syncPresentation(); }

  aboutToDisappear(): void {
    this.presented = [];
    this.linkHandoff.clear();
    this.media.clearMedia();
  }

  private canPresent(): boolean {
    // 外链交接期间保留当前阅读弹窗及其可观察状态。
    return this.scopeActive && this.clue !== null && this.ownerKey.length > 0 &&
      this.panelWidth >= 160 && this.maxHeight >= 120 &&
      (this.active || (this.linkHandoffRequest !== null && this.matchesSelection(this.linkHandoffRequest)));
  }

  @Monitor('clue', 'ownerKey', 'scopeActive', 'active', 'panelWidth', 'maxHeight')
  private syncPresentation(): void {
    const request: ArchiveCluePresentation | undefined = this.presented[0];
    const clue: GameplayClue | null = this.clue;
    if (request !== undefined && this.current(request)) {
      this.syncLinkHandoff();
      return;
    }
    this.linkHandoff.clear();
    this.media.clearMedia();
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

  private back(): void {
    if (!this.active || this.media.handleBack()) { return; }
    const request: ArchiveCluePresentation | undefined = this.presented[0];
    if (request !== undefined && this.current(request)) { this.close(); }
  }

  private syncLinkHandoff(): void {
    const request: ArchiveCluePresentation | null = this.linkHandoffRequest;
    if (request === null) { return; }
    if (!this.active && !this.linkHandoff.suspended) {
      if (this.linkHandoff.suspendForBackground().keepReading) { this.media.stopMedia(); }
    } else if (this.active && this.linkHandoff.suspended) {
      this.revalidateAfterLink();
      const handoff: ExternalLinkHandoffOutcome = this.linkHandoff.resumeForeground();
      if (handoff.failed && this.current(request)) { this.showLinkFailure(); }
    }
  }

  private showLinkFailure(): void {
    StarwardFeedback.toast(this.getUIContext(), '暂时无法打开链接，请重试。');
  }

  private openLink(request: ArchiveCluePresentation, href: string): void {
    if (this.media.image.visible || this.media.image.closing || this.media.video.visible || this.media.video.closing) { return; }
    void this.linkHandoff.start({
      readingOwner: request,
      isCurrent: () => this.current(request),
      isForeground: () => this.active,
      open: () => {
        this.media.stopInlineVideo();
        this.linkHandoffRequest = request;
        this.linkHandoffChanged(true);
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
        return openExternalClueLink(context, href);
      }
    });
  }

  private openMedia(request: ArchiveCluePresentation, index: number, inline: boolean = false): void {
    const current = (): boolean => this.active && this.current(request);
    if (!current() || this.media.image.visible || this.media.image.closing || this.media.video.visible || this.media.video.closing) { return; }
    const block: LegacyRichBlock | undefined = request.blocks[index];
    if (block?.kind === 'image' && !inline) {
      this.media.openRichImage(request.blocks, index, current);
    } else if (block?.kind === 'video') {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
      const slot: string = inline ? `gameplay-combination-video-${index}` : '';
      if (context === undefined || (inline && this.media.inlineVideo.visible && this.media.inlineSlot === slot)) { return; }
      this.media.openRichVideo(block, slot, context.cacheDir, current);
    }
  }

  @Builder
  private videoCover() {
    StarwardVideoViewer({ model: this.media.video, sessionId: this.media.video.sessionId, reducedMotion: this.reducedMotion,
      motionEnabled: this.active && !this.reducedMotion && this.media.video.visible && !this.media.video.closing })
  }

  @Builder
  private readingPane() {
    Stack({ alignContent: Alignment.Center }) {
      ForEach(this.presented, (request: ArchiveCluePresentation) => {
        StarwardCombinationDialog({ clue: request.clue, ownerKey: request.ownerKey,
          ownerIsCurrent: (key: string) => key === request.ownerKey && this.current(request),
          imageCache: this.media.imageCache, inlineVideo: this.media.inlineVideo, inlineVideoSlot: this.media.inlineSlot,
          panelWidth: this.panelWidth, maxHeight: this.maxHeight, reducedMotion: this.reducedMotion, archiveReading: true,
          motionEnabled: this.active && !this.reducedMotion && !this.media.image.visible && !this.media.image.closing &&
            !this.media.video.visible && !this.media.video.closing,
          acknowledge: () => { if (this.active && this.current(request)) { this.back(); } },
          openImage: (index: number) => this.openMedia(request, index),
          openVideo: (index: number) => this.openMedia(request, index),
          playVideo: (index: number) => this.openMedia(request, index, true),
          openLink: (href: string) => this.openLink(request, href) })
      }, (request: ArchiveCluePresentation) => request.ownerKey)
      StarwardImageViewerCover({ model: this.media.image, active: this.active, reducedMotion: this.reducedMotion })
      Column() {}.width(0).height(0)
        .bindContentCover(this.media.video.visible, this.videoCover(), this.media.videoCoverOptions(this.reducedMotion))
    }.width(this.panelWidth).hitTestBehavior(this.active ? HitTestMode.Default : HitTestMode.None)
      .accessibilityLevel(this.active ? 'auto' : 'no-hide-descendants')
  }

  build() {
    StarwardGlassDialog({ visible: this.canPresent() && this.presented.length > 0, panelWidth: this.panelWidth,
      dismissOnTapOutside: false, reducedMotion: this.reducedMotion, content: () => { this.readingPane() },
      back: () => this.back(), failed: () => {
        if (this.canPresent()) {
          this.linkHandoff.clear();
          this.close();
          if (this.active) { StarwardFeedback.toast(this.getUIContext(), '暂时无法打开本场线索，请重试。'); }
        }
      } })
  }
}
