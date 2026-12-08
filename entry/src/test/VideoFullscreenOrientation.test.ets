import { window } from '@kit.ArkUI';
import { describe, expect, it } from '@ohos/hypium';
import { VideoFullscreenOrientation } from '../main/ets/platform/media/VideoFullscreenOrientation';

interface StatusBarWrite {
  name: string;
  enabled: boolean;
  animate: boolean;
}

class VideoTestWindow {
  current: window.Orientation = window.Orientation.AUTO_ROTATION;
  writes: window.Orientation[] = [];
  statusWrites: StatusBarWrite[] = [];
  failOrientation: boolean = false;
  failStatus: boolean = false;
  private accept: () => void = () => {};
  nextWrite: Promise<void> | undefined;

  holdNextWrite(): void {
    this.nextWrite = new Promise<void>((resolve) => { this.accept = resolve; });
  }

  finishWrite(): void { this.accept(); }

  policy(): VideoFullscreenOrientation {
    return new VideoFullscreenOrientation(() => this.current,
      (orientation: window.Orientation) => this.setPreferredOrientation(orientation),
      (enabled: boolean, animate: boolean) => this.setSpecificSystemBarEnabled('status', enabled, animate));
  }

  getPreferredOrientation(): window.Orientation { return this.current; }

  async setSpecificSystemBarEnabled(name: string, enabled: boolean, animate: boolean): Promise<void> {
    this.statusWrites.push({ name: name, enabled: enabled, animate: animate });
    if (this.failStatus) { throw new Error('状态栏写入失败'); }
  }

  async setPreferredOrientation(orientation: window.Orientation): Promise<void> {
    this.writes.push(orientation);
    if (this.failOrientation) { throw new Error('窗口方向写入失败'); }
    const pending = this.nextWrite;
    this.nextWrite = undefined;
    if (pending !== undefined) { await pending; }
    this.current = orientation;
  }
}

export default function videoFullscreenOrientationTests(): void {
  describe('VideoFullscreenOrientation', () => {
    it('appliesEachMinigameOrientationAndRestoresTheWindowWithMatchingAnimation', 0, async () => {
      const target = new VideoTestWindow();
      const policy = target.policy();
      const game = new Object();
      await policy.enterMinigame(game, 'portrait', false);
      expect(target.current).assertEqual(window.Orientation.PORTRAIT);
      expect(target.statusWrites[0].enabled).assertFalse();
      expect(target.statusWrites[0].animate).assertTrue();
      await policy.exit(game);
      await policy.exit(game);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION);
      expect(target.statusWrites.length).assertEqual(2);
      expect(target.statusWrites[1].enabled).assertTrue();
      expect(target.statusWrites[1].animate).assertTrue();

      await policy.enterMinigame(game, 'landscape', true);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION_LANDSCAPE_RESTRICTED);
      expect(target.statusWrites[2].enabled).assertFalse();
      expect(target.statusWrites[2].animate).assertFalse();
      await policy.exit(game);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION);
      expect(target.statusWrites[3].enabled).assertTrue();
      expect(target.statusWrites[3].animate).assertFalse();

      await policy.enterMinigame(game, 'any', true);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION_RESTRICTED);
      expect(target.statusWrites[4].enabled).assertFalse();
      await policy.exit(game);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION);
      expect(target.statusWrites[5].enabled).assertTrue();
    });

    it('restoresTheGameStatusBarWhenVideoTakesOverAndIgnoresTheStaleExit', 0, async () => {
      const target = new VideoTestWindow();
      const policy = target.policy();
      const game = new Object();
      const video = new Object();
      await policy.enterMinigame(game, 'portrait', false);
      await policy.enter(video, 1280, 720);
      await policy.exit(game);
      expect(target.current).assertEqual(window.Orientation.LANDSCAPE);
      expect(target.statusWrites.length).assertEqual(2);
      expect(target.statusWrites[1].enabled).assertTrue();
      await policy.exit(video);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION);
      expect(target.statusWrites.length).assertEqual(2);
    });

    it('restoresTheAttachedWindowOnDetachWithoutAnOverlayExit', 0, async () => {
      const target = new VideoTestWindow();
      const attachedWindow = target as Object as window.Window;
      VideoFullscreenOrientation.attach(attachedWindow);
      try {
        await VideoFullscreenOrientation.beginMinigame(new Object(), 'landscape', true);
        expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION_LANDSCAPE_RESTRICTED);
        expect(target.statusWrites[0].name).assertEqual('status');
        expect(target.statusWrites[0].enabled).assertFalse();
      } finally {
        await VideoFullscreenOrientation.detach(attachedWindow);
      }
      await VideoFullscreenOrientation.detach(attachedWindow);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION);
      expect(target.statusWrites.length).assertEqual(2);
      expect(target.statusWrites[1].name).assertEqual('status');
      expect(target.statusWrites[1].enabled).assertTrue();
      expect(target.statusWrites[1].animate).assertFalse();
    });

    it('attemptsBothRestorationsWhenEitherWindowOperationFails', 0, async () => {
      const target = new VideoTestWindow();
      const policy = target.policy();
      const game = new Object();
      target.failOrientation = true;
      await policy.enterMinigame(game, 'portrait', true);
      expect(target.statusWrites[0].enabled).assertFalse();
      await policy.exit(game);
      expect(target.statusWrites[1].enabled).assertTrue();

      target.failOrientation = false;
      target.failStatus = true;
      await policy.enterMinigame(game, 'portrait', false);
      expect(target.current).assertEqual(window.Orientation.PORTRAIT);
      await policy.exit(game);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION);
      expect(target.statusWrites[3].enabled).assertTrue();
    });

    it('restoresTheFirstGameBeforeApplyingAQueuedGame', 0, async () => {
      const target = new VideoTestWindow();
      const policy = target.policy();
      const first = new Object();
      const next = new Object();
      await policy.enterMinigame(first, 'landscape', false);
      const exit = policy.exit(first);
      const enter = policy.enterMinigame(next, 'portrait', true);
      await exit;
      await enter;
      expect(target.statusWrites.length).assertEqual(3);
      expect(target.statusWrites[1].enabled).assertTrue();
      expect(target.statusWrites[1].animate).assertTrue();
      expect(target.writes[1]).assertEqual(window.Orientation.AUTO_ROTATION);
      expect(target.statusWrites[2].enabled).assertFalse();
      expect(target.statusWrites[2].animate).assertFalse();
      expect(target.current).assertEqual(window.Orientation.PORTRAIT);
      await policy.exit(next);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION);
    });

    it('UsesDisplayAspectAndRestoresOriginalPolicy', 0, async () => {
      const target = new VideoTestWindow();
      const policy = target.policy();
      const owner: Object = new Object();
      await policy.enter(owner, 1280, 720);
      expect(target.current).assertEqual(window.Orientation.LANDSCAPE);
      await policy.exit(owner);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION);
      await policy.enter(owner, 576, 1024);
      expect(target.current).assertEqual(window.Orientation.PORTRAIT);
      await policy.exit(owner);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION);
      await policy.enter(owner, 720, 720);
      await policy.enter(owner, 0, 0);
      await policy.exit(owner);
      expect(target.writes.length).assertEqual(4);
      expect(target.statusWrites.length).assertEqual(0);
    });

    it('SerializesInFlightRotationAndIgnoresOldPlaybackExit', 0, async () => {
      const target = new VideoTestWindow();
      const policy = target.policy();
      const first: Object = new Object();
      const next: Object = new Object();
      target.holdNextWrite();
      const entered: Promise<void> = policy.enter(first, 1280, 720);
      await Promise.resolve();
      expect(target.writes[0]).assertEqual(window.Orientation.LANDSCAPE);
      const exited: Promise<void> = policy.exit(first);
      const nextEntered: Promise<void> = policy.enter(next, 720, 1280);
      const lateExit: Promise<void> = policy.exit(first);
      target.finishWrite();
      await entered;
      await exited;
      await nextEntered;
      await lateExit;
      expect(target.current).assertEqual(window.Orientation.PORTRAIT);
      await policy.exit(next);
      expect(target.current).assertEqual(window.Orientation.AUTO_ROTATION);
      expect(target.writes.length).assertEqual(3);
    });
  });
}
