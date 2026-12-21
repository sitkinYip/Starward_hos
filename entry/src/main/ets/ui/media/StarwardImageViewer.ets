import { UIUtils, window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppEnvironment } from '../../platform/AppEnvironment';
import { QuestionImageResult } from '../../platform/media/QuestionImageLoader';
import { saveQuestionImage } from '../../platform/media/QuestionImageSaver';
import { StarwardFeedback } from '../core/StarwardFeedback';
import { safeBottomInset, safeLeftInset, safeRightInset, safeTopInset } from '../core/SafeAreaInsets';
import { StarwardAnalyzedImage, viewerImageBorder } from './StarwardAnalyzedImage';
import { imageCoverCurve, ImageOriginFrame, IMAGE_CLOSE_MS, IMAGE_HANDOFF_MS } from './StarwardImageOrigins';
import { STARWARD_RADIUS_PANEL } from '../core/StarwardRadii';
import { starwardPress, starwardShadow } from '../core/StarwardLighting';
import { mediaControlTransition, StarwardMediaChrome, StarwardMediaFeedback, StarwardMediaIsland } from './StarwardMediaStage';
import { canReleaseImageClip, imageFrameRadius, imagePanLimit, imageShadowOpacity, imageStageHeight,
  imageIslandWidth, IMAGE_SAVE_GAP, mediaPanelTop, mediaPanelWidth, MEDIA_CONTROLS_HEIGHT, MEDIA_HINT_GAP,
  MEDIA_HINT_HEIGHT, MEDIA_ISLAND_GAP, MEDIA_ISLAND_HEIGHT } from './StarwardMediaLayout';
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
  @Local private measuredWidth: number = 0;
  @Local private measuredHeight: number = 0;
  private readonly swiper: SwiperController = new SwiperController();
  private readonly contacts: Set<number> = new Set<number>();
  private multiTouch: boolean = false;
  private panActive: boolean = false;
  private panX: number = 0;
  private panY: number = 0;
  @Local private pinching: boolean = false;
  @Local private stageClipped: boolean = false;
  private zoomAnimationId: number = 0;
  private returning: boolean = false;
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
    this.stageClipped = this.model.zoom > 1;
    this.mounted = true;
  }

  aboutToDisappear(): void { this.mounted = false; this.zoomAnimationId++; this.contacts.clear(); }

  private interactive(): boolean { return this.mounted && this.sessionId === this.model.sessionId && this.model.active(); }

  @Monitor('model.index')
  imageChanged(): void {
    this.zoomAnimationId++;
    this.returning = false;
    this.endImageGesture();
    this.stageClipped = this.model.zoom > 1;
    this.selecting = false;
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
    return Math.max(0, this.windowSize.width - this.safeLeft() - safeRightInset(this.avoidArea));
  }
  private availableHeight(): number { return Math.max(0, this.windowSize.height - this.safeTop() - this.safeBottom()); }
  private panelWidth(): number { return mediaPanelWidth(this.availableWidth()); }
  private panelLeft(): number { return this.safeLeft() + (this.availableWidth() - this.panelWidth()) / 2; }
  private stageHeight(): number {
    const image: QuestionImageResult | undefined = this.model.images[0]?.value;
    // 组图固定舞台，避免翻页和相邻预加载改变手势坐标系。
    const aspect: number = this.model.images.length === 1 && image !== undefined ?
      image.naturalWidthPx / image.naturalHeightPx : 1;
    return imageStageHeight(this.availableHeight(), this.panelWidth(), aspect);
  }
  private stageWidth(): number { return this.measuredWidth > 0 ? this.measuredWidth : this.panelWidth(); }
  private actualStageHeight(): number { return this.measuredHeight > 0 ? this.measuredHeight : this.stageHeight(); }
  private imageFit(value: QuestionImageResult): number {
    return Math.max(0, Math.min(1,
      this.stageWidth() / value.naturalWidthPx, this.actualStageHeight() / value.naturalHeightPx));
  }
  private imageWidth(value: QuestionImageResult): number { return value.naturalWidthPx * this.imageFit(value); }
  private imageHeight(value: QuestionImageResult): number { return value.naturalHeightPx * this.imageFit(value); }

  private pose(zoom: number, x: number, y: number): void {
    if (!this.interactive()) { return; }
    const scale: number = Math.max(1, Math.min(4, zoom));
    const value = this.model.images[this.model.index]?.value;
    if (value === undefined) { return; }
    const limitX: number = imagePanLimit(this.imageWidth(value), this.stageWidth(), scale);
    const limitY: number = imagePanLimit(this.imageHeight(value), this.actualStageHeight(), scale);
    if (scale > 1) {
      if (this.returning) { this.returning = false; this.zoomAnimationId++; }
      this.stageClipped = true;
    }
    this.model.zoom = scale;
    this.model.x = Math.max(-limitX, Math.min(limitX, x));
    this.model.y = Math.max(-limitY, Math.min(limitY, y));
  }

  private endImageGesture(): void {
    this.panActive = false;
    // 未识别的捏合也可能收到 cancel，不能因此截断正在进行的双击复位。
    if (!this.pinching) { return; }
    this.pinching = false;
    this.stageClipped = this.returning || this.model.zoom > 1;
  }

  private animateZoom(zoom: number, x: number, y: number): void {
    if (!this.interactive()) { return; }
    this.endImageGesture();
    if (zoom === this.model.zoom) { return; }
    const id = ++this.zoomAnimationId;
    this.returning = false;
    if (!this.active || this.reducedMotion) {
      this.pose(zoom, x, y);
      this.stageClipped = this.model.zoom > 1;
      return;
    }
    this.stageClipped = true;
    this.returning = zoom === 1;
    this.getUIContext().animateTo({
      duration: STARWARD_PAGE_TRANSITION_MS, curve: Curve.EaseOut,
      onFinish: () => {
        if (!this.mounted) { return; }
        if (id === this.zoomAnimationId) { this.returning = false; }
        if (canReleaseImageClip(id, this.zoomAnimationId, this.model.zoom, this.pinching)) {
          this.stageClipped = false;
        }
      }
    }, () => UIUtils.applySync(() => this.pose(zoom, x, y)));
  }

  private singleTap(): void {
    if (this.interactive() && !this.multiTouch && !this.suppressTap && !this.selecting &&
      !this.pinching && this.model.zoom === 1 && this.model.images[this.model.index]?.value !== undefined) {
      this.model.close(this.sessionId);
    }
  }

  private doubleTap(event: GestureEvent): void {
    const value: QuestionImageResult | undefined = this.model.images[this.model.index]?.value;
    if (!this.interactive() || this.pinching || this.suppressTap || this.selecting || value === undefined) { return; }
    const centerX: number = this.stageWidth() / 2;
    const centerY: number = this.actualStageHeight() / 2;
    const halfImageWidth: number = this.imageWidth(value) / 2;
    const halfImageHeight: number = this.imageHeight(value) / 2;
    const finger: FingerInfo | undefined = event.fingerInfos?.[0] ?? event.fingerList[0];
    const offsetX: number = (event.tapLocation?.x ?? finger?.localX ?? centerX) - centerX;
    const offsetY: number = (event.tapLocation?.y ?? finger?.localY ?? centerY) - centerY;
    const focusX: number = Math.max(-halfImageWidth, Math.min(halfImageWidth, offsetX));
    const focusY: number = Math.max(-halfImageHeight, Math.min(halfImageHeight, offsetY));
    const zoom: number = this.model.zoom > 1 ? 1 : 2;
    this.animateZoom(zoom, (1 - zoom) * focusX, (1 - zoom) * focusY);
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
    return this.interactive() && this.model.images.length > 1 && this.model.zoom === 1 && !this.multiTouch && !this.selecting;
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
    // 两指触碰后未改变倍率就取消时，原缩回动画仍在运行，继续等它结束。
    if (!this.returning) { this.zoomAnimationId++; }
    this.stageClipped = true;
    this.pinching = true;
    this.pinchScale = 1;
    this.centerX = event.pinchCenterX - this.stageWidth() / 2;
    this.centerY = event.pinchCenterY - this.actualStageHeight() / 2;
    this.pinchUpdate(event);
  }

  private pinchUpdate(event: GestureEvent): void {
    if (!this.pinching || !this.interactive() || !Number.isFinite(event.scale) || event.scale <= 0 ||
      !Number.isFinite(event.pinchCenterX) || !Number.isFinite(event.pinchCenterY)) { return; }
    const x: number = event.pinchCenterX - this.stageWidth() / 2;
    const y: number = event.pinchCenterY - this.actualStageHeight() / 2;
    const zoom: number = Math.max(1, Math.min(4, this.model.zoom * event.scale / this.pinchScale));
    const ratio: number = zoom / this.model.zoom;
    this.pose(zoom, this.centerX + (this.model.x - this.centerX) * ratio + x - this.centerX,
      this.centerY + (this.model.y - this.centerY) * ratio + y - this.centerY);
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

  // 阴影留在裁切视口之外，复位结束时解锁不会突然露出一圈阴影。
  @Builder
  frameShadow(value: QuestionImageResult, index: number) {
    Column() {}.width(this.imageWidth(value)).height(this.imageHeight(value))
      .borderRadius(this.frameRadius(value))
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: 22, offsetYVp: 8, color: $r('app.color.shadow_strong') }))
      .opacity(index === this.model.index ? imageShadowOpacity(this.model.zoom) : 1)
      .transition(this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.OPACITY)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
  }

  @Builder
  pictureFrame(value: QuestionImageResult, index: number) {
    Stack() {
      StarwardAnalyzedImage({ value: value, ordinal: index, current: index === this.model.index,
        frameRadius: this.frameRadius(value) / (index === this.model.index ? this.model.zoom : 1),
        eligible: this.active && index === this.model.index && this.interactive() && !this.stageClipped,
        selection: (active: boolean) => {
          if (index === this.model.index && this.interactive()) {
            if (this.selecting && !active) { this.selectionEnded = Date.now(); }
            this.selecting = active;
            if (active) { this.suppressTap = true; }
          }
        } })
    }.width(this.imageWidth(value)).height(this.imageHeight(value))
      .scale({ x: index === this.model.index ? this.model.zoom : 1,
        y: index === this.model.index ? this.model.zoom : 1 })
      .translate({ x: index === this.model.index ? this.model.x : 0, y: index === this.model.index ? this.model.y : 0 })
  }

  @Builder
  slide(image: StarwardViewerImage, index: number) {
    Stack() {
      if (image.value !== undefined) {
        this.frameShadow(image.value, index)
        Stack() {
          this.pictureFrame(image.value, index)
        }.width('100%').height('100%').borderRadius(STARWARD_RADIUS_PANEL)
          .clip(index === this.model.index && this.stageClipped)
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

  private panelTop(): number {
    return this.safeTop() + mediaPanelTop(this.availableHeight(), this.stageHeight() + MEDIA_CONTROLS_HEIGHT);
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
      .position({
        x: this.expanded ? (this.stageWidth() - this.imageWidth(value)) / 2 : source.left - this.panelLeft(),
        y: this.expanded ? (this.actualStageHeight() - this.imageHeight(value)) / 2 : source.top - this.panelTop()
      })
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
        .disableSwipe(!this.interactive() || this.model.images.length < 2 || this.model.zoom > 1 || this.selecting)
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
          if (Number.isFinite(width) && width > 0) { this.measuredWidth = width; }
          if (Number.isFinite(height) && height > 0) { this.measuredHeight = height; }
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
    }.id('image-viewer-stage').width(this.panelWidth()).height(this.stageHeight())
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
    StarwardMediaIsland({ islandWidth: imageIslandWidth(this.model.images.length > 1), islandHeight: MEDIA_ISLAND_HEIGHT }) {
      Row({ space: 8 }) {
        if (this.model.images.length > 1) { this.pageButton(true) }
        Text(`${Math.round(this.model.zoom * 100)}%`).id('image-viewer-percent').fontFeature("'tnum' 1")
          .fontSize(15).fontWeight(500).fontColor($r('app.color.strong')).width(61).textAlign(TextAlign.Center).maxLines(1)
        Divider().vertical(true).width(1).height(18).color($r('app.color.border_strong'))
        Button('复位', { type: ButtonType.Capsule }).id('image-viewer-reset').width(68).height(44).padding(0)
          .fontSize(14).fontWeight(500).fontColor(this.model.zoom > 1 ? $r('app.color.on_accent') : $r('app.color.accent_text'))
          .backgroundColor(this.model.zoom > 1 ? $r('app.color.accent') : $r('app.color.media_reset'))
          .clickEffect(starwardPress(this.reducedMotion)).enabled(this.interactive())
          .onClick(() => this.animateZoom(1, 0, 0))
        if (this.model.images.length > 1) { this.pageButton(false) }
      }.id(this.model.images.length > 1 ? 'image-viewer-navigation' : '').height('100%')
        .accessibilityDescription(this.model.images.length > 1 ? '可左右滑动切换图片。' : '')
    }
  }

  private async saveImage(result: SaveButtonOnClickResult, code: number): Promise<void> {
    if (!this.interactive() || !this.expanded || !this.active) { return; }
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

  @Builder
  zoomControls() {
    Row({ space: IMAGE_SAVE_GAP }) {
      this.zoomIsland()
      if (this.model.images[this.model.index]?.value !== undefined) {
        StarwardMediaIsland({ islandWidth: MEDIA_ISLAND_HEIGHT, islandHeight: MEDIA_ISLAND_HEIGHT, saveControl: true }) {
          // 安全控件自身承载同色衬底，外圈留给宿主，不叠加任何覆盖物。
          SaveButton({ icon: SaveIconStyle.LINES, buttonType: ButtonType.Circle })
            .width(MEDIA_ISLAND_HEIGHT - 2).height(MEDIA_ISLAND_HEIGHT - 2).padding(12)
            .iconSize(24).iconColor($r('app.color.strong')).backgroundColor($r('app.color.media_frost'))
            .userCancelEvent(true)
            .onClick((_event, result, error) => { void this.saveImage(result, error?.code ?? 0); })
        }
      }
    }.id('image-viewer-controls').justifyContent(FlexAlign.Center)
    Text('双击或双指缩放 · 放大后拖动').id('image-viewer-help').fontSize(12).lineHeight(MEDIA_HINT_HEIGHT)
      .fontColor($r('app.color.text')).margin({ top: MEDIA_HINT_GAP }).maxLines(1)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.expanded) {
        StarwardMediaChrome({ prefix: 'image-viewer', left: this.panelLeft(), topInset: this.safeTop(),
          panelWidth: this.panelWidth(), pageNumber: this.model.index + 1, pageCount: this.model.images.length,
          reducedMotion: this.reducedMotion, close: () => this.model.close(this.sessionId) })
      }
      Column() {
        this.stage()
        Blank().height(MEDIA_ISLAND_GAP)
        if (this.expanded) {
          Column() {
            this.zoomControls()
          }.transition(mediaControlTransition(this.reducedMotion))
        }
      }.id('image-viewer-panel').width(this.panelWidth()).height(this.stageHeight() + MEDIA_CONTROLS_HEIGHT)
        .position({ x: this.panelLeft(), y: this.panelTop() })
    }.id('image-viewer').width('100%').height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
        [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
      // 只有前景参与共享图退场保活，背板在模态的同级节点。
      .transition(this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.opacity(0.99))
      .accessibilityText('图片预览')
  }
}
