import { starwardShadow } from '../core/StarwardLighting';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { ManagedQuestionImage, recordQuestionImage } from './ManagedQuestionImage';
import { videoPosterFit } from '../core/StarwardSurfacePolicy';
import { STARWARD_RADIUS_CONTROL } from '../core/StarwardRadii';

/** A playable media surface even when the optional poster has not loaded. */
@ComponentV2
export struct StarwardVideoPoster {
  @Require @Param source: string;
  @Require @Param ownerKey: string;
  @Require @Param ownerIsCurrent: (key: string) => boolean;
  @Require @Param imageCache: QuestionImageCache;
  @Require @Param nodeId: string;
  @Require @Param playLabel: string;
  @Param placeholderLabel: string = '';
  @Param option: boolean = false;
  @Param embedded: boolean = false;
  @Param active: boolean = true;
  @Param playable: boolean = true;
  @Param maxHeight: number = 340;
  @Event play: () => void = () => {};
  @Local private image: ManagedQuestionImage = new ManagedQuestionImage(undefined, (state, status, value, hit) => {
    if (this.active) { recordQuestionImage(this.nodeId, state, status, value, hit); }
  });
  @Local private widthVp: number = 0;

  aboutToAppear(): void {
    this.image.mount();
    this.load();
  }

  aboutToDisappear(): void { this.image.unmount(); }

  @Monitor('source', 'ownerKey', 'active')
  inputsChanged(update: IMonitor): void {
    if (this.image.value === undefined || update.dirty.includes('source') || update.dirty.includes('ownerKey')) {
      this.load();
    }
  }

  private load(): void {
    const owner: string = this.ownerKey;
    const source: string = this.source;
    void this.image.load({ source, cache: this.imageCache, requireActive: true, isActive: () => this.active,
      isCurrent: () => owner === this.ownerKey && source === this.source && this.ownerIsCurrent(owner) });
  }

  private posterHeight(): number {
    if (this.option) { return 129; }
    return this.image.value === undefined ? 180 : Math.min(this.maxHeight,
      Math.max(0, this.widthVp - (this.embedded ? 0 : 2)) * this.image.value.naturalHeightPx / this.image.value.naturalWidthPx);
  }

  private surfaceHeight(): number {
    if (this.option) { return 130; }
    return Math.max(178, this.posterHeight()) + (this.embedded ? 0 : 2);
  }

  @Builder
  badge() {
    Stack() {
      Circle().width(this.option ? 48 : 72).height(this.option ? 48 : 72).fill($r('app.color.accent_faint'))
      Stack() {
        SymbolGlyph($r('sys.symbol.play_fill')).fontSize('16vp').fontColor([$r('app.color.on_accent')])
      }.width(this.option ? 34 : 58).height(this.option ? 34 : 58)
        .backgroundColor($r('app.color.accent')).borderRadius(this.option ? 17 : 29)
        .shadow(starwardShadow(this.getUIContext(), { radiusVp: 18, color: $r('app.color.accent_soft') }))
    }.hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.image.value !== undefined) {
        Image(this.image.value.pixels).id(this.nodeId + '-pixels').width('100%').height(this.posterHeight())
          .objectFit(videoPosterFit(this.option) === 'cover' ? ImageFit.Cover : ImageFit.Contain)
          .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        this.badge()
      } else {
        Column({ space: 4 }) {
          this.badge()
          Text(this.placeholderLabel || (this.option ? '播放影像' : '影像记录')).id(this.nodeId + '-placeholder')
            .fontSize(16).fontColor(this.option ? $r('app.color.accent_text') : $r('app.color.muted'))
        }.hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
      }
      Button({ type: ButtonType.Normal }) {
        Column() {}.width('100%').height(this.surfaceHeight()).accessibilityLevel('no')
      }.id(this.nodeId + '-open').width('100%').height(this.surfaceHeight()).padding(0).borderRadius(0)
        .backgroundColor(Color.Transparent).enabled(this.active && this.playable)
        .accessibilityText(this.playLabel).onClick(() => {
          if (this.active && this.playable && this.ownerIsCurrent(this.ownerKey)) { this.play(); }
        })
    }.id(this.nodeId + '-frame').width('100%').height(this.surfaceHeight())
      .backgroundColor(this.embedded ? Color.Transparent : $r('app.color.media_surface'))
      .radialGradient({ center: ['50%', '50%'], radius: this.widthVp * 0.35,
        colors: [[$r('app.color.accent_faint'), 0], [Color.Transparent, 1]] })
      .border({ width: this.embedded ? 0 : this.option ? { top: 1 } : 1,
        color: $r('app.color.border_strong'), radius: this.option || this.embedded ? 0 : STARWARD_RADIUS_CONTROL })
      .clip(!this.embedded)
      .onAreaChange((_previous: Area, current: Area) => {
        const width: number = Number(current.width);
        if (Number.isFinite(width) && width > 2 && width !== this.widthVp) { this.widthVp = width; }
      })
  }
}
