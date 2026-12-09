import { NarrativeLetterVariant } from '../../../business/NarrativeModels';
import { NarrativeLetterStar } from './NarrativeLetterOrnaments';
import { LetterColors, LetterDesign } from './NarrativeLetterPalette';
import { LETTER_TITLE_ID } from './NarrativeLetterSubcomponents';

@ComponentV2
export struct NarrativeLetterPaperHeader {
  @Require @Param variant: NarrativeLetterVariant;
  @Require @Param title: string;
  @Require @Param description: string;
  @Require @Param displayFont: string;
  @Require @Param colors: LetterColors;
  @Require @Param design: LetterDesign;

  private editorial(): boolean { return this.variant === 'editorial'; }
  private golden(): boolean { return this.variant === 'celestial'; }

  @Builder
  private rule() {
    Stack() {
      if (this.editorial()) {
        Divider().strokeWidth(1).color(this.colors.frame)
      } else if (this.golden()) {
        Row({ space: 10 }) {
          Column().height(1).layoutWeight(1).linearGradient({ direction: GradientDirection.Right,
            colors: [[Color.Transparent, 0], [this.design.ornament, 1]] })
          Column().width(7).height(7).backgroundColor(this.design.highlight).rotate({ angle: 45 })
          Column().height(1).layoutWeight(1).linearGradient({ direction: GradientDirection.Right,
            colors: [[this.design.ornament, 0], [Color.Transparent, 1]] })
        }.width('100%').alignItems(VerticalAlign.Center)
      } else {
        Column().height(1).width('100%').linearGradient({ direction: GradientDirection.Right,
          colors: [[Color.Transparent, 0], [this.design.ornament, 0.35], [this.design.ornament, 0.65], [Color.Transparent, 1]] })
      }
    }.width('100%').height(this.golden() ? 11 : 1).margin({ top: this.golden() ? 24 : 19 })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }

  build() {
    Column() {
      if (this.editorial()) {
        Column().width(24).height(2).borderRadius(1).backgroundColor(this.design.accent).accessibilityLevel('no')
      } else {
        NarrativeLetterStar({ diameter: this.golden() ? 19 : 21, tint: this.design.accent, highlight: this.design.highlight })
      }
      if (this.title.length > 0) {
        Text(this.title).id(LETTER_TITLE_ID).fontFamily(this.variant === 'aurora' ? 'sans-serif' : this.displayFont)
          .fontSize(this.editorial() ? 31 : this.golden() ? 29 : 26).fontWeight(this.golden() ? 500 : 600)
          .fontColor(this.colors.envelopeInk).letterSpacing(this.golden() ? '1.4fp' : '0fp')
          .textAlign(this.editorial() ? TextAlign.Start : TextAlign.Center)
          .lineBreakStrategy(LineBreakStrategy.BALANCED).maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: this.golden() ? 12 : 10 })
      }
      if (this.description.length > 0) {
        Text(this.description).fontSize(14).lineHeight('20fp').fontColor(this.colors.subdued)
          .textAlign(this.editorial() ? TextAlign.Start : TextAlign.Center)
          .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ top: 5 })
      }
      this.rule()
    }.width('100%').alignItems(this.editorial() ? HorizontalAlign.Start : HorizontalAlign.Center)
  }
}

@ComponentV2
export struct NarrativeLetterVoiceFooter {
  @Require @Param variant: NarrativeLetterVariant;
  @Require @Param design: LetterDesign;
  @Require @Param textColor: string;
  @Require @Param active: boolean;

  build() {
    Row({ space: 8 }) {
      if (this.variant !== 'editorial') {
        Row({ space: 2 }) {
          ForEach([5, 11, 8, 5], (height: number, index: number) => {
            Column().width(2).height(height).borderRadius(1).backgroundColor(this.design.accent).opacity(0.86)
          }, (_height: number, index: number) => index.toString())
        }.alignItems(VerticalAlign.Center).accessibilityLevel('no-hide-descendants')
      }
      Text(this.design.voiceLabel).fontSize(12).lineHeight('17fp').fontColor(this.textColor)
    }.width('100%').constraintSize({ minHeight: 23 }).visibility(this.active ? Visibility.Visible : Visibility.Hidden)
      .accessibilityLevel(this.active ? 'auto' : 'no-hide-descendants')
  }
}
