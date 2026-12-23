import { BookEntry, DateCrop, DateFrame } from '../../business/MilestoneBook';
import { DateCropGeometry } from '../../business/DateCropGeometry';
import { datePhotoResource, photoTransform } from '../../ui/primitives/DatePhoto';
import { STARWARD_RADIUS_PANEL } from '../../ui/core/StarwardRadii';
import { DatePreview, DateSize } from './DatePreview';

@ComponentV2
export struct DateCropSurface {
  @Require @Param item: BookEntry;
  @Require @Param frame: DateFrame;
  @Require @Param source: string;
  @Require @Param layoutSize: DateSize;
  @Require @Param now: number;
  @Param common: boolean = false;
  @Param topInset: number = 0;
  @Param bottomInset: number = 0;
  @Event changed: (crop: DateCrop) => void = () => {};
  @Local private areaWidth: number = 300;
  @Local private areaHeight: number = 320;
  @Local private measuredKey: string = '';
  @Local private ratio: number = 0;
  private panStart?: DateCropGeometry;
  private pinchStart?: DateCropGeometry;
  private pivotX: number = 0;
  private pivotY: number = 0;

  @Computed
  get factor(): number {
    return Math.max(0.01, Math.min(2, (this.areaWidth - 32) / this.layoutSize.width,
      (this.areaHeight - 36) / this.layoutSize.height));
  }

  @Computed
  get cropWidth(): number { return this.layoutSize.width * this.factor; }
  @Computed
  get cropHeight(): number { return this.layoutSize.height * this.factor; }
  @Computed
  get imageKey(): string { return this.frame.slot + '/' + this.source; }
  @Computed
  get ready(): boolean { return this.measuredKey === this.imageKey && this.ratio > 0; }
  @Computed
  get geometry(): DateCropGeometry {
    return new DateCropGeometry(this.cropWidth, this.cropHeight, this.ratio, this.frame);
  }

  private x(local: number): number { return local - (this.areaWidth - this.cropWidth) / 2; }
  private y(local: number): number { return local - (this.areaHeight - this.cropHeight) / 2; }

  private stop(): void {
    this.pinchStart = undefined;
    this.panStart = undefined;
  }

  private move(event: GestureEvent): void {
    if (!this.ready || !this.panStart || this.pinchStart) { return; }
    this.changed(this.panStart.transform(1, 0, 0, event.offsetX, event.offsetY));
  }

  private pinch(event: GestureEvent): void {
    if (!this.ready || !this.pinchStart) { return; }
    this.changed(this.pinchStart.transform(event.scale, this.pivotX, this.pivotY,
      this.x(event.pinchCenterX), this.y(event.pinchCenterY)));
  }

  build() {
    Stack() {
      // The unmasked image extends past the viewport. The actual scaled card
      // covers its center, so text, shade and rounding remain true to the destination.
      if (this.source || this.frame.background === 0) {
        ForEach([this.imageKey], (key: string) => {
          Image(datePhotoResource(this.source)).objectFit(ImageFit.Fill)
            .width(this.cropWidth).height(this.cropHeight).autoResize(false).interpolation(ImageInterpolation.Medium)
            .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
            .scale(photoTransform(this.geometry, this.frame)).opacity(this.ready ? 0.36 : 0)
            .onComplete((event) => {
              if (event && key === this.imageKey && event.width > 0 && event.height > 0) {
                this.ratio = event.width / event.height;
                this.measuredKey = key;
              }
            })
        }, (key: string) => key)
      }
      DatePreview({ item: this.item, source: this.source, layoutSize: this.layoutSize, common: this.common, editingPhoto: true,
        now: this.now, top: this.topInset, bottom: this.bottomInset, enlarge: true, maxHeight: this.cropHeight })
        .width(this.cropWidth).hitTestBehavior(HitTestMode.None)
      Stack().width(this.cropWidth).height(this.cropHeight)
        .border({ width: 1.5, color: '#E6FFFFFF', radius: STARWARD_RADIUS_PANEL * this.factor })
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
    }.id('day-frame-preview').width('100%').height('100%').backgroundColor('#0B1120')
      .borderRadius(STARWARD_RADIUS_PANEL).clip(true).accessibilityText('裁剪照片。单指拖动，双指缩放，也可以使用下方微调。')
      .onSizeChange((_old: SizeOptions, size: SizeOptions) => {
        this.stop();
        if (Number(size.width) > 0 && Number(size.height) > 0) {
          this.areaWidth = Number(size.width);
          this.areaHeight = Number(size.height);
        }
      })
      .gesture(GestureGroup(GestureMode.Parallel,
        PinchGesture({ fingers: 2 })
          .onActionStart((event: GestureEvent) => {
            this.panStart = undefined;
            this.pinchStart = this.geometry;
            this.pivotX = this.x(event.pinchCenterX);
            this.pivotY = this.y(event.pinchCenterY);
          })
          .onActionUpdate((event: GestureEvent) => this.pinch(event))
          .onActionEnd(() => this.stop()).onActionCancel(() => this.stop()),
        PanGesture({ fingers: 1, direction: PanDirection.All })
          .onActionStart(() => { if (!this.pinchStart) { this.panStart = this.geometry; } })
          .onActionUpdate((event: GestureEvent) => this.move(event))
          .onActionEnd(() => { this.panStart = undefined; }).onActionCancel(() => { this.panStart = undefined; })
      ))
  }
}
