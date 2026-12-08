import { UIContext } from '@kit.ArkUI';
import { describe, expect, it } from '@ohos/hypium';
import { decodeGameplay } from '../main/ets/data/GameplayDecoder';
import { UnavailableGameRepository } from '../main/ets/data/UnavailableGameRepository';
import { GameplayViewModel } from '../main/ets/features/GameplayViewModel';
import { GameplayMediaController } from '../main/ets/features/gameplay/GameplayMediaController';
import { GameplayPageInputs } from '../main/ets/features/gameplay/GameplayPageInputs';
import { QuestionImageResult } from '../main/ets/platform/media/QuestionImageLoader';
import { StarwardVideoViewerState } from '../main/ets/ui/media/StarwardVideoViewer';
import { GAMEPLAY_STARTED_JSON } from './fixtures/GameplayFixture';

class TestVideo extends StarwardVideoViewerState {
  fullscreenCanExit: boolean = false;
  exitAttempts: number = 0;
  readyForPlayback: (() => Promise<boolean>) | undefined = undefined;

  exitFullscreen(sessionId: number): boolean {
    this.exitAttempts++;
    return this.sessionId === sessionId && this.fullscreenCanExit;
  }

  open(source: string, _cacheDir: string, ownerCurrent: () => boolean, _finished?: (ended: boolean) => void,
    playbackReady?: () => Promise<boolean>, _poster?: QuestionImageResult, _pausedAt: number = 0): boolean {
    if (source.length === 0 || !ownerCurrent()) { return false; }
    this.sessionId++;
    this.readyForPlayback = playbackReady;
    this.visible = true;
    return true;
  }
}

class MediaFixture {
  readonly inputs: GameplayPageInputs = new GameplayPageInputs();
  readonly play: GameplayViewModel = new GameplayViewModel(new UnavailableGameRepository('测试不发送请求'));
  readonly video: TestVideo = new TestVideo();
  readonly inline: TestVideo = new TestVideo(true);
  readonly videoStates: boolean[] = [];
  quietRequests: number = 0;
  uiRequests: number = 0;
  readonly media: GameplayMediaController = new GameplayMediaController(this.inputs, () => this.play, {
    uiContext: (): UIContext => {
      this.uiRequests++;
      throw new Error('测试不打开原生窗口');
    },
    questionMediaReady: () => true,
    sheetCurrent: () => true,
    setVideo: (open: boolean) => { this.videoStates.push(open); },
    whenQuiet: () => {
      this.quietRequests++;
      return Promise.resolve(true);
    }
  }, this.video, this.inline);

  constructor() {
    this.play.snapshot = decodeGameplay(GAMEPLAY_STARTED_JSON);
    this.play.visible = true;
  }
}

export default function gameplayMediaControllerTests(): void {
  describe('GameplayMediaController', () => {
    it('leavesInlineFullscreenBeforeTheCoverThenTheImageViewer', 0, () => {
      const f = new MediaFixture();
      f.inline.fullscreenCanExit = true;
      f.video.fullscreenCanExit = true;
      f.video.visible = true;
      f.media.viewer.visible = true;
      expect(f.media.closeClueMedia()).assertTrue();
      expect(f.video.exitAttempts).assertEqual(0);
      expect(f.video.visible).assertTrue();
      f.inline.fullscreenCanExit = false;
      expect(f.media.closeClueMedia()).assertTrue();
      expect(f.video.exitAttempts).assertEqual(1);
      expect(f.video.visible).assertTrue();
      f.video.fullscreenCanExit = false;
      expect(f.media.closeClueMedia()).assertTrue();
      expect(f.video.visible).assertFalse();
      expect(f.video.closing).assertTrue();
      expect(f.media.viewer.visible).assertTrue();
      expect(f.media.closeClueMedia()).assertTrue();
      expect(f.media.viewer.visible).assertTrue();
      f.video.disappeared(f.video.sessionId);
      expect(f.media.closeClueMedia()).assertTrue();
      expect(f.media.viewer.visible).assertFalse();
      expect(f.media.viewer.closing).assertTrue();
      f.media.viewer.disappeared(f.media.viewer.sessionId);
      expect(f.media.closeClueMedia()).assertFalse();
    });

    it('holdsBgmForInlineCoverClosingAndJourneyPlayback', 0, () => {
      const f = new MediaFixture();
      f.media.updateBgm();
      expect(f.videoStates.length).assertEqual(0);
      f.media.mount();
      f.media.updateBgm();
      f.inline.visible = true;
      f.media.updateBgm();
      f.inline.visible = false;
      f.video.visible = true;
      f.media.updateBgm();
      f.video.visible = false;
      f.video.closing = true;
      f.media.updateBgm();
      f.media.setJourneyVideo(true);
      f.video.closing = false;
      f.media.updateBgm();
      f.media.setJourneyVideo(false);
      expect(f.videoStates.join(',')).assertEqual('false,true,true,true,true,true,false');
    });

    it('suspendsBgmBeforeStartingAndWaitsForQuietAtPlayback', 0, async () => {
      const f = new MediaFixture();
      f.media.mount();
      expect(f.media.openVideoWithBgmSuspended('https://media.example/test.mp4', '', () => true)).assertTrue();
      expect(f.videoStates.join(',')).assertEqual('true');
      expect(f.quietRequests).assertEqual(0);
      const ready: (() => Promise<boolean>) | undefined = f.video.readyForPlayback;
      if (ready === undefined) { throw new Error('缺少播放前的配乐门禁'); }
      expect(await ready()).assertTrue();
      expect(f.quietRequests).assertEqual(1);
    });

    it('rejectsStaleMediaAndInvalidatesCacheAndVisibleSessions', 0, () => {
      const f = new MediaFixture();
      f.media.mount();
      expect(f.media.openVideoWithBgmSuspended('https://media.example/test.mp4', '', () => false)).assertFalse();
      expect(f.video.visible).assertFalse();
      expect(f.videoStates.join(',')).assertEqual('true,false');
      const cacheVersion: number = f.media.imageCache.version();
      f.inputs.foreground = false;
      f.media.openImages(0, 0);
      expect(f.uiRequests).assertEqual(0);
      f.media.viewer.visible = true;
      f.video.visible = true;
      f.inline.visible = true;
      f.media.validateOwners();
      expect(f.media.imageCache.version()).assertEqual(cacheVersion + 1);
      expect(f.media.viewer.visible).assertFalse();
      expect(f.video.visible).assertFalse();
      expect(f.inline.visible).assertFalse();
    });

    it('clearsOwnedPlaybackOnDisappearAndIgnoresLaterBgmUpdates', 0, () => {
      const f = new MediaFixture();
      f.media.mount();
      f.media.inlineVideoSlot = 'question-video-1';
      f.inline.visible = true;
      f.video.visible = true;
      f.media.viewer.visible = true;
      f.media.setJourneyVideo(true);
      f.media.resetForDisappear();
      expect(f.media.inlineVideoSlot).assertEqual('');
      expect(f.media.journeyVideoOpen).assertFalse();
      expect(f.media.viewer.visible).assertFalse();
      expect(f.video.visible).assertFalse();
      expect(f.inline.visible).assertFalse();
      expect(f.videoStates.join(',')).assertEqual('true,false');
      f.media.updateBgm(true);
      expect(f.videoStates.length).assertEqual(2);
    });
  });
}
