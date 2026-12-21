import { StarwardImageOrigins } from './StarwardImageOrigins';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { ManagedQuestionImage, recordQuestionImage } from './ManagedQuestionImage';
import { STARWARD_PAGE_TRANSITION_MS, starwardPageReveal } from '../core/StarwardMotion';
import { STARWARD_RADIUS_CONTROL, STARWARD_RADIUS_ROUND } from '../core/StarwardRadii';
import { SecondaryAction } from '../primitives/SecondaryAction';

@ComponentV2
struct QuestionImageCell {
  @Require @Param origins: StarwardImageOrigins;
  @Require @Param ordinal: number;
  @Require @Param source: string;
  @Require @Param ownerKey: string;
  @Require @Param ownerIsCurrent: (key: string) => boolean;
  @Require @Param imageCache: QuestionImageCache;
  @Param active: boolean = true;
  @Param cellWidth: number = 0;
  @Param maxHeight: number = 340;
  @Param imageId: string = '';
  @Param imageLabel: string = '题图';
  @Param previewHint: string = '';
  @Param reducedMotion: boolean = true;
  @Param reserveLoadingSpace: boolean = false;
  @Event opened: () => void = () => {};
  @Local private image: ManagedQuestionImage = new ManagedQuestionImage(undefined, (state, status, value, hit) => {
    if (this.active) { recordQuestionImage(this.imageId, state, status, value, hit); }
  });

  aboutToAppear(): void {
    this.image.mount();
    this.load();
  }

  @Monitor('source', 'ownerKey', 'active')
  sourceChanged(changes: IMonitor): void {
    if (this.image.value === undefined || changes.dirty.includes('source') || changes.dirty.includes('ownerKey')) {
      this.load();
    }
  }

  aboutToDisappear(): void {
    this.origins.update(this.ordinal, 0);
    this.image.unmount();
  }

  private load(): void {
    const owner: string = this.ownerKey;
    const source: string = this.source;
    void this.image.load({ source, cache: this.imageCache, requireActive: true, isActive: () => this.active,
      isCurrent: () => owner === this.ownerKey && source === this.source && this.ownerIsCurrent(owner) });
  }

  @Computed
  get revealLoadedImage(): boolean { return this.reserveLoadingSpace && this.image.loadedFromNetwork; }

  private imageScale(): number {
    return this.image.value === undefined ? 0 : Math.max(0, Math.min(1,
      (this.cellWidth - 2) / this.image.value.naturalWidthPx, (this.maxHeight - 2) / this.image.value.naturalHeightPx));
  }

  private frameWidth(): number { return (this.image.value?.naturalWidthPx || 0) * this.imageScale() + 2; }
  private frameHeight(): number { return (this.image.value?.naturalHeightPx || 0) * this.imageScale() + 2; }

  private slotHeight(): number | undefined {
    // The source does not carry dimensions before decode. Keep the same estimate while sliding and loading.
    if (!this.reserveLoadingSpace || this.image.state === 'failed') { return undefined; }
    const height: number = this.image.value === undefined ? Math.min(this.maxHeight, this.cellWidth * 9 / 16) :
      this.frameHeight();
    return Math.max(44, height);
  }

  @Builder
  private loadingIndicator() {
    LoadingProgress().id(this.imageId + '-loading').width(24).height(24)
      .color($r('app.color.accent')).enableLoading(!this.reducedMotion).accessibilityText('正在载入题图')
  }

  build() {
    Stack({ alignContent: this.reserveLoadingSpace ? Alignment.Top : Alignment.Center }) {
      if (this.image.value !== undefined && this.image.state === 'ready') {
        Button({ type: ButtonType.Normal }) {
          Stack({ alignContent: this.previewHint.length > 0 ? Alignment.BottomEnd : Alignment.Center }) {
            // follow 转场会临时移走原图。复用同一 PixelMap，保持磨砂层下方的取样连续。
            if (this.origins.transitionId(this.ordinal)) {
              Image(this.image.value.pixels).width(this.frameWidth() - 2).height(this.frameHeight() - 2)
                .objectFit(ImageFit.Contain).borderRadius(STARWARD_RADIUS_CONTROL - 1).clip(true)
                .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
                .transition(TransitionEffect.IDENTITY)
            }
            Image(this.image.value.pixels).id(this.imageId + '-pixels')
              .width(this.frameWidth() - 2).height(this.frameHeight() - 2).objectFit(ImageFit.Contain)
              .draggable(false).accessibilityText(this.imageLabel)
              .borderRadius(STARWARD_RADIUS_CONTROL - 1).clip(true)
              .geometryTransition(this.reducedMotion ? '' : this.origins.transitionId(this.ordinal), { follow: true })
              .transition(this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.OPACITY)
            if (this.previewHint.length > 0) {
              Text(this.previewHint).fontSize(11).fontColor(Color.White).maxLines(1)
                .padding({ left: 8, right: 8, top: 3, bottom: 3 }).margin({ right: 9, bottom: 9 })
                .backgroundColor('#B009101D').borderRadius(STARWARD_RADIUS_ROUND)
                .accessibilityLevel('no').hitTestBehavior(HitTestMode.None)
            }
          }.id(this.imageId + '-frame').width(this.frameWidth()).height(this.frameHeight())
            .onVisibleAreaChange([0], (_visible: boolean, ratio: number) => this.origins.update(this.ordinal, ratio))
            .border({ width: 1, color: $r('app.color.border_strong'), radius: STARWARD_RADIUS_CONTROL }).clip(true)
        }.id(this.imageId + '-open').padding(0).borderRadius(STARWARD_RADIUS_CONTROL).backgroundColor(Color.Transparent)
          .width(Math.max(44, this.frameWidth())).height(Math.max(44, this.frameHeight()))
          .transition(starwardPageReveal(this.reducedMotion || !this.revealLoadedImage))
          .focusable(this.active).accessibilityText(`打开${this.imageLabel}`).onClick(() => {
            if (this.active && this.image.state === 'ready' && this.image.value !== undefined && this.ownerIsCurrent(this.ownerKey)) {
              this.origins.update(this.ordinal, 1);
              this.opened();
            }
          })
      } else if (this.active && this.image.state === 'failed') {
        Column({ space: 4 }) {
          Text('图片加载失败').id(this.imageId + '-error').fontSize(13).lineHeight('22.1fp')
            .fontColor($r('app.color.muted'))
          SecondaryAction({ label: '重新加载', nodeId: this.imageId + '-retry', minWidth: 88, fontSize: 13,
            reducedMotion: this.reducedMotion, action: () => { if (this.active && this.image.state === 'failed') { this.load(); } } })
        }.width('100%').alignItems(HorizontalAlign.Start)
      } else if (this.reserveLoadingSpace) {
        Column() {
          if (this.active && this.image.state === 'loading') { this.loadingIndicator(); }
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
          .backgroundColor($r('app.color.media_surface')).borderRadius(STARWARD_RADIUS_CONTROL)
          .transition(this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.asymmetric(
            TransitionEffect.IDENTITY,
            TransitionEffect.opacity(0).animation({ duration: STARWARD_PAGE_TRANSITION_MS, curve: Curve.EaseOut })))
          .hitTestBehavior(HitTestMode.None)
      } else if (this.active && this.image.state === 'loading') {
        this.loadingIndicator()
      }
    }.width(this.cellWidth).height(this.slotHeight())
      .animation({ duration: this.reducedMotion || !this.revealLoadedImage ? 0 : STARWARD_PAGE_TRANSITION_MS,
        curve: Curve.EaseOut })
      .id(this.imageId).constraintSize({ minHeight: this.active ? 44 : 0 }).clip(this.reserveLoadingSpace)
  }
}

/** Native image layout and ready-image triggers, matching the Web natural-size gallery. */
@ComponentV2
export struct StarwardQuestionImages {
  @Require @Param sources: string[];
  @Require @Param ownerKey: string;
  @Require @Param ownerIsCurrent: (key: string) => boolean;
  @Require @Param imageCache: QuestionImageCache;
  @Param active: boolean = true;
  @Param availableWidth: number = 0;
  @Param groupId: string = 'question-images';
  @Param imageLabel: string = '题图';
  @Param previewHint: string = '';
  @Param maxHeight: number = 340;
  @Param reducedMotion: boolean = true;
  @Param reserveLoadingSpace: boolean = false;
  @Param origins: StarwardImageOrigins = new StarwardImageOrigins();
  @Param firstOrdinal: number = 0;
  @Event opened: (index: number, origins: StarwardImageOrigins) => void = () => {};
  @Local private contentWidth: number = 0;

  private layoutWidth(): number { return this.availableWidth > 2 ? this.availableWidth : this.contentWidth; }

  private columns(): number {
    return Math.min(this.sources.length, Math.max(1, Math.floor((this.layoutWidth() + 10) / 160)));
  }

  private cellWidth(): number {
    return this.columns() > 0 ? (this.layoutWidth() - (this.columns() - 1) * 10) / this.columns() : 0;
  }

  private rows(): number[] {
    const rows: number[] = [];
    for (let start: number = 0; start < this.sources.length; start += Math.max(1, this.columns())) { rows.push(start); }
    return rows;
  }

  private rowSources(start: number): string[] { return this.sources.slice(start, start + this.columns()); }

  build() {
    Column({ space: 10 }) {
      if (this.layoutWidth() > 2) {
        ForEach(this.rows(), (start: number) => {
          Row({ space: 10 }) {
            ForEach(this.rowSources(start), (source: string, index: number) => {
              QuestionImageCell({ source: source, ownerKey: this.ownerKey, ownerIsCurrent: this.ownerIsCurrent,
                imageCache: this.imageCache, active: this.active,
                origins: this.origins, ordinal: this.firstOrdinal + start + index,
                cellWidth: this.cellWidth(), maxHeight: this.maxHeight, imageId: `${this.groupId}-${start + index}`,
                imageLabel: `${this.imageLabel} ${start + index + 1}，共 ${this.sources.length} 张`,
                previewHint: this.previewHint,
                reducedMotion: this.reducedMotion, reserveLoadingSpace: this.reserveLoadingSpace,
                opened: () => this.opened(start + index, this.origins) })
            }, (source: string, index: number) => `${this.ownerKey}:${index}:${source}`)
          }.width('100%').alignItems(VerticalAlign.Top)
        }, (start: number) => `${this.columns()}:${start}`)
      }
    }.id(this.groupId).width('100%').alignItems(HorizontalAlign.Start)
      .constraintSize({ minHeight: this.active && this.layoutWidth() <= 2 ? 24 : 0 })
      .onAreaChange((_previous: Area, current: Area) => {
        const width: number = Number(current.width);
        if (Number.isFinite(width) && width > 0 && width !== this.contentWidth) { this.contentWidth = width; }
      })
  }
}
