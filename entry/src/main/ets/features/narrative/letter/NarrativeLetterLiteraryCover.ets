import { NarrativeLetter } from '../../../business/NarrativeModels';
import { STARWARD_RADIUS_ROUND } from '../../../ui/core/StarwardRadii';
import { CeladonBadge, celadonBadge } from './NarrativeLetterCoverText';
import { NarrativeLetterAirEdge, NarrativeLetterLandscape, NarrativeLetterMoon, NarrativeLetterPostmark,
  NarrativeLetterSquareSeal } from './NarrativeLetterLiteraryOrnaments';
import { LetterColors, LetterDesign } from './NarrativeLetterPalette';

@ComponentV2
export struct NarrativeLetterLiteraryCover {
  @Require @Param letter: NarrativeLetter;
  @Require @Param title: string;
  @Require @Param displayFont: string;
  @Require @Param colors: LetterColors;
  @Require @Param design: LetterDesign;
  @Require @Param coverWidth: number;
  @Require @Param sceneHeight: number;
  @BuilderParam coverImage: () => void;

  private nocturne(): boolean { return this.letter.variant === 'nocturne'; }
  private postal(): boolean { return this.letter.variant === 'postmark'; }
  private inset(): number { return this.nocturne() ? 12 : 10; }
  private sidePadding(): number { return Math.min(38, this.coverWidth * 0.115) - this.inset() - 2; }
  private portraitHeight(): number {
    return Math.max(0, Math.min(650, this.sceneHeight - 128, this.coverWidth * 1.855) - 2 * (this.inset() + 1));
  }
  private postalSpace(): number { return Math.max(6, Math.min(15, (this.coverWidth * 0.76 - 194) / 4)); }
  private windowWidth(): number { return Math.min(196, this.coverWidth * 0.56); }
  private windowHeight(): number { return this.windowWidth() * 212 / 178; }
  private archWidth(): number { return Math.min(206, this.coverWidth * 0.58); }

  @Computed
  get badge(): CeladonBadge { return celadonBadge(this.letter.coverMeta.badge, this.windowHeight()); }

  @Builder
  private caption() {
    Column({ space: this.postal() ? 8 : 6 }) {
      Text(this.title || '一封未署名的来信').fontFamily(this.displayFont).fontColor(this.colors.envelopeInk)
        .fontSize(this.postal() ? 23 : this.nocturne() ? 26 : 27).fontWeight(this.nocturne() ? 500 : 600)
        .letterSpacing('1.3fp')
        .lineHeight(this.postal() ? '29fp' : '35fp').textAlign(this.nocturne() ? TextAlign.Center : TextAlign.Start)
        .lineBreakStrategy(LineBreakStrategy.BALANCED).maxLines(this.postal() ? 1 : 3)
        .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%').padding({ bottom: this.postal() ? 5 : 0 })
        .borderWidth({ bottom: this.postal() ? 1 : 0 }).borderColor(this.colors.edge)
      if (this.letter.description.length > 0) {
        Text(this.letter.description).fontSize(this.postal() ? 12.5 : 13.5).fontColor(this.colors.envelopeMuted)
          .lineHeight(this.postal() ? '18fp' : '22fp').letterSpacing('0.4fp')
          .textAlign(this.nocturne() ? TextAlign.Center : TextAlign.Start).maxLines(this.postal() ? 1 : 3)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%').padding({ bottom: this.postal() ? 5 : 0 })
          .borderWidth({ bottom: this.postal() ? 1 : 0 }).borderColor(this.design.glow)
      }
    }.width('100%').padding({ right: this.postal() ? 12 : 0 })
  }

  @Builder
  private hint() {
    Text(this.letter.hintText + (this.postal() ? ' ↗' : '')).fontSize(this.postal() ? 12.5 : 13.5)
      .fontWeight(500).letterSpacing('1fp').fontColor(this.design.hintInk).textAlign(TextAlign.Center)
      .maxLines(this.postal() ? 1 : 2).textOverflow({ overflow: TextOverflow.Ellipsis })
      .constraintSize({ minHeight: this.postal() ? 32 : 42, maxWidth: this.nocturne() ? '100%' : '68%' })
      .padding({ left: this.postal() ? 17 : this.nocturne() ? 26 : 22,
        right: this.postal() ? 17 : this.nocturne() ? 26 : 22, top: 5, bottom: 5 })
      .backgroundColor(this.design.hintFill)
      .border({ width: 1, radius: STARWARD_RADIUS_ROUND, color: this.nocturne() ? '#9EC49B8C' : this.design.hintFill })
  }

  @Builder
  private footer() {
    Row({ space: 8 }) {
      if (this.postal()) {
        Text(this.letter.coverMeta.footer || '星海实寄').fontFamily(this.displayFont).fontSize(11).letterSpacing('1.6fp')
          .fontColor(this.colors.subdued).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      this.hint()
      if (this.letter.variant === 'celadon') {
        Text(this.letter.coverMeta.footer || this.design.literaryName).fontFamily(this.displayFont).fontSize(12)
          .letterSpacing('1.2fp').fontColor(this.colors.subdued).layoutWeight(1).textAlign(TextAlign.End)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }.width('100%').justifyContent(this.nocturne() ? FlexAlign.Center : FlexAlign.SpaceBetween)
  }

  @Builder
  private celadonArt() {
    Row({ space: 14 }) {
      Stack() {
        Stack() {
          NarrativeLetterLandscape({ artWidth: Math.max(0, this.windowWidth() - 18), design: this.design })
          this.coverImage()
        }.width('100%').height('100%').borderRadius(2).clip(true)
      }.width(this.windowWidth()).height(this.windowHeight()).padding(8)
        .backgroundColor(this.design.pillFill).border({ width: 1, radius: 4, color: this.colors.edge })
      Column({ space: 10 }) {
        Column({ space: 10 }) {
          Column().width(1).height(22).backgroundColor(this.design.accent).opacity(0.42)
          Text(this.badge.text).fontFamily(this.displayFont).fontSize(this.badge.fontSize)
            .lineHeight(`${this.badge.lineHeight}fp`).maxFontScale(1).fontColor(this.design.accent)
            .width('100%').textAlign(TextAlign.Center).maxLines(this.badge.maxLines)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }.width(34).padding({ top: 14, bottom: 16 }).border({ width: 1, color: this.design.ornament })
        NarrativeLetterSquareSeal({ title: this.title, seal: this.letter.coverMeta.seal,
          displayFont: this.displayFont, colors: this.colors, diameter: 26 })
      }
    }.width('100%').alignItems(VerticalAlign.Top).justifyContent(FlexAlign.SpaceBetween)
  }

  @Builder
  private arch() {
    Stack() {
      Stack() {
        NarrativeLetterMoon({ design: this.design, diameter: 68, framed: true }).translate({ y: -7 })
        this.coverImage()
      }.width('100%').height('100%').border({ width: 1, color: this.colors.frame,
        radius: { topLeft: 999, topRight: 999, bottomLeft: 4, bottomRight: 4 } }).clip(true)
    }.width(this.archWidth()).height(this.archWidth() * 236 / 186).padding(8)
      .border({ width: 1, color: this.design.ornament,
        radius: { topLeft: 999, topRight: 999, bottomLeft: 4, bottomRight: 4 } }).clip(true)
      .radialGradient({ center: ['50%', '34%'], radius: '75%', colors: [[this.design.sheen, 0], [this.colors.paper, 1]] })
  }

  @Builder
  private portrait() {
    Column() {
      Column({ space: 24 }) {
        if (this.nocturne()) {
          this.arch()
          this.caption()
          this.footer()
        } else {
          this.celadonArt()
          Column() {
            Column().width(36).height(2).backgroundColor(this.design.accent).margin({ bottom: 4 })
            Divider().strokeWidth(1).color(this.colors.edge).margin({ bottom: 18 })
            this.caption()
            Column() { this.footer() }.margin({ top: 28 }).width('100%')
          }.width('100%').alignItems(HorizontalAlign.Start)
        }
      }.width('100%').constraintSize({ minHeight: this.portraitHeight() }).justifyContent(FlexAlign.SpaceBetween)
        .padding({ left: this.sidePadding(), right: this.sidePadding(), top: 38 - this.inset(), bottom: 38 - this.inset() })
        .border({ width: 1, radius: this.nocturne() ? 12 : 7, color: this.nocturne() ? this.colors.frame : this.colors.edge })
    }.width('100%').padding(this.inset()).radialGradient({ center: ['50%', '14%'], radius: '74%',
      colors: [[this.nocturne() ? this.design.sheen : Color.Transparent, 0], [Color.Transparent, 1]] })
  }

  @Builder
  private postalHeading() {
    Row() {
      Column({ space: 7 }) {
        Text(this.letter.coverMeta.badge || '航空邮简').fontColor(this.design.accent).fontSize(10).letterSpacing('1.6fp')
          .constraintSize({ maxWidth: '100%' }).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .padding({ left: 7, right: 7, top: 2, bottom: 2 }).border({ width: 1, radius: 2, color: this.design.ornament })
        Text(this.letter.coverMeta.route || '星海驿站 · 亲启').fontColor(this.colors.subdued).fontSize(11)
          .letterSpacing('0.88fp').width('100%').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ top: 2 })
      Stack({ alignContent: Alignment.TopEnd }) {
        Stack() {
          Stack() {
            NarrativeLetterLandscape({ artWidth: 50, design: this.design, postal: true })
            this.coverImage()
          }.width('100%').height('100%').clip(true)
        }.width(60).height(74).padding(4).backgroundColor(this.design.pillFill)
          .border({ width: 1, color: '#662F4E73', style: BorderStyle.Dashed })
        NarrativeLetterPostmark({ design: this.design, displayFont: this.displayFont, coverMeta: this.letter.coverMeta })
          .position({ x: 0, y: 30 })
      }.width(104).height(82)
    }.width('100%').alignItems(VerticalAlign.Top)
  }

  @Builder
  private postcard() {
    Column() {
      NarrativeLetterAirEdge({ design: this.design })
      Column({ space: this.postalSpace() }) {
        this.postalHeading()
        this.caption()
        this.footer()
      }.width('100%').constraintSize({ minHeight: Math.max(0, this.coverWidth * 0.76 - 9) })
        .padding({ top: this.postalSpace() + 3, right: 17, bottom: this.postalSpace() + 1, left: 19 })
        .justifyContent(FlexAlign.SpaceBetween)
      NarrativeLetterAirEdge({ design: this.design })
    }.width('100%')
  }

  build() {
    if (this.postal()) {
      this.postcard()
    } else {
      this.portrait()
    }
  }
}
