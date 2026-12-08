import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppEnvironment } from '../../platform/AppEnvironment';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { ManagedQuestionImage } from '../media/ManagedQuestionImage';

/** Paints the authorized question's fixed, noninteractive background. */
@ComponentV2
export struct StarwardQuestBackground {
  @Require @Param source: string;
  @Require @Param ownerKey: string;
  @Require @Param sourceIsCurrent: (owner: string, source: string) => boolean;
  @Require @Param imageCache: QuestionImageCache;
  @Param retryRevision: number = 0;
  @Env(ReadonlyEnvKey.WINDOW_SIZE) windowSize: window.SizeInVP;
  @Local private image: ManagedQuestionImage = new ManagedQuestionImage(undefined, (state, httpStatus, _value, cacheHit) => {
    if (AppEnvironment.endpoint.length > 0 && AppEnvironment.probeTls) {
      hilog.info(0x0000, 'StarwardQuestBackground', '%{public}s', JSON.stringify({ state, httpStatus, cacheHit }));
    }
  });
  @Local private requestedSource: string = '';
  @Local private requestedOwner: string = '';

  aboutToAppear(): void {
    this.image.mount();
    this.load();
  }

  aboutToDisappear(): void { this.image.unmount(); }

  @Monitor('source', 'ownerKey', 'retryRevision')
  inputsChanged(changes: IMonitor): void {
    if (changes.dirty.includes('source') || changes.dirty.includes('ownerKey') || this.image.state === 'failed') {
      this.load();
    }
  }

  private load(): void {
    const owner: string = this.ownerKey;
    const source: string = this.source;
    this.requestedOwner = owner;
    this.requestedSource = source;
    void this.image.load({ source, cache: this.imageCache,
      isCurrent: () => owner.length > 0 && owner === this.ownerKey && source === this.source &&
        this.sourceIsCurrent(owner, source) });
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (this.image.value !== undefined && this.requestedSource === this.source &&
        this.requestedOwner === this.ownerKey) {
        Stack() {
          Image(this.image.value.pixels).id('gameplay-background-image')
            .width('100%').height('100%').objectFit(ImageFit.Cover).draggable(false)
          Column().width('100%').height('100%')
            .linearGradient({ direction: GradientDirection.Bottom,
              colors: [[$r('app.color.quest_image_scrim_start'), 0], [$r('app.color.quest_image_scrim_end'), 1]] })
        }.width('100%').height(this.windowSize.height).renderGroup(true).opacity(0.3)
        Column().width('100%').height(180)
          .linearGradient({ direction: GradientDirection.Bottom,
            colors: [[$r('app.color.canvas'), 0], [$r('app.color.canvas'), 8 / 180],
              [$r('app.color.quest_image_fade_end'), 1]] })
      }
    }.width('100%').height('100%').clip(true)
      .accessibilityLevel('no-hide-descendants').hitTestBehavior(HitTestMode.None)
  }
}
