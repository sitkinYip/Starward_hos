import { UIUtils, window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppEnvironment } from '../../platform/AppEnvironment';
import { QuestionImageResult } from '../../platform/media/QuestionImageLoader';
import { saveQuestionImage } from '../../platform/media/QuestionImageSaver';
import { StarwardFeedback } from '../core/StarwardFeedback';
import { safeBottomInset, safeLeftInset, safeRightInset, safeTopInset } from '../core/SafeAreaInsets';
import { StarwardAnalyzedImage, viewerImageBorder } from './StarwardAnalyzedImage';
import { imageCoverCurve, ImageOriginFrame, IMAGE_CLOSE_MS, IMAGE_HANDOFF_MS } from './StarwardImageOrigins';
import { starwardPress, starwardShadow } from '../core/StarwardLighting';
import { mediaControlTransition, StarwardMediaChrome, StarwardMediaFeedback, StarwardMediaIsland } from './StarwardMediaStage';
import { imageAtRest, imageFrameFactor, imageFrameRadius, imagePanOffset, imageShadowOpacity, ImageViewport,
  imageZoom, imageZoomOffset, imageControlsWidth, imageIslandWidth, MEDIA_HINT_GAP, MEDIA_HINT_HEIGHT,
  MEDIA_ISLAND_HEIGHT } from './StarwardMediaLayout';
import { StarwardImageViewerState, StarwardViewerImage } from './StarwardImageViewerState';
import { STARWARD_PAGE_TRANSITION_MS } from '../core/StarwardMotion';

// 透明舞台保留稳定的手势坐标系，圆角画框只跟随图片。
@ComponentV2
export struct StarwardImageForeground {
  @Env(ReadonlyEnvKey.WINDOW_SIZE) windowSize: window.SizeInVP;
  @Env(ReadonlyEnvKey.WINDOW_AVOID_AREA) avoidArea: window.UIEnvWindowAvoidAreaInfoVP;
  @Require @Param model: StarwardImageViewerState;
  @Param reducedMotion: boolean = true;
  @Param active: boolean = false;
  @Param expanded: boolean = true;
  @Local private positioned: boolean = false;
  private readonly swiper: SwiperController = new SwiperController();
  private readonly contacts: Set<number> = new Set<number>();
  private multiTouch: boolean = false;
  private panActive: boolean = false;
  private panX: number = 0;
  private panY: number = 0;
  @Local private pinching: boolean = false;
  @Local private zooming: boolean = false;
  private zoomAnimationId: number = 0;
  @Local private selecting: boolean = false;
  private selectionEnded: number = 0;
  private suppressTap: boolean = false;
  private downTime: number = 0;
  private pinchScale: number = 1;
  private centerX: number = 0;
  private centerY: number = 0;
  private mounted: boolean = false;
  private sessionId: number = 0;

  aboutToAppear(): void {
    this.sessionId = this.model.sessionId;
    this.positioned = this.model.index === 0;
    this.mounted = true;
  }

  aboutToDisappear(): void { this.mounted = false; this.zoomAnimationId++; this.contacts.clear(); }

  private interactive(): boolean { return this.mounted && this.sessionId === this.model.sessionId && this.model.active(); }

  @Monitor('model.index')
  imageChanged(): void {
    this.zoomAnimationId++;
    this.zooming = false;
    this.endImageGesture();
    this.selecting = false;
  }

  @Computed
  private get viewport(): ImageViewport {
    return new ImageViewport(this.windowSize.width, this.windowSize.height, safeTopInset(this.avoidArea),
      safeBottomInset(this.avoidArea), safeLeftInset(this.avoidArea), safeRightInset(this.avoidArea));
  }

  private imageFit(value: QuestionImageResult): number {
    return this.viewport.fit(value.naturalWidthPx, value.naturalHeightPx);
  }
  private imageWidth(value: QuestionImageResult): number { return value.naturalWidthPx * this.imageFit(value); }
  private imageHeight(value: QuestionImageResult): number { return value.naturalHeightPx * this.imageFit(value); }

  private restPosition(value: QuestionImageResult): Position {
    return { x: this.viewport.restX - this.imageWidth(value) / 2, y: this.viewport.restY - this.imageHeight(value) / 2 };
  }

  private atRest(): boolean {
    return imageAtRest(this.model.zoom, this.pinching, this.zooming);
  }

  private pose(zoom: number, x: number, y: number): void {
    if (!this.interactive()) { return; }
    const value = this.model.images[this.model.index]?.value;
    if (value === undefined) { return; }
    const scale = imageZoom(zoom);
    if (scale === 1) { this.model.reset(); return; }
    const view = this.viewport;
    this.model.zoom = scale;
    this.model.x = imagePanOffset(this.imageWidth(value), view.width, view.restX, scale, x);
    this.model.y = imagePanOffset(this.imageHeight(value), view.height, view.restY, scale, y);
  }

  private endImageGesture(): void {
    this.panActive = false;
    this.pinching = false;
  }

  private animateZoom(zoom: number, x: number, y: number): void {
    if (!this.interactive() || this.pinching || zoom === this.model.zoom) { return; }
    this.panActive = false;
    const id = ++this.zoomAnimationId;
    this.zooming = this.active && !this.reducedMotion;
    if (!this.zooming) {
      this.pose(zoom, x, y);
      return;
    }
    this.getUIContext().animateTo({
      duration: STARWARD_PAGE_TRANSITION_MS, curve: Curve.EaseOut,
      onFinish: () => {
        // 目标倍率先于动画落定，旧回调不能提前开启新一轮复位中的识图和滑页。
        if (this.mounted && id === this.zoomAnimationId) { this.zooming = false; }
      }
    }, () => UIUtils.applySync(() => this.pose(zoom, x, y)));
  }

  private singleTap(): void {
    if (this.interactive() && !this.multiTouch && !this.suppressTap && !this.selecting && !this.pinching) {
      this.model.tapCanvas(this.sessionId);
    }
  }

  private doubleTap(event: GestureEvent): void {
    const value: QuestionImageResult | undefined = this.model.images[this.model.index]?.value;
    if (!this.interactive() || this.pinching || this.suppressTap || this.selecting || value === undefined) { return; }
    if (this.model.zoom > 1) { this.animateZoom(1, 0, 0); return; }
    const finger: FingerInfo | undefined = event.fingerInfos?.[0] ?? event.fingerList[0];
    const x = (event.tapLocation?.x ?? finger?.localX ?? this.viewport.restX) - this.viewport.restX;
    const y = (event.tapLocation?.y ?? finger?.localY ?? this.viewport.restY) - this.viewport.restY;
    this.animateZoom(2, imageZoomOffset(0, x, x, 2), imageZoomOffset(0, y, y, 2));
  }

  private touch(event: TouchEvent): void {
    // 捏合的最后一指抬起前禁止翻页；选区取消的同一次触摸不能关闭预览。
    if (!this.interactive()) { return; }
    if (event.type === TouchType.Down) {
      if (this.contacts.size === 0) {
        this.multiTouch = false;
        // 系统选区可在触摸分发之前清空，吞掉同一帧内用于取消的点击。
        this.suppressTap = this.selecting || Date.now() - this.selectionEnded < 80;
        this.downTime = Date.now();
      }
      event.changedTouches.forEach((point: TouchObject) => this.contacts.add(point.id));
    }
    if (event.touches.length > 1 || this.contacts.size > 1) { this.multiTouch = true; }
    if (event.type === TouchType.Cancel) {
      this.contacts.clear();
      this.multiTouch = true;
      this.endImageGesture();
    }
    if (event.type === TouchType.Up) {
      if (Date.now() - this.downTime >= 400) { this.suppressTap = true; }
      event.changedTouches.forEach((point: TouchObject) => this.contacts.delete(point.id));
    }
  }

  private pagingEnabled(): boolean {
    return this.interactive() && this.model.images.length > 1 && this.atRest() && !this.multiTouch && !this.selecting;
  }

  private judgeGesture(event: BaseGestureEvent, recognizer: GestureRecognizer): GestureJudgeResult {
    if (recognizer.getType() !== GestureControl.GestureType.PAN_GESTURE) { return GestureJudgeResult.CONTINUE; }
    const allowed: boolean = recognizer.isBuiltIn() ?
      this.pagingEnabled() && (event.fingerInfos?.length ?? 1) === 1 :
      this.interactive() && !this.multiTouch && this.model.zoom > 1;
    return allowed ? GestureJudgeResult.CONTINUE : GestureJudgeResult.REJECT;
  }

  private step(direction: number): void {
    const index: number = this.model.index + direction;
    if (this.interactive() && index >= 0 && index < this.model.images.length) {
      this.swiper.changeIndex(index, !this.reducedMotion);
    }
  }

  private pinchStart(event: GestureEvent): void {
    if (!this.interactive() || this.selecting || this.model.images[this.model.index]?.value === undefined) { return; }
    this.multiTouch = true;
    this.panActive = false;
    this.pinching = true;
    this.pinchScale = 1;
    this.centerX = event.pinchCenterX - this.viewport.restX;
    this.centerY = event.pinchCenterY - this.viewport.restY;
    this.pinchUpdate(event);
  }

  private pinchUpdate(event: GestureEvent): void {
    if (!this.pinching || !this.interactive() || !Number.isFinite(event.scale) || event.scale <= 0 ||
      !Number.isFinite(event.pinchCenterX) || !Number.isFinite(event.pinchCenterY)) { return; }
    const x = event.pinchCenterX - this.viewport.restX;
    const y = event.pinchCenterY - this.viewport.restY;
    const zoom = imageZoom(this.model.zoom * event.scale / this.pinchScale);
    const ratio = zoom / this.model.zoom;
    this.pose(zoom, imageZoomOffset(this.model.x, this.centerX, x, ratio),
      imageZoomOffset(this.model.y, this.centerY, y, ratio));
    this.pinchScale = event.scale;
    this.centerX = x;
    this.centerY = y;
  }

  private panStart(event: GestureEvent): void {
    if (!this.interactive() || this.multiTouch || this.model.zoom === 1) { return; }
    this.panActive = true;
    this.panX = this.model.x;
    this.panY = this.model.y;
    this.panUpdate(event);
  }

  private panUpdate(event: GestureEvent): void {
    if (this.panActive && !this.multiTouch && this.interactive() && this.model.zoom > 1) {
      this.pose(this.model.zoom, this.panX + event.offsetX, this.panY + event.offsetY);
    }
  }

  @Builder
  pictureFrame(value: QuestionImageResult, index: number) {
    Stack() {
      Column() {}.width('100%').height('100%')
        .borderRadius(this.frameRadius(value))
        .shadow(starwardShadow(this.getUIContext(), { radiusVp: 22, offsetYVp: 8, color: $r('app.color.shadow_strong') }))
        .opacity(index === this.model.index ? imageShadowOpacity(this.model.zoom) : 1)
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      StarwardAnalyzedImage({ value: value, ordinal: index, current: index === this.model.index,
        frameRadius: this.frameRadius(value),
        frameFactor: index === this.model.index ?
          imageFrameFactor(this.imageWidth(value), this.imageHeight(value), this.viewport, this.model.zoom) : 1,
        eligible: this.active && index === this.model.index && this.interactive() && this.atRest() && !this.sharing(),
        selection: (active: boolean) => {
          if (index === this.model.index && this.interactive()) {
            if (this.selecting && !active) { this.selectionEnded = Date.now(); }
            this.selecting = active;
            if (active) { this.suppressTap = true; }
          }
        } })
    }.width(this.imageWidth(value)).height(this.imageHeight(value))
      .position(this.restPosition(value))
      .scale({ x: index === this.model.index ? this.model.zoom : 1,
        y: index === this.model.index ? this.model.zoom : 1 })
      .translate({ x: index === this.model.index ? this.model.x : 0, y: index === this.model.index ? this.model.y : 0 })
  }

  @Builder
  slide(image: StarwardViewerImage, index: number) {
    Stack() {
      if (image.value !== undefined) {
        this.pictureFrame(image.value, index)
      } else if (index === this.model.index && (image.loadState === 'loading' || image.loadState === 'failed')) {
        StarwardMediaFeedback({ prefix: 'image-viewer', failed: image.loadState === 'failed',
          reducedMotion: this.reducedMotion, retry: () => this.model.retry(this.sessionId) })
      }
    }.width('100%').height('100%')
      .accessibilityLevel(index === this.model.index ? 'auto' : 'no-hide-descendants')
  }

  private frameRadius(value: QuestionImageResult): number {
    return imageFrameRadius(this.imageWidth(value), this.imageHeight(value));
  }

  private returnMotion(): AnimateParam | undefined {
    return !this.model.closing || this.expanded || this.reducedMotion ? undefined : { duration: IMAGE_CLOSE_MS, curve: imageCoverCurve(false) };
  }

  // 共享图在开合两端都是同一节点。显式动画同时插值窗口坐标、画框、圆角和阴影。
  @Builder
  sharedImage(value: QuestionImageResult, source: ImageOriginFrame) {
    Stack() {
      Column() {}.width('100%').height('100%')
        .borderRadius(this.expanded ? this.frameRadius(value) : source.radius)
        .shadow(starwardShadow(this.getUIContext(), { radiusVp: 22, offsetYVp: 8, color: $r('app.color.shadow_strong') }))
        .opacity(this.expanded ? 1 : 0)
        .animation(this.returnMotion()).hitTestBehavior(HitTestMode.None)
      Image(value.pixels).width('100%').height('100%').objectFit(ImageFit.Cover)
        .border(viewerImageBorder(this.expanded ? this.frameRadius(value) : source.radius)).clip(true)
        .animation(this.returnMotion()).draggable(false).hitTestBehavior(HitTestMode.None)
    }.width(this.expanded ? this.imageWidth(value) : source.width)
      .height(this.expanded ? this.imageHeight(value) : source.height)
      .position(this.expanded ? this.restPosition(value) : { x: source.left, y: source.top })
      .animation(this.returnMotion())
      .opacity(this.sharing() && (!this.model.closing || this.expanded) ? 1 : 0)
      .animation(!this.model.closing || this.expanded || this.reducedMotion ? undefined :
        { delay: IMAGE_HANDOFF_MS, duration: IMAGE_CLOSE_MS - IMAGE_HANDOFF_MS, curve: Curve.EaseInOut })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
      .transition(TransitionEffect.IDENTITY)
  }

  private sharing(): boolean {
    return !this.reducedMotion && this.model.sharedFrame !== undefined && !!this.model.transitionId(this.model.index);
  }

  @Builder
  stage() {
    Stack() {
      Swiper(this.swiper) {
        ForEach(this.model.images, (image: StarwardViewerImage, index: number) => {
          this.slide(image, index)
        }, (_image: StarwardViewerImage, index: number) => index.toString())
      }.id('image-viewer-swiper').width('100%').height('100%')
        .opacity(this.positioned && !this.sharing() ? 1 : 0)
        .transition(this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.OPACITY)
        .loop(false).indicator(false).cachedCount(1).clip(false).itemSpace(32)
        .effectMode(this.reducedMotion ? EdgeEffect.None : EdgeEffect.Spring)
        .duration(this.reducedMotion ? 0 : STARWARD_PAGE_TRANSITION_MS).curve(Curve.EaseOut)
        .disableSwipe(!this.interactive() || this.model.images.length < 2 || !this.atRest() || this.selecting)
        .onContentWillScroll(() => this.pagingEnabled())
        .onChange((index: number) => {
          if (this.positioned) { this.model.select(index, this.sessionId); }
        })
        .onTouch((event: TouchEvent) => this.touch(event))
        .onGestureRecognizerJudgeBegin((event: BaseGestureEvent, recognizer: GestureRecognizer) =>
          this.judgeGesture(event, recognizer), true)
        .parallelGesture(GestureGroup(GestureMode.Parallel,
          GestureGroup(GestureMode.Exclusive,
            TapGesture({ count: 2, fingers: 1, isFingerCountLimited: true, distanceThreshold: 8 })
              .onAction((event: GestureEvent) => this.doubleTap(event)),
            TapGesture({ count: 1, fingers: 1, isFingerCountLimited: true, distanceThreshold: 8 })
              .onAction(() => this.singleTap())),
          PinchGesture({ fingers: 2, distance: 1, isFingerCountLimited: true })
            .onActionStart((event: GestureEvent) => this.pinchStart(event))
            .onActionUpdate((event: GestureEvent) => this.pinchUpdate(event))
            .onActionEnd(() => this.endImageGesture())
            .onActionCancel(() => this.endImageGesture()),
          PanGesture({ fingers: 1, direction: PanDirection.All, distance: 1, isFingerCountLimited: true })
            .allowedTypes([SourceTool.Finger])
            .onActionStart((event: GestureEvent) => this.panStart(event))
            .onActionUpdate((event: GestureEvent) => this.panUpdate(event))
            .onActionEnd((event: GestureEvent) => { this.panUpdate(event); this.panActive = false; })
            .onActionCancel(() => { this.panActive = false; })
        ))
        .onAreaChange((_previous: Area, current: Area) => {
          const width: number = Number(current.width);
          const height: number = Number(current.height);
          if (!this.positioned && width > 0 && height > 0 && this.interactive()) {
            // 只定位一次，避免刷新时重置正在滑动的页面。
            this.swiper.changeIndex(this.model.index, false);
            this.positioned = true;
          }
          this.pose(this.model.zoom, this.model.x, this.model.y);
        })
      if (this.model.sharedFrame !== undefined && this.model.images[this.model.index]?.value !== undefined) {
        // Builder 按值接收像素和位置，翻页后按图序更换共享节点，避免复用上一图。
        ForEach([this.model.index], (index: number) => {
          this.sharedImage(this.model.images[index].value!, this.model.sharedFrame!)
        }, (index: number) => index.toString())
      }
    }.id('image-viewer-stage').width('100%').height('100%')
      .accessibilityDescription(`缩放${Math.round(this.model.zoom * 100)}%；水平偏移${this.model.x.toFixed(1)}vp；垂直偏移${this.model.y.toFixed(1)}vp`)
      .hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
  }

  @Builder
  pageButton(previous: boolean) {
    Button({ type: ButtonType.Circle }) {
      Image(previous ? $r('app.media.icon_arrow_left') : $r('app.media.icon_arrow_right'))
        .width(20).height(20).fillColor($r('app.color.strong')).accessibilityLevel('no')
    }.id(previous ? 'image-viewer-previous' : 'image-viewer-next').width(44).height(44).padding(0)
      .accessibilityText(previous ? '上一张' : '下一张').backgroundColor(Color.Transparent)
      .enabled(this.interactive() && (previous ? this.model.index > 0 : this.model.index < this.model.images.length - 1))
      .clickEffect(starwardPress(this.reducedMotion)).onClick(() => this.step(previous ? -1 : 1))
  }

  @Builder
  zoomIsland() {
    StarwardMediaIsland({ islandWidth: imageIslandWidth(this.model.images.length > 1),
      islandHeight: MEDIA_ISLAND_HEIGHT, passThrough: true }) {
      Row({ space: 8 }) {
        if (this.model.images.length > 1) { this.pageButton(true) }
        Text(`${Math.round(this.model.zoom * 100)}%`).id('image-viewer-percent').fontFeature("'tnum' 1")
          .fontSize(15).fontWeight(500).fontColor($r('app.color.strong')).width(61).textAlign(TextAlign.Center).maxLines(1)
          .hitTestBehavior(HitTestMode.None)
        Divider().vertical(true).width(1).height(18).color($r('app.color.border_strong')).hitTestBehavior(HitTestMode.None)
        Button('复位', { type: ButtonType.Capsule }).id('image-viewer-reset').width(68).height(44).padding(0)
          .fontSize(14).fontWeight(500).fontColor(this.model.zoom > 1 ? $r('app.color.on_accent') : $r('app.color.accent_text'))
          .backgroundColor(this.model.zoom > 1 ? $r('app.color.accent') : $r('app.color.media_reset'))
          .clickEffect(starwardPress(this.reducedMotion)).enabled(this.interactive())
          .onClick(() => this.animateZoom(1, 0, 0))
        if (this.model.images.length > 1) { this.pageButton(false) }
      }.id(this.model.images.length > 1 ? 'image-viewer-navigation' : '').height('100%')
        .hitTestBehavior(HitTestMode.None)
        .accessibilityDescription(this.model.images.length > 1 ? '可左右滑动切换图片。' : '')
    }
  }

  private async saveImage(result: SaveButtonOnClickResult, code: number): Promise<void> {
    if (!this.interactive() || !this.expanded || !this.active || !this.model.canShowSaveButton()) { return; }
    if (AppEnvironment.probeTls && AppEnvironment.endpoint.length > 0) {
      hilog.info(0x0000, 'StarwardImageSave', 'authorization=%{public}d error=%{public}d', result, code);
    }
    const ui = this.getUIContext();
    if (result !== SaveButtonOnClickResult.SUCCESS) {
      StarwardFeedback.toast(ui, result === SaveButtonOnClickResult.CANCELED_BY_USER ?
        '已取消保存' : '未获得相册保存授权，请重试');
      return;
    }
    const saved = await this.model.saveCurrent(this.sessionId, () => this.mounted && this.expanded && this.active,
      async (value: QuestionImageResult, current: () => boolean) => {
        const context = ui.getHostContext();
        if (!context) { throw new Error('窗口已关闭'); }
        await saveQuestionImage(context, value, current);
      });
    if (saved !== undefined && this.interactive() && this.expanded && this.active) {
      StarwardFeedback.toast(ui, saved ? '已保存到相册' : '保存图片失败，请重试');
    }
  }

  private controlsWidth(): number {
    return imageControlsWidth(this.model.images.length > 1, this.model.canShowSaveButton());
  }

  @Builder
  zoomControls() {
    // 让原生转场直接作用于出入树的根节点，避免父级提前卸载而截断淡出。
    Column() {
      Row() {
        this.zoomIsland()
      }.id('image-viewer-controls').width(this.controlsWidth()).hitTestBehavior(HitTestMode.None)
      if (this.model.zoom === 1) {
        Text('双击或双指缩放 · 放大后拖动').id('image-viewer-help').fontSize(12).lineHeight(MEDIA_HINT_HEIGHT)
          .fontColor($r('app.color.text')).margin({ top: MEDIA_HINT_GAP }).maxLines(1)
          .hitTestBehavior(HitTestMode.None).transition(mediaControlTransition(this.reducedMotion))
      }
    }.id('image-viewer-panel').width(this.viewport.panelWidth)
      .position({ x: this.viewport.panelLeft, y: this.viewport.controlsTop })
      .hitTestBehavior(HitTestMode.None).transition(mediaControlTransition(this.reducedMotion))
    // 安全控件独立挂载在整行的末端，不继承缩放浮岛的透明度动画。
    if (this.model.canShowSaveButton()) {
      Stack() {
        StarwardMediaIsland({ islandWidth: MEDIA_ISLAND_HEIGHT, islandHeight: MEDIA_ISLAND_HEIGHT, saveControl: true }) {
          // 安全控件自身承载同色衬底，外圈留给宿主，不叠加任何覆盖物。
          SaveButton({ icon: SaveIconStyle.LINES, buttonType: ButtonType.Circle })
            .width(MEDIA_ISLAND_HEIGHT - 2).height(MEDIA_ISLAND_HEIGHT - 2).padding(12)
            .iconSize(24).iconColor($r('app.color.strong')).backgroundColor($r('app.color.media_frost'))
            .userCancelEvent(true)
            .onClick((_event, result, error) => { void this.saveImage(result, error?.code ?? 0); })
        }
      }.position({ x: this.viewport.restX + this.controlsWidth() / 2 - MEDIA_ISLAND_HEIGHT, y: this.viewport.controlsTop })
        .transition(TransitionEffect.IDENTITY)
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      this.stage()
      if (this.expanded && this.model.controlsVisible) {
        StarwardMediaChrome({ prefix: 'image-viewer', left: this.viewport.panelLeft, topInset: safeTopInset(this.avoidArea),
          panelWidth: this.viewport.panelWidth, pageNumber: this.model.index + 1, pageCount: this.model.images.length,
          reducedMotion: this.reducedMotion, close: () => this.model.close(this.sessionId) })
        this.zoomControls()
      }
    }.id('image-viewer').width('100%').height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
        [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
      // 只有前景参与共享图退场保活，背板在模态的同级节点。
      .transition(this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.opacity(0.99))
      .accessibilityText('图片预览')
  }
}
