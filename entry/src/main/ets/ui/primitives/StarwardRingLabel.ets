import { ringTextWidth, ringValueWidth } from '../core/StarwardProgressLayout';

@ComponentV2
export struct StarwardRingLabel {
  @Require @Param value: number;
  @Require @Param total: number;
  @Require @Param diameter: number;
  @Require @Param stroke: number;
  @Require @Param valueSize: number;
  @Require @Param totalSize: number;

  @Computed
  get available(): number { return ringTextWidth(this.diameter, this.stroke); }

  @Computed
  get valueWidth(): number { return ringValueWidth(this.available, this.value, this.total); }

  build() {
    Flex({ alignItems: ItemAlign.Baseline, justifyContent: FlexAlign.Center }) {
      Text(this.value.toString()).fontWeight(FontWeight.Medium).fontColor($r('app.color.strong'))
        .fontFeature("'tnum' 1").maxLines(1).minFontSize('8vp').maxFontSize(this.valueSize)
        .constraintSize({ maxWidth: this.valueWidth }).textAlign(TextAlign.End)
      Text('/' + this.total).fontColor($r('app.color.muted'))
        .fontFeature("'tnum' 1").maxLines(1).minFontSize('8vp').maxFontSize(this.totalSize)
        .constraintSize({ maxWidth: this.available - this.valueWidth })
    }.width(this.available).height('auto')
      .accessibilityGroup(true).accessibilityText(this.value + '/' + this.total)
  }
}
