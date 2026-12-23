import { DateFrame } from '../../business/MilestoneBook';
import { DateCropGeometry } from '../../business/DateCropGeometry';

export function datePhotoResource(source: string): ResourceStr {
  if (source) { return source; }
  return $r('app.media.milestone_fjord');
}

export function photoTransform(geometry: DateCropGeometry, frame: DateFrame): ScaleOptions {
  return { x: geometry.scaleX, y: geometry.scaleY, centerX: frame.x + '%', centerY: frame.y + '%' };
}

// Only the prepared JPEG is used. A second, stationary cover layer is needed
// exclusively when the foreground does not reach one of the card edges.
@ComponentV2
export struct DatePhoto {
  @Require @Param frame: DateFrame;
  @Require @Param source: string;
  @Param placeholder: ResourceStr = '';
  @Event failed: (source: string) => void = () => {};
  @Local private imageRatio: number = 0;
  @Local private viewport: number = 0;

  @Computed
  get geometry(): DateCropGeometry {
    return new DateCropGeometry(this.viewport, 1, this.imageRatio, this.frame);
  }

  @Computed
  get measured(): boolean { return this.imageRatio > 0 && this.viewport > 0; }

  @Computed
  get backdrop(): boolean {
    return this.frame.fit && (!this.measured || this.geometry.scaleX < 0.9999 || this.geometry.scaleY < 0.9999);
  }

  // Mask just the exposed seams. An edge flush against the card stays sharp.
  private edgeMask(): LinearGradientOptions {
    const horizontal = this.geometry.scaleX < 1;
    const extent = horizontal ? this.geometry.scaleX : this.geometry.scaleY;
    const start = (1 - extent) * (horizontal ? this.frame.x : this.frame.y) / 100;
    const end = start + extent;
    const fade = Math.min(0.075, extent * 0.16);
    return { direction: horizontal ? GradientDirection.Right : GradientDirection.Bottom,
      colors: [[start < 0.001 ? Color.Black : Color.Transparent, start],
        [Color.Black, start + Math.min(fade, start)], [Color.Black, end - Math.min(fade, 1 - end)],
        [end > 0.999 ? Color.Black : Color.Transparent, end]] };
  }

  build() {
    Stack() {
      if (this.backdrop) {
        Image(datePhotoResource(this.source)).width('100%').height('100%')
          .objectFit(ImageFit.Cover).blur(56).scale({ x: 1.18, y: 1.18 }).opacity(0.82).draggable(false)
      }
      Stack() {
        Image(datePhotoResource(this.source)).alt(this.placeholder)
          .width('100%').height('100%').autoResize(false).draggable(false)
          .interpolation(ImageInterpolation.Medium)
          .objectFit(this.measured ? ImageFit.Fill : (this.frame.fit ? ImageFit.Contain : ImageFit.Cover))
          .scale(this.measured ? photoTransform(this.geometry, this.frame) : { x: 1, y: 1 })
          .onComplete((event) => {
            if (event && event.width > 0 && event.height > 0) { this.imageRatio = event.width / event.height; }
          })
          .onError(() => { this.failed(this.source); })
        if (this.backdrop && this.measured) {
          Column().width('100%').height('100%').linearGradient(this.edgeMask()).blendMode(BlendMode.DST_IN)
        }
      }.width('100%').height('100%')
        .blendMode(this.backdrop ? BlendMode.SRC_OVER : BlendMode.NONE,
          this.backdrop ? BlendApplyType.OFFSCREEN : BlendApplyType.FAST)
    }.width('100%').height('100%').clip(true)
      .onSizeChange((_old: SizeOptions, size: SizeOptions) => {
        if (Number(size.height) > 0) { this.viewport = Number(size.width) / Number(size.height); }
      })
  }
}
