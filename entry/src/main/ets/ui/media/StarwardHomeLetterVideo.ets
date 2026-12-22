import { common } from '@kit.AbilityKit';
import { ClueVideoFile, ClueVideoFileLoader } from '../../platform/media/ClueVideoFile';
import { STARWARD_RADIUS_ROUND } from '../core/StarwardRadii';
import { StarwardMaterial } from '../core/StarwardMaterial';
import { starwardPress } from '../core/StarwardLighting';

class HomeLetterVideoAttempt {
  readonly file: ClueVideoFile;
  readonly controller: VideoController = new VideoController();
  duration: number = 0;
  prepared: boolean = false;
  finished: boolean = false;

  constructor(file: ClueVideoFile) { this.file = file; }

  pause(): void {
    try { this.controller.pause(); } catch { /* 原生播放器可能尚未就绪。 */ }
  }

  release(): void {
    try { this.controller.stop(); } catch { /* 卸载也会停止原生播放器。 */ }
    this.file.release();
  }
}

@ObservedV2
export class HomeLetterVideoPlayback {
  @Trace attempt: HomeLetterVideoAttempt | null = null;
  @Trace muted: boolean = false;
  @Trace progress: number = 0;
  @Trace failed: boolean = false;
  private loader: ClueVideoFileLoader | null = null;
  private active: boolean = false;
  private position: number = 0;

  async resume(source: string, cacheDir: string, current: () => boolean): Promise<void> {
    if (!current() || this.active) { return; }
    this.active = true;
    const attempt: HomeLetterVideoAttempt | null = this.attempt;
    if (attempt !== null) {
      if (attempt.prepared && !attempt.finished) {
        try { attempt.controller.start(); } catch { this.fail(attempt); }
      }
      return;
    }
    if (this.failed) { return; }
    const loader: ClueVideoFileLoader = new ClueVideoFileLoader(cacheDir);
    this.loader = loader;
    try {
      const file: ClueVideoFile = await loader.load(source);
      if (this.loader === loader && this.active && current()) { this.attempt = new HomeLetterVideoAttempt(file); }
      else { file.release(); }
    } catch {
      if (this.loader === loader && this.active && current()) { this.failed = true; }
    } finally {
      if (this.loader === loader) { this.loader = null; }
    }
  }

  pause(): void {
    this.active = false;
    this.loader?.cancel();
    this.loader = null;
    this.attempt?.pause();
  }

  detachPlayer(): void {
    this.pause();
    const attempt: HomeLetterVideoAttempt | null = this.attempt;
    this.attempt = null;
    this.failed = false;
    attempt?.release();
  }

  dispose(): void {
    this.detachPlayer();
    this.position = 0;
    this.progress = 0;
  }

  beforePlayback(attempt: HomeLetterVideoAttempt, current: boolean): void {
    if (!this.active || !current || this.attempt !== attempt) { attempt.pause(); }
  }

  prepared(attempt: HomeLetterVideoAttempt, duration: number, current: boolean): void {
    if (this.attempt !== attempt) { return; }
    attempt.prepared = true;
    attempt.duration = Number.isFinite(duration) && duration > 0 ? duration : 0;
    try {
      if (this.position > 0 && attempt.duration > 0) {
        attempt.controller.setCurrentTime(Math.min(this.position, attempt.duration), SeekMode.Accurate);
      }
      if (this.active && current) { attempt.controller.start(); }
    } catch { this.fail(attempt); }
  }

  update(attempt: HomeLetterVideoAttempt, time: number): void {
    if (this.attempt === attempt && this.active && attempt.duration > 0 && Number.isFinite(time)) {
      this.position = Math.max(0, Math.min(attempt.duration, time));
      this.progress = this.position / attempt.duration * 100;
    }
  }

  finish(attempt: HomeLetterVideoAttempt, loop: boolean): void {
    if (this.attempt === attempt && !loop) { attempt.finished = true; this.progress = 100; }
  }

  fail(attempt: HomeLetterVideoAttempt): void {
    if (this.attempt !== attempt) { return; }
    this.attempt = null;
    this.failed = true;
    attempt.release();
  }
}

@ComponentV2
export struct StarwardHomeLetterVideo {
  @Require @Param playback: HomeLetterVideoPlayback;
  @Require @Param source: string;
  @Require @Param current: () => boolean;
  @Param active: boolean = false;
  @Param independentAudio: boolean = false;
  @Param loop: boolean = false;
  @Param immersive: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param progressColor: ResourceColor = '#E3C27A';
  @Event fullscreen: () => void = () => {};
  private readonly blurEnabled: boolean = StarwardMaterial.backgroundBlurAllowed();

  aboutToAppear(): void { this.syncPlayback(); }

  aboutToDisappear(): void { this.playback.detachPlayer(); }

  @Monitor('active')
  private syncPlayback(): void {
    if (!this.active) { this.playback.pause(); return; }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (context !== undefined) { void this.playback.resume(this.source, context.cacheDir, this.current); }
  }

  @Builder
  private player(attempt: HomeLetterVideoAttempt) {
    Video({ src: attempt.file.uri, controller: attempt.controller, posterOptions: { showFirstFrame: true } })
      .id('home-letter-video-player').width('100%').height('100%').objectFit(this.immersive ? ImageFit.Contain : ImageFit.Cover)
      .controls(false).muted(this.playback.muted).autoPlay(false).loop(this.loop)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      .onStart(() => this.playback.beforePlayback(attempt, this.active && this.current()))
      .onPrepared((event: PreparedInfo) => this.playback.prepared(attempt, event.duration, this.active && this.current()))
      .onUpdate((event: PlaybackInfo) => this.playback.update(attempt, event.time))
      .onFinish(() => this.playback.finish(attempt, this.loop))
      .onError(() => this.playback.fail(attempt))
  }

  private controlIcon(fullscreen: boolean): Resource {
    if (fullscreen) { return $r('app.media.icon_home_letter_fullscreen'); }
    return this.playback.muted ? $r('app.media.icon_home_letter_muted') : $r('app.media.icon_home_letter_sound');
  }

  private controlDescription(fullscreen: boolean): string {
    if (fullscreen) { return '全屏播放'; }
    if (this.immersive) { return this.playback.muted ? '轻触开声' : '有声，点击静音'; }
    return this.playback.muted ? '已静音，开启声音' : '有声，关闭声音';
  }

  @Builder
  private control(fullscreen: boolean) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 5 }) {
        Image(this.controlIcon(fullscreen)).width(15).height(15).fillColor('#F5F2ED').accessibilityLevel('no')
        if (!fullscreen) {
          Text(this.playback.muted ? (this.immersive ? '轻触开声' : '已静音') : '有声')
            .fontSize(12).fontColor('#F5F2ED').maxLines(1)
        }
      }.padding({ left: fullscreen ? 0 : 11, right: fullscreen ? 0 : 11 })
        .constraintSize({ minWidth: 34, minHeight: 34 }).justifyContent(FlexAlign.Center)
        .backgroundBlurStyle(this.blurEnabled ? BlurStyle.COMPONENT_THIN : BlurStyle.NONE)
        .backgroundColor(this.blurEnabled ? '#8F0B111A' : '#E00B111A')
        .border({ width: 1, radius: STARWARD_RADIUS_ROUND, color: '#55FFFFFF' }).clip(true)
    }.id(fullscreen ? 'home-letter-video-fullscreen' : 'home-letter-video-sound')
      .constraintSize({ minWidth: 44, minHeight: 44 }).padding(0).backgroundColor(Color.Transparent)
      .accessibilityText(this.controlDescription(fullscreen)).clickEffect(starwardPress(this.reducedMotion))
      .onClick(() => {
        if (!this.active || !this.current()) { return; }
        if (fullscreen) { this.fullscreen(); } else { this.playback.muted = !this.playback.muted; }
      })
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      if (this.playback.attempt !== null) { this.player(this.playback.attempt) }
      Column() {
        Row({ space: 3 }) {
          if (!this.independentAudio) { this.control(false) }
          this.control(true)
        }.padding({ right: 9, bottom: 3 })
        Progress({ value: this.playback.progress, total: 100, type: ProgressType.Linear })
          .id('home-letter-video-progress').width('100%').height(2).color(this.progressColor).backgroundColor('#35FFFFFF')
          .style({ strokeWidth: 2, enableSmoothEffect: !this.reducedMotion }).accessibilityLevel('no')
      }.width('100%').alignItems(HorizontalAlign.End).visibility(this.playback.failed ? Visibility.Hidden : Visibility.Visible)
    }.width('100%').height('100%')
  }
}
