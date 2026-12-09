import { HomeLetter, showsHomeLetterHero } from '../../business/HomeLetter';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { STARWARD_RADIUS_CONTROL } from '../core/StarwardRadii';
import { ManagedQuestionImage } from './ManagedQuestionImage';
import { HomeLetterVideoPlayback, StarwardHomeLetterVideo } from './StarwardHomeLetterVideo';
import { StarwardLottieView } from './StarwardLottieView';

@ComponentV2
export struct StarwardHomeLetterHero {
  @Require @Param letter: HomeLetter;
  @Require @Param imageCache: QuestionImageCache;
  @Require @Param current: () => boolean;
  @Require @Param playback: HomeLetterVideoPlayback;
  @Param active: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event fullscreen: () => void = () => {};
  @Local private poster: ManagedQuestionImage = new ManagedQuestionImage();
  @Local private animationFailed: boolean = false;
  @Local private animationReady: boolean = false;

  aboutToAppear(): void {
    this.poster.mount();
    this.loadPoster();
  }

  aboutToDisappear(): void { this.poster.unmount(); }

  private posterSource(): string {
    return this.letter.heroType === 'image' ? this.letter.heroUrl : this.letter.heroPosterUrl;
  }

  @Monitor('active')
  private loadPoster(): void {
    if (!this.active) {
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
    return showsHomeLetterHero(this.letter, this.animationFailed,
      this.posterSource().length > 0 && this.poster.state !== 'failed');
  }

  build() {
    if (this.stageVisible()) {
      Stack() {
        if (this.poster.value !== undefined && (!this.animationReady || this.animationFailed)) {
          Image(this.poster.value.pixels).width('100%').height('100%')
            .objectFit(this.letter.heroType === 'lottie' ? ImageFit.Contain : ImageFit.Cover)
            .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        }
        if (this.letter.heroType === 'video') {
          StarwardHomeLetterVideo({ source: this.letter.heroUrl, loop: this.letter.heroLoop, playback: this.playback,
            active: this.active, current: this.current, reducedMotion: this.reducedMotion,
            progressColor: this.letter.template === 'invitation' ? '#E3C27A' : $r('app.color.accent'),
            fullscreen: () => this.fullscreen() })
        } else if (this.letter.heroType === 'lottie' && !this.animationFailed) {
          StarwardLottieView({ source: this.letter.heroUrl, loop: this.letter.heroLoop, current: this.current,
            active: this.active, reducedMotion: this.reducedMotion, frameReady: () => { this.animationReady = true; },
            failed: () => { this.animationFailed = true; } })
        }
      }.id('home-letter-hero').width('100%').aspectRatio(this.letter.heroType === 'video' ? 16 / 10 : 4 / 3)
        .backgroundColor(this.letter.heroType === 'video' ? '#111827' : $r('app.color.home_letter_stage'))
        .border({ width: this.letter.template === 'welcome' ? 1 : 0, color: $r('app.color.accent_border'),
          radius: this.letter.template === 'welcome' ? STARWARD_RADIUS_CONTROL : 0 }).clip(true)
        .margin({ top: this.letter.template === 'welcome' ? 14 : 0, bottom: this.letter.template === 'welcome' ? 10 : 0 })
    }
  }
}
