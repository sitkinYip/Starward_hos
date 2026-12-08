import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { GameplayMinigameOrientation } from '../../business/GameplayModels';

/** 主窗口全屏媒体共用同一更新队列，退出时恢复方向和小游戏状态栏。 */
export class VideoFullscreenOrientation {
  private static attached: VideoFullscreenOrientation | undefined;
  private static mainWindow: window.Window | undefined;
  private static windowRelease: Promise<void> = Promise.resolve();
  private readonly read: () => window.Orientation;
  private readonly write: (orientation: window.Orientation) => Promise<void>;
  private readonly writeStatusBar: (enabled: boolean, animate: boolean) => Promise<void>;
  private owner: Object | undefined;
  private previous: window.Orientation | undefined;
  private restoreStatusBarAnimation: boolean | undefined;
  private revision: number = 0;
  private updates: Promise<void> = Promise.resolve();

  constructor(read: () => window.Orientation, write: (orientation: window.Orientation) => Promise<void>,
    writeStatusBar?: (enabled: boolean, animate: boolean) => Promise<void>) {
    this.read = read;
    this.write = write;
    this.writeStatusBar = writeStatusBar ?? (async (): Promise<void> => {});
  }

  static attach(target: window.Window): void {
    if (VideoFullscreenOrientation.mainWindow === target) { return; }
    if (VideoFullscreenOrientation.attached !== undefined) {
      VideoFullscreenOrientation.windowRelease = VideoFullscreenOrientation.attached.reset();
    }
    VideoFullscreenOrientation.mainWindow = target;
    const policy = new VideoFullscreenOrientation(() => target.getPreferredOrientation(),
      (orientation: window.Orientation) => target.setPreferredOrientation(orientation),
      (enabled: boolean, animate: boolean) => target.setSpecificSystemBarEnabled('status', enabled, animate));
    policy.updates = VideoFullscreenOrientation.windowRelease;
    VideoFullscreenOrientation.attached = policy;
  }

  static detach(target: window.Window): Promise<void> {
    if (VideoFullscreenOrientation.mainWindow !== target) { return VideoFullscreenOrientation.windowRelease; }
    if (VideoFullscreenOrientation.attached !== undefined) {
      VideoFullscreenOrientation.windowRelease = VideoFullscreenOrientation.attached.reset();
    }
    VideoFullscreenOrientation.attached = undefined;
    VideoFullscreenOrientation.mainWindow = undefined;
    return VideoFullscreenOrientation.windowRelease;
  }

  static begin(owner: Object, width: number, height: number): void {
    void VideoFullscreenOrientation.attached?.enter(owner, width, height);
  }

  static end(owner: Object): void {
    void VideoFullscreenOrientation.attached?.exit(owner);
  }

  static beginMinigame(owner: Object, orientation: GameplayMinigameOrientation, reducedMotion: boolean): Promise<void> {
    return VideoFullscreenOrientation.attached?.enterMinigame(owner, orientation, reducedMotion) ?? Promise.resolve();
  }

  enter(owner: Object, width: number, height: number): Promise<void> {
    if (!Number.isFinite(width) || !Number.isFinite(height) || width <= 0 || height <= 0 || width === height) {
      return this.updates;
    }
    return this.enterPolicy(owner, width > height ? window.Orientation.LANDSCAPE : window.Orientation.PORTRAIT);
  }

  enterMinigame(owner: Object, orientation: GameplayMinigameOrientation, reducedMotion: boolean): Promise<void> {
    let preferred = window.Orientation.PORTRAIT;
    if (orientation === 'landscape') {
      preferred = window.Orientation.AUTO_ROTATION_LANDSCAPE_RESTRICTED;
    } else if (orientation === 'any') {
      preferred = window.Orientation.AUTO_ROTATION_RESTRICTED;
    }
    return this.enterPolicy(owner, preferred, !reducedMotion);
  }

  private enterPolicy(owner: Object, orientation: window.Orientation, hideStatusBarAnimation?: boolean): Promise<void> {
    this.owner = owner;
    return this.schedule(orientation, hideStatusBarAnimation);
  }

  exit(owner: Object): Promise<void> {
    return this.owner === owner ? this.reset() : this.updates;
  }

  private reset(): Promise<void> {
    this.owner = undefined;
    return this.schedule(undefined);
  }

  private schedule(orientation: window.Orientation | undefined, hideStatusBarAnimation?: boolean): Promise<void> {
    const revision: number = ++this.revision;
    this.updates = this.updates.then(async (): Promise<void> => {
      // 已隐藏的状态栏必须先恢复，即使下一次全屏进入已经入队。
      const restoringMinigame = orientation === undefined && this.restoreStatusBarAnimation !== undefined;
      if (revision !== this.revision && !restoringMinigame) { return; }
      if (hideStatusBarAnimation === undefined && this.restoreStatusBarAnimation !== undefined) {
        await this.updateStatusBar(true, this.restoreStatusBarAnimation);
      }
      await this.updateOrientation(orientation);
      if (hideStatusBarAnimation !== undefined && revision === this.revision) {
        await this.updateStatusBar(false, hideStatusBarAnimation);
      }
    });
    return this.updates;
  }

  private async updateOrientation(orientation: window.Orientation | undefined): Promise<void> {
    try {
      if (orientation !== undefined) {
        const current = this.read();
        if (this.previous === undefined) { this.previous = current; }
        if (current !== orientation) { await this.write(orientation); }
      } else if (this.previous !== undefined) {
        await this.write(this.previous);
        this.previous = undefined;
      }
    } catch {
      hilog.warn(0x0000, 'StarwardVideo', 'Could not update the main window orientation for fullscreen media');
    }
  }

  private async updateStatusBar(enabled: boolean, animate: boolean): Promise<void> {
    // 隐藏请求即使报错也可能已生效，退出时仍尝试恢复。
    if (!enabled) { this.restoreStatusBarAnimation = animate; }
    try {
      await this.writeStatusBar(enabled, animate);
      if (enabled) { this.restoreStatusBarAnimation = undefined; }
    } catch {
      hilog.warn(0x0000, 'StarwardVideo', 'Could not set fullscreen status bar visibility to %{public}s',
        enabled ? 'visible' : 'hidden');
    }
  }
}
