import { formInfo } from '@kit.FormKit';
import { BookEntry, DateFormat } from '../../business/MilestoneBook';
import { DateArtwork } from '../../ui/primitives/DateArtwork';
import { STARWARD_RADIUS_PANEL } from '../../ui/core/StarwardRadii';

export class DateSize {
  label: string;
  dimension: number;
  format: DateFormat;
  width: number;
  height: number;

  constructor(label: string, dimension: number, format: DateFormat, width: number, height: number) {
    this.label = label;
    this.dimension = dimension;
    this.format = format;
    this.width = width;
    this.height = height;
  }
}

// Reference viewports measured on the phone. The host always lays out against its actual bounds.
export const DATE_FORM_SIZES: DateSize[] = [
  new DateSize('方形  2 × 2', formInfo.FormDimension.Dimension_2_2, 'square', 158, 158),
  new DateSize('横向  2 × 4', formInfo.FormDimension.Dimension_2_4, 'wide', 344, 158),
  new DateSize('大方形  4 × 4', formInfo.FormDimension.Dimension_4_4, 'large', 344, 358),
  new DateSize('竖向  6 × 4', formInfo.FormDimension.DIMENSION_6_4, 'portrait', 344, 558)
];

// Lay out the actual typography before scaling the entire preview to fit the available space.
@ComponentV2
export struct DatePreview {
  @Require @Param item: BookEntry;
  @Require @Param layoutSize: DateSize;
  @Require @Param now: number;
  @Require @Param source: string;
  @Param maxHeight: number = 268;
  @Param top: number = 0;
  @Param bottom: number = 0;
  @Param enlarge: boolean = false;
  @Param common: boolean = false;
  @Param editingPhoto: boolean = false;
  @Local private available: number = 320;

  @Computed
  get factor(): number {
    return Math.min(this.enlarge ? 2 : 1, this.available / this.layoutSize.width, this.maxHeight / this.layoutSize.height);
  }

  build() {
    Stack() {
      Stack() {
        DateArtwork({ item: this.item, common: this.common, source: this.source, format: this.layoutSize.format, now: this.now,
          top: this.top, bottom: this.bottom, editingPhoto: this.editingPhoto })
      }.width(this.layoutSize.width).height(this.layoutSize.height)
        .constraintSize({ minWidth: this.layoutSize.width, minHeight: this.layoutSize.height })
        .borderRadius(STARWARD_RADIUS_PANEL).clip(true).scale({ x: this.factor, y: this.factor })
    }.width('100%').height(this.layoutSize.height * this.factor)
      .onSizeChange((_old: SizeOptions, size: SizeOptions) => {
        if (Number(size.width) > 0) { this.available = Number(size.width); }
      })
  }
}
