import { CapsuleSegmentButtonV2, ColorMetrics, LengthMetrics, SegmentButtonV2Items } from '@kit.ArkUI';
import { HdsColorPicker } from '@kit.UIDesignKit';
import { LabeledInput } from './LabeledInput';

// Leave rendering to the native theme if this installation cannot resolve the resource.
function choiceColor(resource: Resource): ColorMetrics | undefined {
  try { return ColorMetrics.resourceColor(resource); } catch { return undefined; }
}

@ComponentV2
export struct StarwardChoice {
  @Require @Param items: SegmentButtonV2Items;
  @Require @Param index: number;
  @Require @Param title: string;
  @Require @Param nodeId: string;
  @Event choose: (index: number) => void = () => {};

  build() {
    CapsuleSegmentButtonV2({
      items: this.items, selectedIndex: this.index,
      $selectedIndex: (index: number) => this.choose(index),
      itemMinHeight: LengthMetrics.vp(44), itemFontSize: LengthMetrics.fp(14),
      itemSelectedFontSize: LengthMetrics.fp(14), itemSelectedFontWeight: FontWeight.Medium,
      itemFontColor: choiceColor($r('app.color.muted')),
      itemSelectedFontColor: choiceColor($r('app.color.accent_text')),
      buttonBackgroundColor: choiceColor($r('app.color.accent_faint')),
      itemSelectedBackgroundColor: choiceColor($r('app.color.raised'))
    }).id(this.nodeId).width('100%').accessibilityText(this.title)
  }
}

@ComponentV2
export struct StarwardColorPicker {
  @Require @Param label: string;
  @Require @Param nodeId: string;
  @Local private typed: string = '';
  @Require @Param colorValue: string;
  @Require @Param favorites: string[];
  @Event changed: (color: string) => void = () => {};
  @Event saved: (colors: string[]) => void = () => {};

  build() {
    if (canIUse('SystemCapability.UIDesign.HDSPattern.Standard')) {
      Row({ space: 12 }) {
        Text(this.label).layoutWeight(1).fontSize(15).fontColor($r('app.color.text'))
        Text(this.colorValue).fontSize(13).fontColor($r('app.color.muted')).fontFeature("'tnum' 1")
        HdsColorPicker({
          initialColor: this.colorValue.length === 7 ? '#FF' + this.colorValue.slice(1) : this.colorValue,
          initialFavoriteColors: this.favorites, options: { circleRadius: 18 },
          onColorSelected: (color: string) => {
            if (/^#?(?:[a-fA-F0-9]{2})?[a-fA-F0-9]{6}$/.test(color)) {
              const hex = color.replace('#', '').toUpperCase();
              this.changed('#' + (hex.startsWith('FF') && hex.length === 8 ? hex.slice(2) : hex));
            }
          },
          onFavoriteColorsUpdate: (list: string[]) => this.saved(list)
        }).id(this.nodeId).accessibilityText('选择' + this.label)
      }.width('100%').constraintSize({ minHeight: 48 })
    } else {
      LabeledInput({ label: this.label, fieldId: this.nodeId + '-value', placeholder: '#FFFFFF',
        value: this.typed || this.colorValue, fieldLimit: 9, changed: (value: string) => {
          this.typed = value;
          this.changed(value);
        } })
    }
  }
}

@ComponentV2
export struct StarwardPercentSlider {
  @Require @Param label: string;
  @Require @Param nodeId: string;
  @Require @Param percent: number;
  @Param dragOnly: boolean = false;
  @Param minimum: number = 0;
  @Param maximum: number = 100;
  @Event changed: (next: number) => void = () => {};

  build() {
    Row({ space: 8 }) {
      Text(this.label).fontSize(14).fontColor($r('app.color.text'))
      Slider({ value: this.percent, min: this.minimum, max: this.maximum, step: 1 }).layoutWeight(1)
        .sliderInteractionMode(this.dragOnly ? SliderInteraction.SLIDE_ONLY : SliderInteraction.SLIDE_AND_CLICK)
        .minResponsiveDistance(this.dragOnly ? 2 : 0)
        .selectedColor($r('app.color.accent')).id(this.nodeId).accessibilityText(this.label)
        .onChange((value: number) => {
          if (Math.round(value) !== this.percent) { this.changed(Math.round(value)); }
        })
      Text(Math.round(this.percent) + '%').fontFeature("'tnum' 1").fontSize(13).fontColor($r('app.color.muted'))
        .textAlign(TextAlign.End).width(44)
    }.width('100%').height(46)
  }
}
