import { curves, UIUtils } from '@kit.ArkUI';
import { QuestionImageCache } from '../../../platform/media/QuestionImageCache';
import { QuestionImageLoader, QuestionImageResult } from '../../../platform/media/QuestionImageLoader';
import { starwardShadow } from '../../../ui/core/StarwardLighting';

export const LETTER_OPEN_ID = 'narrative-letter-open';
export const LETTER_TITLE_ID = 'narrative-letter-title';
export const LETTER_CONTROLS_ID = 'narrative-letter-controls';
export const LETTER_PAGE_COUNT_ID = 'narrative-letter-page-count';
export const LETTER_AUDIO_ID = 'narrative-letter-audio';

@ComponentV2
export struct NarrativeLetterCurl {
  @Require @Param paper: string;
  @Require @Param horizontal: boolean;
  @Require @Param turnSign: number;
  @Require @Param sheetWidth: number;
  @Require @Param sheetHeight: number;
  @Local private curlOffset: number = 2.84;
  @Local private angle: number = 8;
  @Local private extent: number = 0.12;
  @Local private alpha: number = 0;

  private setFrame(offset: number, angle: number, extent: number, alpha: number): void {
    this.curlOffset = offset;
    this.angle = angle;
    this.extent = extent;
    this.alpha = alpha;
  }

  private play(): void {
    const curve = curves.cubicBezierCurve(0.18, 0.72, 0.2, 1);
    this.getUIContext().keyframeAnimateTo({ iterations: 1 }, [
      { duration: 129, curve: curve, event: () => UIUtils.applySync(() => this.setFrame(2.70, 24, 0.34, 0.62)) },
      { duration: 349, curve: curve, event: () => UIUtils.applySync(() => this.setFrame(1.08, 54, 0.96, 1)) },
      { duration: 258, curve: curve, event: () => UIUtils.applySync(() => this.setFrame(-0.34, 32, 0.56, 0.86)) },
      { duration: 184, curve: curve, event: () => UIUtils.applySync(() => this.setFrame(-1, 5, 0.10, 0)) },
    ]);
  }

  private travel(): number {
    return 0.26 * (this.horizontal ? this.sheetWidth : this.sheetHeight) *
      (this.turnSign > 0 ? this.curlOffset : 2 - this.curlOffset);
  }

  build() {
    Column()
      .id('narrative-letter-page-curl')
      .width(this.horizontal ? this.sheetWidth * 0.26 : this.sheetWidth)
      .height(this.horizontal ? this.sheetHeight : this.sheetHeight * 0.26)
      .position({ x: 0, y: 0 }).backgroundColor(this.paper)
      .borderRadius(this.horizontal ? 10 : 16)
      .linearGradient({
        direction: this.horizontal ?
          (this.turnSign > 0 ? GradientDirection.Right : GradientDirection.Left) :
          (this.turnSign > 0 ? GradientDirection.Bottom : GradientDirection.Top),
        colors: [['#61000000', 0], ['#38FFFFFF', 0.18], [Color.Transparent, 0.44],
          ['#52000000', 0.7], ['#6BFFFFFF', 0.88], [Color.Transparent, 1]]
      })
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: 12, color: '#38160F08',
        offsetXVp: this.horizontal ? -8 * this.turnSign : 0, offsetYVp: this.horizontal ? 0 : -8 * this.turnSign }))
      .rotate({ x: this.horizontal ? 0 : 1, y: this.horizontal ? 1 : 0, perspective: 900,
        angle: this.angle * this.turnSign * (this.horizontal ? -1 : 1) })
      .scale({ x: this.horizontal ? this.extent : 1, y: this.horizontal ? 1 : this.extent })
      .translate({ x: this.horizontal ? this.travel() : 0, y: this.horizontal ? 0 : this.travel() })
      .opacity(this.alpha).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      .onAppear(() => this.play())
  }
}

@ComponentV2
export struct NarrativeLetterControl {
  @Require @Param controlId: string;
  @Require @Param label: string;
  @Param available: boolean = true;
  @Param strokeTint: string = '#746746';
  @Param isReturn: boolean = false;
  @Event action: () => void = () => {};

  build() {
    Button(this.label, { type: ButtonType.Normal }).id(this.controlId).constraintSize({ minHeight: 44 })
      .padding({ left: this.isReturn ? 14 : 16, right: this.isReturn ? 14 : 16 })
      .borderRadius(0).backgroundColor(this.isReturn ? '#D111120F' : Color.Transparent)
      .fontSize(16).fontColor(this.isReturn ? '#B7B5AC' : '#DED9CE')
      .border({ width: 1, color: this.isReturn ? '#3E4039' : this.strokeTint })
      .enabled(this.available).opacity(this.available ? 1 : 0.46).onClick(() => this.action())
  }
}

@ComponentV2
export struct NarrativeMusicPulse {
  @Param diameter: number = 48;
  @Param tint: ResourceColor = '#146AA294';
  @Local private expanded: boolean = false;

  build() {
    Circle().width(this.diameter).height(this.diameter).fill(this.tint)
      .scale({ x: this.expanded ? 1.375 : 1, y: this.expanded ? 1.375 : 1 })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      .onAppear(() => {
        this.getUIContext().animateTo({ duration: 900, iterations: -1, playMode: PlayMode.Alternate,
          curve: curves.cubicBezierCurve(0.2, 0.68, 0.22, 1) }, () =>
          UIUtils.applySync(() => { this.expanded = true; }));
      })
  }
}

/** 信纸图片共用当前路由的缓存。 */
@ComponentV2
export struct NarrativeLetterImage {
  @Require @Param source: string;
  @Require @Param ownerKey: string;
  @Require @Param imageCache: QuestionImageCache;
  @Param reducedMotion: boolean = true;
  @Param imageOpacity: number = 1;
  @Param atmosphere: boolean = false;
  @Event failed: (source: string) => void = () => {};
  @Local private image: QuestionImageResult | undefined = undefined;
  private loadedSource: string = '';
  private loadedOwner: string = '';
  private mounted: boolean = false;
  private revision: number = 0;
  private readonly loader = new QuestionImageLoader();

  aboutToAppear(): void {
    this.mounted = true;
    this.load();
  }

  aboutToDisappear(): void {
    this.mounted = false;
    this.reset();
  }

  @Monitor('source', 'ownerKey')
  inputsChanged(): void { this.load(); }

  private replace(image: QuestionImageResult | undefined, owner: string, source: string): void {
    const previous: QuestionImageResult | undefined = this.image;
    this.image = image;
    this.loadedOwner = owner;
    this.loadedSource = source;
    previous?.release();
  }

  private reset(): void {
    this.revision++;
    this.loader.cancel();
    this.replace(undefined, '', '');
  }

  private async load(): Promise<void> {
    const owner: string = this.ownerKey;
    const source: string = this.source;
    if (!this.mounted || owner.length === 0 || source.length === 0) { this.reset(); return; }
    if (owner !== this.loadedOwner) { this.replace(undefined, owner, ''); }
    const revision: number = ++this.revision;
    this.loader.cancel();
    if (source === this.loadedSource) { return; }
    const cached: QuestionImageResult | undefined = this.imageCache.acquire(source);
    if (cached !== undefined) {
      this.replace(cached, owner, source);
      return;
    }
    const cacheRevision: number = this.imageCache.version();
    try {
      const image: QuestionImageResult = await this.loader.load(source);
      if (!this.mounted || this.revision !== revision || owner !== this.ownerKey || source !== this.source) {
        await image.release();
        return;
      }
      this.imageCache.remember(source, image, cacheRevision);
      this.replace(image, owner, source);
    } catch {
      if (this.mounted && revision === this.revision && owner === this.ownerKey && source === this.source) {
        this.failed(source);
      }
    }
  }

  build() {
    Stack() {
      if (this.image !== undefined && this.loadedOwner === this.ownerKey && this.ownerKey.length > 0) {
        Image(this.image.pixels).width('100%').height('100%')
          .objectFit(ImageFit.Cover).draggable(false).opacity(this.imageOpacity)
          .blur(this.atmosphere ? 8 : 0)
          .scale({ x: this.atmosphere ? 1.05 : 1, y: this.atmosphere ? 1.05 : 1 })
          .transition(this.reducedMotion ? TransitionEffect.IDENTITY :
            TransitionEffect.opacity(0).animation({ duration: 600, curve: Curve.EaseOut }))
      }
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}
