import { curves, window } from '@kit.ArkUI';
import { ClueVideoFile, ClueVideoFileLoader } from '../../platform/media/ClueVideoFile';
import { QuestionImageResult } from '../../platform/media/QuestionImageLoader';
import { VideoFullscreenOrientation } from '../../platform/media/VideoFullscreenOrientation';
import { safeBottomInset, safeLeftInset, safeRightInset, safeTopInset } from '../core/SafeAreaInsets';
import { StarwardMediaChrome, StarwardMediaFeedback, StarwardVideoStage } from './StarwardMediaStage';
import { mediaPanelTop, mediaPanelWidth, mediaStageLimit } from './StarwardMediaLayout';
import { STARWARD_PAGE_TRANSITION_MS } from '../core/StarwardMotion';

class VideoAttempt {
  readonly controller: VideoController = new VideoController();
  file: ClueVideoFile | null = null;

  release(): void {
    try { this.controller.stop(); } catch { /* The native player may not have prepared yet. */ }
    this.file?.release();
    this.file = null;
  }
}

/** Owns one authorized playback. Cover playbacks report their outcome after dismissal. */
@ObservedV2
export class StarwardVideoViewerState {
  @Trace visible: boolean = false;
  @Trace closing: boolean = false;
  @Trace sessionId: number = 0;
  @Trace phase: 'idle' | 'loading' | 'ready' | 'failed' = 'idle';
  @Trace attempt: VideoAttempt | null = null;
  @Trace poster: QuestionImageResult | undefined = undefined;
  private request: VideoAttempt | null = null;
  private loader: ClueVideoFileLoader | null = null;
  private source: string = '';
  private ownerCurrent: () => boolean = () => false;
  private playbackReady: (() => Promise<boolean>) | undefined;
  private finished: ((ended: boolean) => void) | undefined = undefined;
  private endedNaturally: boolean = false;
  private fullscreen: boolean = false;
  private readonly embedded: boolean;
  private readonly orientFullscreen: boolean;
  private pausedAt: number = 0;
  private playbackTime: number = 0;

  constructor(embedded: boolean = false, orientFullscreen: boolean = false) {
    this.embedded = embedded;
    this.orientFullscreen = orientFullscreen;
  }

  open(source: string, cacheDir: string, ownerCurrent: () => boolean,
    finished?: (ended: boolean) => void, playbackReady?: () => Promise<boolean>,
    poster?: QuestionImageResult, pausedAt: number = 0): boolean {
    if (this.visible || this.closing || source.length === 0 || !ownerCurrent()) { return false; }
    this.sessionId++;
    this.source = source;
    this.ownerCurrent = ownerCurrent;
    this.finished = finished;
    this.playbackReady = playbackReady;
    this.poster = poster?.retain();
    this.pausedAt = this.embedded ? pausedAt : 0;
    this.playbackTime = 0;
    this.endedNaturally = false;
    this.loader = new ClueVideoFileLoader(cacheDir);
    this.visible = true;
    this.load(this.sessionId);
    return true;
  }

  private active(sessionId: number): boolean {
    return this.visible && !this.closing && sessionId === this.sessionId && this.ownerCurrent();
  }

  private current(sessionId: number, attempt: VideoAttempt): boolean {
    return this.active(sessionId) && this.request === attempt;
  }

  private async load(sessionId: number): Promise<void> {
    const loader: ClueVideoFileLoader | null = this.loader;
    if (!this.active(sessionId) || loader === null) { return; }
    const attempt: VideoAttempt = new VideoAttempt();
    this.request = attempt;
    this.phase = 'loading';
    try {
      const file: ClueVideoFile = await loader.load(this.source);
      if (!this.current(sessionId, attempt)) { file.release(); return; }
      attempt.file = file;
      this.attempt = attempt;
    } catch {
      this.fail(sessionId, attempt);
    }
  }

  retry(sessionId: number): void {
    if (this.active(sessionId) && this.phase === 'failed') { this.load(sessionId); }
  }

  async prepared(sessionId: number, attempt: VideoAttempt, duration: number): Promise<void> {
    if (!this.current(sessionId, attempt) || this.phase !== 'loading') { return; }
    try {
      const gate = this.playbackReady;
      const ready: boolean = gate === undefined || await gate();
      if (!this.current(sessionId, attempt) || this.phase !== 'loading') { return; }
      if (!ready) { this.fail(sessionId, attempt); return; }
      if (this.restoringPaused()) {
        this.playbackTime = Number.isFinite(duration) && duration > 0 ? Math.min(this.pausedAt, duration) : this.pausedAt;
        attempt.controller.setCurrentTime(this.playbackTime, SeekMode.Accurate);
        this.phase = 'ready';
      } else {
        this.phase = 'ready';
        attempt.controller.start();
      }
    } catch {
      this.fail(sessionId, attempt);
    }
  }

  restoringPaused(): boolean { return this.pausedAt > 0; }

  pausePosition(): number {
    return this.embedded && this.phase === 'ready' && this.active(this.sessionId) ? this.playbackTime : 0;
  }

  positionChanged(sessionId: number, attempt: VideoAttempt, time: number): void {
    if (this.embedded && this.phase === 'ready' && this.current(sessionId, attempt) &&
      Number.isFinite(time) && time >= 0) { this.playbackTime = time; }
  }

  fail(sessionId: number, attempt: VideoAttempt): void {
    if (!this.current(sessionId, attempt)) { return; }
    this.clearAttempt();
    this.phase = 'failed';
  }

  ended(sessionId: number, attempt: VideoAttempt): void {
    if (!this.current(sessionId, attempt) || this.phase !== 'ready') { return; }
    this.endedNaturally = true;
    this.close(sessionId, this.embedded);
  }

  fullscreenChanged(sessionId: number, attempt: VideoAttempt, fullscreen: boolean): void {
    if (!this.current(sessionId, attempt) || this.fullscreen === fullscreen) { return; }
    this.fullscreen = fullscreen;
    if (!this.orientFullscreen) { return; }
    if (fullscreen && attempt.file !== null) {
      VideoFullscreenOrientation.begin(attempt, attempt.file.width, attempt.file.height);
    } else {
      VideoFullscreenOrientation.end(attempt);
    }
  }

  exitFullscreen(sessionId: number): boolean {
    if (sessionId !== this.sessionId || !this.fullscreen || this.request === null) { return false; }
    try { this.request.controller.exitFullscreen(); } catch { return false; }
    return true;
  }

  validateOwner(): void {
    if ((this.visible || (this.closing && this.attempt !== null)) && !this.ownerCurrent()) { this.close(this.sessionId, true); }
  }

  close(sessionId: number, immediate: boolean = false): void {
    if (sessionId !== this.sessionId || (!this.visible && !this.closing)) { return; }
    this.visible = false;
    this.closing = !immediate;
    // 退场期间保留已暂停的画面。失效、内嵌和未就绪视频仍立即释放。
    if (!immediate && !this.embedded && this.phase === 'ready' && !this.fullscreen &&
      this.attempt !== null && this.ownerCurrent()) {
      try {
        this.attempt.controller.pause();
        return;
      } catch { /* 播放器已失效时直接清理。 */ }
    }
    this.clearAttempt();
    this.loader = null;
    const poster: QuestionImageResult | undefined = this.poster;
    this.poster = undefined;
    poster?.release();
    this.source = '';
    this.ownerCurrent = () => false;
    this.playbackReady = undefined;
    this.pausedAt = 0;
    this.playbackTime = 0;
    this.phase = 'idle';
    if (immediate) {
      this.finished = undefined;
      this.endedNaturally = false;
    }
  }

  disappeared(sessionId: number): void {
    if (sessionId !== this.sessionId) { return; }
    const finished = this.finished;
    const ended: boolean = this.endedNaturally;
    this.close(sessionId, true);
    finished?.(ended);
  }

  private clearAttempt(): void {
    const attempt: VideoAttempt | null = this.request;
    const fullscreen: boolean = this.fullscreen;
    this.request = null;
    this.fullscreen = false;
    this.loader?.cancel();
    if (fullscreen && attempt !== null) {
      try { attempt.controller.exitFullscreen(); } catch { /* Closing also unmounts the player. */ }
    }
    if (this.orientFullscreen && attempt !== null) { VideoFullscreenOrientation.end(attempt); }
    attempt?.release();
    this.attempt = null;
  }
}

@ComponentV2
struct StarwardNativeVideo {
  @Require @Param model: StarwardVideoViewerState;
  @Require @Param sessionId: number;
  @Require @Param attempt: VideoAttempt;
  @Require @Param nodeId: string;
  @Param muted: boolean = false;

  build() {
    Video({ src: this.attempt.file?.uri, controller: this.attempt.controller, previewUri: this.model.poster?.pixels,
      posterOptions: { showFirstFrame: this.model.poster === undefined || this.model.restoringPaused() } })
      .id(this.nodeId).width('100%').height('100%').objectFit(ImageFit.Contain)
      .autoPlay(false).muted(this.muted)
      .controls(this.model.phase === 'ready')
      .hitTestBehavior(this.model.phase === 'ready' ? HitTestMode.Default : HitTestMode.None)
      .onPrepared((event: PreparedInfo) => this.model.prepared(this.sessionId, this.attempt, event.duration))
      .onUpdate((event: PlaybackInfo) => this.model.positionChanged(this.sessionId, this.attempt, event.time))
      .onSeeked((event: PlaybackInfo) => this.model.positionChanged(this.sessionId, this.attempt, event.time))
      .onError(() => this.model.fail(this.sessionId, this.attempt))
      .onFinish(() => this.model.ended(this.sessionId, this.attempt))
      .onFullscreenChange((event: FullscreenInfo) =>
        this.model.fullscreenChanged(this.sessionId, this.attempt, event.fullscreen))
  }
}

@ComponentV2
export struct StarwardInlineVideo {
  @Require @Param model: StarwardVideoViewerState;
  @Require @Param sessionId: number;
  @Require @Param nodeId: string;
  @Param reducedMotion: boolean = true;

  build() {
    Stack() {
      if (this.model.attempt !== null) {
        StarwardNativeVideo({ model: this.model, sessionId: this.sessionId, attempt: this.model.attempt,
          nodeId: `${this.nodeId}-player` })
      } else if (this.model.phase === 'loading' && this.model.poster !== undefined) {
        Image(this.model.poster.pixels).width('100%').height('100%').objectFit(ImageFit.Contain)
          .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      }
      if (this.model.phase === 'loading' || this.model.phase === 'failed') {
        StarwardMediaFeedback({ prefix: this.nodeId, failed: this.model.phase === 'failed',
          reducedMotion: this.reducedMotion, retry: () => this.model.retry(this.sessionId) })
      }
    }.width('100%').height('100%').backgroundColor($r('app.color.media_cinema'))
  }
}

@ComponentV2
export struct StarwardVideoViewer {
  @Env(ReadonlyEnvKey.WINDOW_SIZE) windowSize: window.SizeInVP;
  @Env(ReadonlyEnvKey.WINDOW_AVOID_AREA) avoidArea: window.UIEnvWindowAvoidAreaInfoVP;
  @Require @Param model: StarwardVideoViewerState;
  @Require @Param sessionId: number;
  @Param reducedMotion: boolean = true;
  @Param motionEnabled: boolean = false;
  @Param muted: boolean = false;

  @Computed
  get awaitingReveal(): boolean {
    return this.motionEnabled && !this.reducedMotion && this.model.phase === 'loading';
  }

  private safeTop(): number {
    return safeTopInset(this.avoidArea);
  }

  private safeBottom(): number {
    return safeBottomInset(this.avoidArea);
  }

  private safeLeft(): number {
    return safeLeftInset(this.avoidArea);
  }

  private availableWidth(): number {
    return this.windowSize.width - this.safeLeft() - safeRightInset(this.avoidArea);
  }

  private availableHeight(): number { return this.windowSize.height - this.safeTop() - this.safeBottom(); }
  private panelWidth(): number { return mediaPanelWidth(this.availableWidth()); }

  private aspect(): number {
    const file: ClueVideoFile | null | undefined = this.model.attempt?.file;
    return file && file.width > 0 && file.height > 0 ? file.width / file.height : 16 / 9;
  }

  private stageWidth(): number {
    const natural: number = this.model.attempt?.file?.width || this.panelWidth();
    return Math.max(1, Math.min(this.panelWidth(), natural, mediaStageLimit(this.availableHeight(), 0) * this.aspect()));
  }

  private stageHeight(): number { return this.stageWidth() / this.aspect(); }

  @Builder
  stage() {
    Stack() {
      if (this.model.phase === 'loading' && this.model.poster !== undefined &&
        (this.model.attempt === null || this.awaitingReveal)) {
        Image(this.model.poster.pixels).width('100%').height('100%').objectFit(ImageFit.Contain)
          .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      }
      if (this.model.attempt !== null) {
        Stack() {
          StarwardNativeVideo({ model: this.model, sessionId: this.sessionId, attempt: this.model.attempt,
            nodeId: 'gameplay-video-player', muted: this.muted })
        }.width('100%').height('100%')
          .opacity(this.awaitingReveal ? 0 : 1).translate({ y: this.awaitingReveal ? 10 : 0 })
          .scale({ x: this.awaitingReveal ? 0.97 : 1, y: this.awaitingReveal ? 0.97 : 1 })
          .animation({ duration: this.motionEnabled && !this.reducedMotion ? STARWARD_PAGE_TRANSITION_MS : 0,
            curve: curves.cubicBezierCurve(0.16, 1, 0.3, 1) })
      }
      if (this.model.phase === 'loading' || this.model.phase === 'failed') {
        StarwardMediaFeedback({ prefix: 'gameplay-video', failed: this.model.phase === 'failed',
          reducedMotion: this.reducedMotion, retry: () => this.model.retry(this.sessionId) })
      }
    }.width('100%').height('100%')
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      StarwardMediaChrome({ prefix: 'gameplay-video', left: this.safeLeft() + (this.availableWidth() - this.panelWidth()) / 2,
        topInset: this.safeTop(), panelWidth: this.panelWidth(), reducedMotion: this.reducedMotion,
        close: () => this.model.close(this.sessionId) })
      StarwardVideoStage({ stageWidth: this.stageWidth(), stageHeight: this.stageHeight(),
        content: (): void => { this.stage() } })
        .position({ x: this.safeLeft() + (this.availableWidth() - this.stageWidth()) / 2,
          y: this.safeTop() + mediaPanelTop(this.availableHeight(), this.stageHeight()) })
    }.id('gameplay-video-viewer').width('100%').height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
        [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END]).accessibilityText('视频播放器')
      .transition(this.reducedMotion ? TransitionEffect.IDENTITY :
        TransitionEffect.opacity(0).combine(TransitionEffect.scale({ x: 1.025, y: 1.025 })))
  }
}
