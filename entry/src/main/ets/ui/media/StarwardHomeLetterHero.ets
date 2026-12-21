import { StarwardImageOrigins } from './StarwardImageOrigins';
import { window } from '@kit.ArkUI';
import { hasHomeLetterMessage, HomeLetter, isPureHomeLetterLottie, showsHomeLetterAction,
  showsHomeLetterHero } from '../../business/HomeLetter';
import { HomeLetterMotion } from '../../features/HomeLetterMotion';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { safeBottomInset, safeLeftInset, safeRightInset, safeTopInset } from '../core/SafeAreaInsets';
import { STARWARD_RADIUS_CONTROL } from '../core/StarwardRadii';
import { StarwardStarRingEmblem } from '../primitives/StarwardStarRingEmblem';
import { homeLetterLottieSize, HomeLetterStageSize } from './HomeLetterStageSize';
import { ManagedQuestionImage } from './ManagedQuestionImage';
import { HomeLetterVideoPlayback, StarwardHomeLetterVideo } from './StarwardHomeLetterVideo';
import { StarwardLottieView } from './StarwardLottieView';

@ComponentV2
export struct StarwardHomeLetterHero {
  @Env(ReadonlyEnvKey.WINDOW_SIZE) private windowSize: window.SizeInVP;
  @Env(ReadonlyEnvKey.WINDOW_AVOID_AREA) private avoidArea: window.UIEnvWindowAvoidAreaInfoVP;
  @Require @Param letter: HomeLetter;
  @Require @Param motion: HomeLetterMotion;
  @Require @Param imageCache: QuestionImageCache;
  @Require @Param current: () => boolean;
  @Require @Param playback: HomeLetterVideoPlayback;
  @Param active: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event fullscreen: () => void = () => {};
  private readonly origins: StarwardImageOrigins = new StarwardImageOrigins();
  @Event previewHero: (origins: StarwardImageOrigins) => void = () => {};
  @Local private poster: ManagedQuestionImage = new ManagedQuestionImage();

  aboutToAppear(): void {
    this.poster.mount();
    this.loadPoster();
  }

  aboutToDisappear(): void { this.origins.update(0, 0); this.poster.unmount(); }

  private posterSource(): string {
    return this.letter.heroType === 'image' ? this.letter.heroUrl : this.letter.heroPosterUrl;
  }

  @Monitor('poster.state', 'motion')
  private syncPoster(): void {
    this.motion.hasPoster = this.poster.value !== undefined;
  }

  @Monitor('active', 'motion.delayed', 'motion.state')
  private loadPoster(): void {
    if (!this.active || (this.letter.heroType === 'lottie' && (this.motion.state === 'ready' ||
      (!this.motion.delayed && this.motion.state !== 'failed')))) {
      if (this.poster.state === 'loading') { this.poster.cancel(); }
      return;
    }
    const source: string = this.posterSource();
    if (source.length > 0 && this.poster.state === 'idle') {
      void this.poster.load({ source, cache: this.imageCache, requireActive: true, isActive: () => this.active,
        isCurrent: this.current });
    }
  }

  private stageVisible(): boolean {
    return showsHomeLetterHero(this.letter, this.motion.state === 'failed',
      this.letter.heroType === 'lottie' ? this.poster.value !== undefined :
        this.posterSource().length > 0 && this.poster.state !== 'failed');
  }

  private immersive(): boolean { return this.letter.template === 'immersive'; }

  @Computed
  get stageSize(): HomeLetterStageSize {
    const side: number = Math.max(safeLeftInset(this.avoidArea), safeRightInset(this.avoidArea));
    const height: number = Math.max(1, this.windowSize.height);
    const width: number = Math.max(1, this.windowSize.width - 2 * Math.max(18, side));
    if (this.letter.heroType === 'lottie') {
      return homeLetterLottieSize(this.windowSize.width, height, this.motion.asset?.ratio ?? 1, isPureHomeLetterLottie(this.letter),
        showsHomeLetterAction(this.letter), side, safeTopInset(this.avoidArea, true), safeBottomInset(this.avoidArea));
    }
    if (this.letter.heroType === 'video') {
      const videoWidth: number = Math.min(width, height * 0.72, 620);
      return { width: videoWidth, height: videoWidth * 10 / 16 };
    }
    const imageWidth: number = Math.min(width, 580);
    return { width: imageWidth, height: Math.min(imageWidth * 0.75, height * 0.4, 360) };
  }

  private stageRatio(): number {
    if (this.immersive()) { return this.stageSize.width / this.stageSize.height; }
    return this.letter.heroType === 'video' ? 16 / 10 : 4 / 3;
  }

  private stageColor(): ResourceColor {
    if (this.immersive()) { return Color.Transparent; }
    return this.letter.heroType === 'video' ? '#111827' : $r('app.color.home_letter_stage');
  }

  private ringDiameter(): number {
    return this.immersive() ? Math.min(this.windowSize.width * 0.38, this.windowSize.height * 0.23, 176) :
      Math.min(this.windowSize.width * 0.27, this.windowSize.height * 0.17, 108);
  }

  @Builder
  private loading() {
    Column({ space: 8 }) {
      StarwardStarRingEmblem({ diameter: this.ringDiameter(), motionEnabled: this.active && !this.reducedMotion })
      Text('正在加载动效…').fontSize(13).fontColor($r('app.color.text'))
    }.id('home-letter-loading').accessibilityGroup(true).accessibilityText('正在加载动效')
      .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  private fallback() {
    Column({ space: 8 }) {
      Text(this.letter.title).fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.strong'))
        .textAlign(TextAlign.Center).maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.letter.heroType === 'lottie' ? '动效暂时无法播放' : '媒体暂时无法加载')
        .fontSize(14).fontColor($r('app.color.text'))
    }.id('home-letter-fallback').width('100%').constraintSize({ maxWidth: 420 }).padding(18)
      .hitTestBehavior(HitTestMode.Block)
  }

  build() {
    if (!this.stageVisible() && !hasHomeLetterMessage(this.letter)) {
      this.fallback()
    } else if (this.stageVisible()) {
      Stack() {
        if (this.poster.value !== undefined && this.motion.state !== 'ready') {
          if (this.origins.transitionId(0)) {
            Image(this.poster.value.pixels).width('100%').height('100%')
              .objectFit(this.immersive() ? ImageFit.Contain : ImageFit.Cover)
              .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
              .transition(TransitionEffect.IDENTITY)
          }
          Image(this.poster.value.pixels).id('home-letter-poster').width('100%').height('100%')
            .objectFit(this.immersive() || this.letter.heroType === 'lottie' ? ImageFit.Contain : ImageFit.Cover)
            .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
            .geometryTransition(this.reducedMotion || this.letter.heroType !== 'image' ? '' : this.origins.transitionId(0), { follow: true })
            .transition(this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.OPACITY)
        } else if (this.motion.showsRing()) {
          this.loading()
        }
        if (this.letter.heroType === 'video') {
          StarwardHomeLetterVideo({ source: this.letter.heroUrl, loop: this.letter.heroLoop, playback: this.playback,
            active: this.active, current: this.current, reducedMotion: this.reducedMotion,
            immersive: this.immersive(),
            progressColor: this.letter.template === 'invitation' ? '#E3C27A' : $r('app.color.accent'),
            fullscreen: () => this.fullscreen() })
          if (this.playback.failed && !hasHomeLetterMessage(this.letter) && this.poster.value === undefined) {
            this.fallback()
          }
        } else if (this.letter.heroType === 'lottie' && this.motion.asset !== undefined) {
          StarwardLottieView({ asset: this.motion.asset, loop: this.letter.heroLoop, current: this.current,
            active: this.active, reducedMotion: this.reducedMotion, fadeIn: this.motion.delayed,
            frameReady: () => this.motion.frameReady(), failed: () => this.motion.fail() })
        } else if (this.immersive() && this.letter.heroType === 'image' && this.poster.value !== undefined) {
          Button({ type: ButtonType.Normal }).id('home-letter-preview').width('100%').height('100%')
            .backgroundColor(Color.Transparent).accessibilityText('放大查看信件主图')
            .enabled(this.active).onClick(() => this.previewHero(this.origins))
        }
      }.id('home-letter-hero').width(this.immersive() ? this.stageSize.width : '100%').constraintSize({ maxWidth: '100%' })
      .onVisibleAreaChange([0], (_visible: boolean, ratio: number) => this.origins.update(0, ratio))
        .aspectRatio(this.stageRatio()).backgroundColor(this.stageColor())
        .hitTestBehavior(isPureHomeLetterLottie(this.letter) ? HitTestMode.Block : HitTestMode.Default)
        .border({ width: this.letter.template === 'welcome' ? 1 : 0, color: $r('app.color.accent_border'),
          radius: this.letter.template === 'welcome' || (this.immersive() && this.letter.heroType === 'video') ?
            STARWARD_RADIUS_CONTROL : 0 }).clip(true)
        .margin({ top: this.letter.template === 'welcome' ? 14 : 0, bottom: this.letter.template === 'welcome' ? 10 : 0 })
    }
  }
}
