import { LegacyRichBlock, legacyImageSources } from '../../business/LegacyRichContent';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { QuestionImageResult } from '../../platform/media/QuestionImageLoader';
import { StarwardImageViewerState } from './StarwardImageViewerState';
import { starwardMediaCoverOptions } from './StarwardMediaCover';
import { StarwardVideoViewerState } from './StarwardVideoViewer';

/** 管理阅读媒体，覆盖层由各页面挂载。 */
@ObservedV2
export class StarwardRichMediaHost {
  readonly imageCache: QuestionImageCache;
  @Trace image: StarwardImageViewerState;
  @Trace video: StarwardVideoViewerState;
  @Trace inlineVideo: StarwardVideoViewerState;
  @Trace inlineSlot: string = '';

  constructor(owner: () => string, orientFullscreen: boolean = false,
    video: StarwardVideoViewerState = new StarwardVideoViewerState(false, orientFullscreen),
    inlineVideo: StarwardVideoViewerState = new StarwardVideoViewerState(true, orientFullscreen)) {
    this.imageCache = new QuestionImageCache(owner);
    this.image = new StarwardImageViewerState(this.imageCache);
    this.video = video;
    this.inlineVideo = inlineVideo;
  }

  stopInlineVideo(): void {
    this.inlineVideo.close(this.inlineVideo.sessionId, true);
    this.inlineSlot = '';
  }

  stopMedia(): void {
    this.stopInlineVideo();
    const imageSession: number = this.image.sessionId;
    this.image.close(imageSession, true);
    this.image.disappeared(imageSession);
    this.video.close(this.video.sessionId, true);
  }

  clearMedia(): void {
    this.stopMedia();
    this.imageCache.clear();
  }

  openRichImage(blocks: LegacyRichBlock[], partIndex: number, current: () => boolean): boolean {
    if (blocks[partIndex]?.kind !== 'image' || !current()) { return false; }
    this.stopInlineVideo();
    const selected: number = legacyImageSources(blocks.slice(0, partIndex)).length;
    return this.image.open(legacyImageSources(blocks), selected, current);
  }

  openRichVideo(block: LegacyRichBlock, slot: string, cacheDir: string, current: () => boolean): boolean {
    if (block.kind !== 'video' || !current()) { return false; }
    this.stopInlineVideo();
    const inline: boolean = slot.length > 0;
    const player: StarwardVideoViewerState = inline ? this.inlineVideo : this.video;
    const poster: QuestionImageResult | undefined = block.poster.length > 0 ? this.imageCache.acquire(block.poster) : undefined;
    try {
      const opened: boolean = player.open(block.url, cacheDir, current, undefined, undefined, poster);
      if (inline && opened) { this.inlineSlot = slot; }
      return opened;
    } finally {
      void poster?.release();
    }
  }

  handleBack(): boolean {
    if (this.inlineVideo.exitFullscreen(this.inlineVideo.sessionId)) { return true; }
    if (this.video.visible) {
      const session: number = this.video.sessionId;
      if (!this.video.exitFullscreen(session)) { this.video.close(session); }
      return true;
    }
    if (this.image.visible) {
      this.image.close(this.image.sessionId);
      return true;
    }
    return this.video.closing || this.image.closing;
  }

  videoCoverOptions(reducedMotion: boolean): ContentCoverOptions {
    const session: number = this.video.sessionId;
    return starwardMediaCoverOptions(reducedMotion, (action: DismissContentCoverAction) => {
      if (!this.video.exitFullscreen(session)) { this.video.close(session); action.dismiss(); }
    }, () => this.video.disappeared(session));
  }
}
