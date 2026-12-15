import { NarrativeLetterCoverMeta, NarrativeLetterVariant } from '../../../business/NarrativeModels';
import { NarrativeLetterAirEdge, NarrativeLetterMoon, NarrativeLetterPostmark,
  NarrativeLetterSquareSeal } from './NarrativeLetterLiteraryOrnaments';
import { NarrativeLetterStar } from './NarrativeLetterOrnaments';
import { LetterColors, LetterDesign } from './NarrativeLetterPalette';
import { LETTER_TITLE_ID } from './NarrativeLetterSubcomponents';

@ComponentV2
export struct NarrativeLetterLiteraryPaper {
  @Require @Param variant: NarrativeLetterVariant;
  @Require @Param colors: LetterColors;
  @Require @Param design: LetterDesign;

  build() {
    Column() {
      if (this.variant === 'celadon') {
        Column() {
          Column().width(1).height('100%').linearGradient({ direction: GradientDirection.Bottom,
            colors: [[Color.Transparent, 0], [this.colors.edge, 0.1], [this.colors.edge, 0.9], [Color.Transparent, 1]] })
        }.width('100%').height('100%').alignItems(HorizontalAlign.End).padding({ right: 13, top: 19, bottom: 19 })
      } else if (this.variant === 'nocturne') {
        Column() {
          Column().width('100%').height('100%').border({ width: 1, radius: 12, color: this.colors.frame })
        }.width('100%').height('100%').padding(8).radialGradient({ center: ['50%', '0%'], radius: '80%',
          colors: [[this.design.sheen, 0], [Color.Transparent, 1]] })
      } else {
        NarrativeLetterAirEdge({ design: this.design })
        Column().width(1).layoutWeight(1).margin({ left: 21 }).backgroundColor(this.design.highlight).opacity(0.24)
      }
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct NarrativeLetterPaperHeader {
  @Require @Param variant: NarrativeLetterVariant;
  @Require @Param coverMeta: NarrativeLetterCoverMeta;
  @Require @Param title: string;
  @Require @Param description: string;
  @Require @Param displayFont: string;
  @Require @Param colors: LetterColors;
  @Require @Param design: LetterDesign;

  private editorial(): boolean { return this.variant === 'editorial'; }
  private golden(): boolean { return this.variant === 'celestial'; }
  private nocturne(): boolean { return this.variant === 'nocturne'; }

  @Builder
  private rule() {
    Stack() {
      if (this.editorial() || this.variant === 'celadon') {
        Divider().strokeWidth(1).color(this.editorial() ? this.colors.frame : this.colors.edge)
      } else if (this.variant === 'postmark') {
        Column({ space: 1 }) {
          Divider().strokeWidth(1).color(this.design.ornament)
          Divider().strokeWidth(1).color(this.design.ornament)
        }.width('100%')
      } else if (this.golden() || this.nocturne()) {
        Row({ space: 10 }) {
          Column().height(1).layoutWeight(1).linearGradient({ direction: GradientDirection.Right,
            colors: [[Color.Transparent, 0], [this.design.ornament, 1]] })
          if (this.nocturne()) {
            Column().width(5).height(5).border({ width: 1, color: this.design.accent }).rotate({ angle: 45 })
          } else {
            Column().width(7).height(7).backgroundColor(this.design.highlight).rotate({ angle: 45 })
          }
          Column().height(1).layoutWeight(1).linearGradient({ direction: GradientDirection.Right,
            colors: [[this.design.ornament, 0], [Color.Transparent, 1]] })
        }.width('100%').alignItems(VerticalAlign.Center)
      } else {
        Column().height(1).width('100%').linearGradient({ direction: GradientDirection.Right,
          colors: [[Color.Transparent, 0], [this.design.ornament, 0.35], [this.design.ornament, 0.65], [Color.Transparent, 1]] })
      }
    }.width('100%').height(this.golden() ? 11 : this.nocturne() ? 8 : this.variant === 'postmark' ? 3 : 1)
      .margin({ top: this.design.literaryName !== undefined ? 15 : this.golden() ? 24 : 19 })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }

  @Builder
  private literaryHeader() {
    Column() {
      if (this.variant === 'celadon') {
        Row() {
          Column().width(30).height(2).backgroundColor(this.design.accent)
          NarrativeLetterSquareSeal({ title: this.title, seal: this.coverMeta.seal,
            displayFont: this.displayFont, colors: this.colors, diameter: 22 })
        }.width('100%').justifyContent(FlexAlign.SpaceBetween).margin({ bottom: 8 })
      } else if (this.nocturne()) {
        NarrativeLetterMoon({ design: this.design, diameter: 26 }).margin({ bottom: 7 })
      }
      Row() {
        Column({ space: 5 }) {
          if (this.title.length > 0) {
            Text(this.title).id(LETTER_TITLE_ID).fontFamily(this.displayFont).fontWeight(500)
              .fontSize(this.variant === 'postmark' ? 22 : 24).lineHeight(this.variant === 'postmark' ? '29fp' : '31fp')
              .fontColor(this.colors.envelopeInk).letterSpacing('1.2fp')
              .textAlign(this.nocturne() ? TextAlign.Center : TextAlign.Start).lineBreakStrategy(LineBreakStrategy.BALANCED)
              .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          if (this.description.length > 0) {
            Text(this.description).fontSize(13.5).lineHeight('20fp').fontColor(this.colors.subdued).letterSpacing('0.4fp')
              .textAlign(this.nocturne() ? TextAlign.Center : TextAlign.Start)
              .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }.layoutWeight(1).alignItems(this.nocturne() ? HorizontalAlign.Center : HorizontalAlign.Start)
        if (this.variant === 'postmark') {
          NarrativeLetterPostmark({ design: this.design, displayFont: this.displayFont, coverMeta: this.coverMeta,
            watermark: true }).margin({ left: 6 })
        }
      }.width('100%').alignItems(VerticalAlign.Top)
      this.rule()
    }.width('100%')
  }

  @Builder
  private classicHeader() {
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

  build() {
    if (this.design.literaryName !== undefined) {
      this.literaryHeader()
    } else {
      this.classicHeader()
    }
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
    }.width('100%').constraintSize({ minHeight: 23 }).justifyContent(this.variant === 'nocturne' ? FlexAlign.Center : FlexAlign.Start)
      .visibility(this.active ? Visibility.Visible : Visibility.Hidden)
      .accessibilityLevel(this.active ? 'auto' : 'no-hide-descendants')
  }
}
