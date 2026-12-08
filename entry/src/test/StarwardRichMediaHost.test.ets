import { describe, expect, it } from '@ohos/hypium';
import { LegacyRichBlock } from '../main/ets/business/LegacyRichContent';
import { QuestionImageResult } from '../main/ets/platform/media/QuestionImageLoader';
import { StarwardRichMediaHost } from '../main/ets/ui/media/StarwardRichMediaHost';
import { StarwardVideoViewerState } from '../main/ets/ui/media/StarwardVideoViewer';
import { FakeQuestionImage } from './fixtures/FakeQuestionImage';

const FIRST_IMAGE: string = 'https://image.example.com/first.png';
const SECOND_IMAGE: string = 'https://image.example.com/second.png';
const POSTER: string = 'https://image.example.com/poster.png';
const CLIP: LegacyRichBlock = new LegacyRichBlock('video', [], 'https://media.example.com/clip.mp4', POSTER);

class TestRichVideo extends StarwardVideoViewerState {
  mockFullscreen: boolean = false;
  exitAttempts: number = 0;
  rejectOpen: boolean = false;
  throwOnOpen: boolean = false;
  sourceOpened: string = '';
  posterSeen: QuestionImageResult | undefined = undefined;

  open(source: string, _cacheDir: string, current: () => boolean, _finished?: (ended: boolean) => void,
    _playbackReady?: () => Promise<boolean>, poster?: QuestionImageResult): boolean {
    this.posterSeen = poster;
    if (this.throwOnOpen) { throw new Error('测试视频打开异常'); }
    if (this.rejectOpen || !current()) { return false; }
    this.sessionId++;
    this.sourceOpened = source;
    this.visible = true;
    this.poster = poster?.retain();
    return true;
  }

  exitFullscreen(sessionId: number): boolean {
    this.exitAttempts++;
    if (sessionId !== this.sessionId || !this.mockFullscreen) { return false; }
    this.mockFullscreen = false;
    return true;
  }
}

class RichMediaFixture {
  readonly video: TestRichVideo = new TestRichVideo();
  readonly inline: TestRichVideo = new TestRichVideo(true);
  readonly host: StarwardRichMediaHost = new StarwardRichMediaHost(() => 'reading-test-owner', false,
    this.video, this.inline);

  async seed(source: string): Promise<FakeQuestionImage> {
    const image: FakeQuestionImage = new FakeQuestionImage();
    this.host.imageCache.remember(source, image.result, this.host.imageCache.version());
    await image.result.release();
    return image;
  }
}

export default function starwardRichMediaHostTests(): void {
  describe('StarwardRichMediaHost', () => {
    it('opensTheSelectedImageAmongMixedBlocksAndStopsInlinePlayback', 0, async () => {
      const f: RichMediaFixture = new RichMediaFixture();
      await f.seed(FIRST_IMAGE);
      await f.seed(SECOND_IMAGE);
      const blocks: LegacyRichBlock[] = [new LegacyRichBlock('image', [], FIRST_IMAGE),
        new LegacyRichBlock('text'), CLIP, new LegacyRichBlock('image', [], SECOND_IMAGE)];
      try {
        expect(f.host.openRichVideo(CLIP, 'rich-video-2', 'test-cache', () => true)).assertTrue();
        expect(f.host.openRichImage(blocks, 2, () => true)).assertFalse();
        expect(f.host.openRichImage(blocks, 3, () => false)).assertFalse();
        expect(f.inline.visible).assertTrue();
        expect(f.host.openRichImage(blocks, 3, () => true)).assertTrue();
        expect(f.host.image.images.map((part) => part.source).join(',')).assertEqual([FIRST_IMAGE, SECOND_IMAGE].join(','));
        expect(f.host.image.index).assertEqual(1);
        expect(f.inline.visible).assertFalse();
        expect(f.host.inlineSlot).assertEqual('');
      } finally {
        f.host.clearMedia();
      }
    });

    it('borrowsThePosterAndKeepsOnlyThePlaybackReferenceAfterOpening', 0, async () => {
      const f: RichMediaFixture = new RichMediaFixture();
      const poster: FakeQuestionImage = await f.seed(POSTER);
      expect(f.host.openRichVideo(CLIP, 'rich-video-1', 'test-cache', () => true)).assertTrue();
      expect(f.inline.sourceOpened).assertEqual(CLIP.url);
      expect(f.inline.poster === poster.result).assertTrue();
      expect(f.host.inlineSlot).assertEqual('rich-video-1');
      f.host.imageCache.clear();
      expect(poster.releaseCalls).assertEqual(0);
      f.host.stopInlineVideo();
      expect(f.host.inlineSlot).assertEqual('');
      expect(poster.releaseCalls).assertEqual(1);
    });

    it('releasesBorrowedPostersWhenOpeningReturnsFalseOrThrows', 0, async () => {
      const f: RichMediaFixture = new RichMediaFixture();
      const poster: FakeQuestionImage = await f.seed(POSTER);
      f.inline.rejectOpen = true;
      expect(f.host.openRichVideo(CLIP, 'rich-video-0', 'test-cache', () => true)).assertFalse();
      expect(f.inline.posterSeen === poster.result).assertTrue();
      expect(f.host.inlineSlot).assertEqual('');
      f.video.throwOnOpen = true;
      let threw: boolean = false;
      try {
        f.host.openRichVideo(CLIP, '', 'test-cache', () => true);
      } catch {
        threw = true;
      }
      expect(threw).assertTrue();
      expect(f.video.posterSeen === poster.result).assertTrue();
      expect(poster.releaseCalls).assertEqual(0);
      f.host.clearMedia();
      expect(poster.releaseCalls).assertEqual(1);
    });

    it('handlesInlineFullscreenThenModalFullscreenAndCloseThenImages', 0, async () => {
      const f: RichMediaFixture = new RichMediaFixture();
      await f.seed(FIRST_IMAGE);
      try {
        f.host.openRichImage([new LegacyRichBlock('image', [], FIRST_IMAGE)], 0, () => true);
        f.host.openRichVideo(CLIP, '', 'test-cache', () => true);
        f.host.openRichVideo(CLIP, 'rich-video-0', 'test-cache', () => true);
        f.inline.mockFullscreen = true;
        f.video.mockFullscreen = true;
        expect(f.host.handleBack()).assertTrue();
        expect(f.inline.mockFullscreen).assertFalse();
        expect(f.video.exitAttempts).assertEqual(0);
        expect(f.host.handleBack()).assertTrue();
        expect(f.video.mockFullscreen).assertFalse();
        expect(f.video.visible).assertTrue();
        expect(f.host.handleBack()).assertTrue();
        expect(f.video.visible).assertFalse();
        expect(f.video.closing).assertTrue();
        expect(f.host.image.visible).assertTrue();
        f.video.disappeared(f.video.sessionId);
        expect(f.host.handleBack()).assertTrue();
        expect(f.host.image.visible).assertFalse();
        expect(f.host.handleBack()).assertTrue();
        f.host.image.disappeared(f.host.image.sessionId);
        expect(f.host.handleBack()).assertFalse();
      } finally {
        f.host.clearMedia();
      }
    });

    it('clearsEveryViewerAndReleasesBothDisplayAndCacheReferences', 0, async () => {
      const f: RichMediaFixture = new RichMediaFixture();
      const image: FakeQuestionImage = await f.seed(FIRST_IMAGE);
      const poster: FakeQuestionImage = await f.seed(POSTER);
      f.host.openRichImage([new LegacyRichBlock('image', [], FIRST_IMAGE)], 0, () => true);
      f.host.openRichVideo(CLIP, '', 'test-cache', () => true);
      f.host.openRichVideo(CLIP, 'rich-video-0', 'test-cache', () => true);
      expect(f.host.image.visible && f.video.visible && f.inline.visible).assertTrue();
      expect(image.releaseCalls).assertEqual(0);
      expect(poster.releaseCalls).assertEqual(0);
      f.host.clearMedia();
      f.host.clearMedia();
      expect(f.host.image.images.length).assertEqual(0);
      expect(f.host.image.visible || f.host.image.closing || f.video.visible || f.inline.visible).assertFalse();
      expect(f.host.inlineSlot).assertEqual('');
      expect(f.host.imageCache.acquire(FIRST_IMAGE)).assertUndefined();
      expect(f.host.imageCache.acquire(POSTER)).assertUndefined();
      expect(image.releaseCalls).assertEqual(1);
      expect(poster.releaseCalls).assertEqual(1);
    });
  });
}
