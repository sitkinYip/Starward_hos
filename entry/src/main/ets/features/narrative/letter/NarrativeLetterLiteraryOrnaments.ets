import { PathShape } from '@kit.ArkUI';
import { NarrativeLetterCoverMeta } from '../../../business/NarrativeModels';
import { PostmarkLines, postmarkLines, squareSealGlyph } from './NarrativeLetterCoverText';
import { letterArtPath, NarrativeLetterStar } from './NarrativeLetterOrnaments';
import { LetterColors, LetterDesign } from './NarrativeLetterPalette';

@ComponentV2
export struct NarrativeLetterSquareSeal {
  @Require @Param title: string;
  @Param seal: string = '';
  @Require @Param displayFont: string;
  @Require @Param colors: LetterColors;
  @Require @Param diameter: number;

  build() {
    Text(squareSealGlyph(this.seal, this.title)).fontFamily(this.displayFont).fontSize(this.diameter / 2)
      .maxFontScale(1).fontColor(this.colors.sealInk).textAlign(TextAlign.Center)
      .width(this.diameter).height(this.diameter).backgroundColor(this.colors.seal)
      .border({ width: 1, color: this.colors.sealEdge, radius: 3 }).accessibilityLevel('no')
  }
}

@ComponentV2
export struct NarrativeLetterLandscape {
  @Require @Param artWidth: number;
  @Require @Param design: LetterDesign;
  @Param postal: boolean = false;

  private path(commands: string): string {
    return letterArtPath(commands, this.getUIContext().vp2px(this.artWidth));
  }

  @Builder
  private mountain(commands: string, strength: number) {
    Column().width('100%').height('100%').linearGradient({ direction: GradientDirection.Bottom,
      colors: [[this.design.accent, 0.52], [Color.Transparent, 1]] }).opacity(strength)
      .clipShape(new PathShape({ commands: this.path(commands) }))
  }

  @Builder
  private shore() {
    Path({ width: '100%', height: '100%' }).commands(this.path('M35 89 L40 50 H48 L54 89 Z'))
      .fill(this.design.accent).stroke(Color.Transparent).strokeWidth(0).opacity(0.72)
    Path({ width: '100%', height: '100%' }).commands(this.path('M38 44 H50 V51 H38 Z'))
      .fill(this.design.highlight).stroke(Color.Transparent).strokeWidth(0).opacity(0.8)
    Path({ width: '100%', height: '100%' }).commands(this.path('M0 91 Q25 83 50 91 T100 89 V140 H0 Z'))
      .fill(this.design.accent).stroke(Color.Transparent).strokeWidth(0).opacity(0.22)
    Path({ width: '100%', height: '100%' }).commands(this.path('M0 102 Q27 94 54 102 T100 100 V140 H0 Z'))
      .fill(this.design.accent).stroke(Color.Transparent).strokeWidth(0).opacity(0.34)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Circle().width(this.artWidth * (this.postal ? 0.23 : 0.185)).aspectRatio(1).fill('#CAFFFFFF')
        .position({ x: this.postal ? '58%' : '64%', y: this.postal ? '19%' : '16%' })
      if (this.postal) {
        this.shore()
      } else {
        Column().width(1).height('34%').backgroundColor(this.design.accent).opacity(0.23)
          .position({ x: '13%', y: '13%' })
        this.mountain('M0 77 Q26 59 53 69 T100 63 V140 H0 Z', 0.13)
        this.mountain('M0 92 Q35 77 65 88 T100 82 V140 H0 Z', 0.26)
      }
    }.width('100%').height('100%').clip(true).linearGradient({ direction: GradientDirection.Bottom,
      colors: [[this.postal ? '#E8EEF5' : '#E1EBE6', 0], [this.postal ? '#DCE5EF' : '#D3E3DD', 0.5],
        [this.postal ? '#CFDCE8' : '#EBF0EC', 1]] })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct NarrativeLetterMoon {
  @Require @Param design: LetterDesign;
  @Require @Param diameter: number;
  @Param framed: boolean = false;

  build() {
    Stack() {
      if (this.framed) {
        Circle().width('99%').height('99%').fill(Color.Transparent).stroke(this.design.accent)
          .strokeWidth(1).opacity(0.22)
        Column({ space: 2 }) {
          Column().width(1).height(19).backgroundColor(this.design.accent).opacity(0.34)
          Circle().width(4).height(4).fill(this.design.accent).opacity(0.72)
        }.position({ x: this.diameter / 2 - 2, y: this.diameter + 7 })
      }
      Path({ width: this.diameter, height: this.diameter })
        .commands(letterArtPath('M61 19 C20 19 20 81 61 81', this.getUIContext().vp2px(this.diameter)))
        .fill(Color.Transparent).stroke(this.design.highlight).strokeWidth(this.framed ? 1.25 : 1.1)
        .strokeLineCap(LineCapStyle.Round)
      NarrativeLetterStar({ diameter: this.diameter * 0.2, tint: this.design.accent })
        .position({ x: '64%', y: '24%' })
    }.width(this.diameter).height(this.diameter).hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct NarrativeLetterPostmark {
  @Require @Param design: LetterDesign;
  @Require @Param displayFont: string;
  @Require @Param coverMeta: NarrativeLetterCoverMeta;
  @Param watermark: boolean = false;

  @Computed
  get lines(): PostmarkLines { return postmarkLines(this.coverMeta); }

  build() {
    Stack() {
      Circle().width(52).height(52).fill(Color.Transparent).stroke(this.design.accent).strokeWidth(1)
      Circle().width(40).height(40).fill(Color.Transparent).stroke(this.design.accent).strokeWidth(0.7)
        .strokeDashArray([2, 1.5])
      Column({ space: 3 }) {
        Text(this.lines.top).fontFamily(this.displayFont).fontSize(6.5).maxFontScale(1).letterSpacing(1)
          .width(32).height(9).textAlign(TextAlign.Center).fontColor(this.design.accent)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).clip(true)
        Text(this.lines.center).fontFamily('monospace').fontSize(5.8).maxFontScale(1).letterSpacing(0.75)
          .width(38).height(10).textAlign(TextAlign.Center).fontColor(this.design.accent)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).clip(true)
          .borderWidth({ top: 0.7, bottom: 0.7 }).borderColor(this.design.accent)
        Text(this.lines.bottom).fontFamily(this.displayFont).fontSize(6).maxFontScale(1).letterSpacing(1)
          .width(32).height(9).textAlign(TextAlign.Center).fontColor(this.design.accent)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).clip(true)
      }
    }.width(52).height(52).rotate({ angle: this.watermark ? 8 : -11 })
      .scale({ x: this.watermark ? 0.86 : 1, y: this.watermark ? 0.86 : 1 }).opacity(this.watermark ? 0.28 : 0.48)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct NarrativeLetterAirEdge {
  @Require @Param design: LetterDesign;

  @Builder
  private stripe(tint: string) {
    Stack() {
      Polygon({ width: 13, height: 3.5 }).points([[0, 3.5], [3.5, 0], [13, 0], [9.5, 3.5]]).fill(tint)
    }.layoutWeight(1).height(3.5)
  }

  build() {
    Row() {
      ForEach([0, 1, 2, 3, 4, 5, 6, 7, 8], () => {
        this.stripe(this.design.highlight)
        this.stripe(this.design.accent)
      }, (index: number) => index.toString())
    }.width('100%').height(3.5).clip(true).opacity(0.68)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}
