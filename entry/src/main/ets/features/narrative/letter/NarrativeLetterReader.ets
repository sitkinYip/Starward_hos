import { curves, MeasureUtils } from '@kit.ArkUI';
import { NarrativeLetter } from '../../../business/NarrativeModels';
import { QuestionImageCache } from '../../../platform/media/QuestionImageCache';
import { LetterColumn, letterRuleOffsets, LetterSegment, letterVerticalColumns } from '../NarrativeLetterPagination';
import { NarrativeLetterController } from './NarrativeLetterController';
import { NarrativeLetterBezel, NarrativeLetterOrbitEtching } from './NarrativeLetterOrnaments';
import { NarrativeLetterLiteraryPaper, NarrativeLetterPaperHeader, NarrativeLetterVoiceFooter } from './NarrativeLetterPaper';
import { FONT, LINE, LetterColors, LetterDesign, letterColors, PARAGRAPH_GAP, TURN_MS, VERTICAL_CARET_HEIGHT, VERTICAL_CARET_WIDTH,
  VERTICAL_COLUMN, VERTICAL_LETTER, VERTICAL_PARAGRAPH_GAP } from './NarrativeLetterPalette';
import { LETTER_TITLE_ID, NarrativeLetterCurl, NarrativeLetterImage } from './NarrativeLetterSubcomponents';

@ComponentV2
export struct NarrativeLetterReader {
  @Require @Param controller: NarrativeLetterController;
  @Require @Param letter: NarrativeLetter;
  @Require @Param ownerKey: string;
  @Require @Param imageCache: QuestionImageCache;
  @Require @Param title: string;
  @Require @Param displayFont: string;
  @Require @Param reducedMotion: boolean;
  @Local private paperWidth: number = 0;
  @Local private paperHeight: number = 0;

  @Monitor('displayFont')
  textLayoutChanged(): void { this.repaginate(); }

  @Computed
  get design(): LetterDesign | undefined { return this.colors().design; }

  private colors(): LetterColors { return letterColors(this.letter.variant); }
  private classical(): boolean { return this.letter.variant === 'classical'; }
  private editorial(): boolean { return this.letter.variant === 'editorial'; }
  private golden(): boolean { return this.letter.variant === 'celestial'; }

  private bodyFont(): string {
    return this.letter.variant === 'aurora' || this.editorial() ? 'sans-serif' : this.displayFont;
  }

  private signature(segment: LetterSegment): boolean {
    return this.design?.literaryName !== undefined && this.letter.paragraphs[segment.paragraph]?.align === 'bottom';
  }

  private bodySize(segment: LetterSegment): number { return this.signature(segment) ? 14 : this.design?.bodySize ?? FONT; }
  private bodyLine(): number { return this.design?.bodyLine ?? LINE; }
  private paragraphGap(): number { return this.design?.paragraphGap ?? PARAGRAPH_GAP; }
  private lineHeightVp(): number {
    return this.design?.literaryName !== undefined ? this.fontVp(this.bodyLine()) : this.bodyLine();
  }
  private bodySpacing(segment: LetterSegment): string {
    if (this.design?.literaryName === undefined) { return '0fp'; }
    return this.signature(segment) ? '0.84fp' : '0.56fp';
  }

  private bodyInk(segment: LetterSegment): string {
    if (!this.signature(segment)) { return this.colors().ink; }
    return this.letter.variant === 'postmark' ? this.design?.accent ?? this.colors().ink : this.colors().subdued;
  }

  private sheetPadding(): Padding {
    switch (this.letter.variant) {
      case 'celadon': return { top: 27, bottom: 17, left: 23, right: 27 };
      case 'nocturne': return { top: 27, bottom: 17, left: 24, right: 24 };
      case 'postmark': return { top: 23, bottom: 15, left: 33, right: 21 };
      case 'editorial': return { top: 31, bottom: 19, left: 40, right: 25 };
      case 'celestial': return { top: 37, bottom: 26, left: 35, right: 35 };
      default: return { top: 27, bottom: 19, left: 25, right: 25 };
    }
  }

  private paperImage(): string {
    return this.letter.backgroundImages[this.controller.backgroundIndex] || this.letter.pageBackgroundUrl;
  }

  private startTurnMotion(): void {
    this.getUIContext().animateTo({ duration: TURN_MS, curve: curves.cubicBezierCurve(0.2, 0.68, 0.22, 1) },
      () => this.controller.markTurnStarted());
  }

  private finishSwipe(event: GestureEvent): void {
    const primary: number = this.classical() ? event.offsetX : event.offsetY;
    const cross: number = this.classical() ? event.offsetY : event.offsetX;
    const threshold: number = Math.min(96, Math.max(48, (this.classical() ? this.paperWidth : this.paperHeight) * 0.12));
    if (Math.abs(primary) >= threshold && Math.abs(primary) > Math.abs(cross) * 1.15) {
      this.controller.manualTurn(primary < 0 ? 1 : -1);
    }
  }

  private displayAlign(segment: LetterSegment): TextAlign {
    const alignment = this.letter.paragraphs[segment.paragraph]?.align;
    if (alignment === 'center') { return TextAlign.Center; }
    return alignment === 'right' || alignment === 'bottom' ? TextAlign.End : TextAlign.Start;
  }

  private fontVp(value: number): number {
    const context = this.getUIContext();
    return context.px2vp(context.fp2px(value));
  }

  private verticalColumns(content: string, caret: boolean = false): LetterColumn[] {
    return letterVerticalColumns(content, this.controller.bodyHeight, this.fontVp(VERTICAL_LETTER),
      this.fontVp(VERTICAL_CARET_HEIGHT), caret);
  }

  private measure(utility: MeasureUtils, segment: LetterSegment): number {
    const content: string = this.controller.segmentText(segment);
    if (this.classical()) { return this.verticalColumns(content).length * this.fontVp(VERTICAL_COLUMN); }
    const size = utility.measureTextSize({ textContent: content || '田', constraintWidth: this.controller.bodyWidth,
      fontSize: this.bodySize(segment), lineHeight: this.lineHeightVp(), letterSpacing: this.bodySpacing(segment),
      fontFamily: this.bodyFont(), wordBreak: WordBreak.BREAK_WORD });
    const height: number = Number(size?.height);
    return Number.isFinite(height) && height > 0 ? this.getUIContext().px2vp(height) : this.fontVp(this.bodyLine());
  }

  private repaginate(): void {
    if (!this.controller.opened || this.controller.bodyWidth <= 0 || this.controller.bodyHeight <= 0) { return; }
    const utility: MeasureUtils = this.getUIContext().getMeasureUtils();
    const limit: number = this.classical() ? this.controller.bodyWidth : this.controller.bodyHeight;
    const gap: number = this.classical() ? VERTICAL_PARAGRAPH_GAP : this.fontVp(this.paragraphGap());
    this.controller.paginate(limit, gap, (segment: LetterSegment) => this.measure(utility, segment));
  }

  private bodyChanged(area: Area): void {
    const width: number = Number(area.width);
    const height: number = Number(area.height);
    if (this.controller.resizeBody(width, height)) { this.repaginate(); }
  }

  private readerTransition(): TransitionEffect {
    return this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.asymmetric(
      TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 42 }))
        .combine(TransitionEffect.scale({ x: 0.94, y: 0.94 }))
        .animation({ duration: 650, curve: curves.cubicBezierCurve(0.18, 0.8, 0.25, 1) }),
      TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 20 }))
        .combine(TransitionEffect.scale({ x: 0.97, y: 0.97 }))
        .animation({ duration: 240, curve: Curve.EaseIn }));
  }

  @Builder
  private paperHeader() {
    Column() {
      Text(this.letter.variant.toUpperCase() + ' LETTER').fontSize(12).fontFamily('monospace')
        .fontWeight(600).lineHeight('14.4fp').letterSpacing('1.68fp')
        .fontColor(this.letter.variant === 'magic' ? $r('app.color.narrative_magic_eyebrow') :
          $r('app.color.narrative_warm_eyebrow'))
      if (this.title.length > 0) {
        Text(this.title).id(LETTER_TITLE_ID).fontFamily(this.displayFont).fontWeight(500)
          .fontSize(32).lineHeight('32fp').letterSpacing('-1.12fp').fontColor(this.colors().ink)
          .lineBreakStrategy(LineBreakStrategy.BALANCED).margin({ top: 12 }).maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      if (this.letter.description.length > 0) {
        Text(this.letter.description).fontSize(16).lineHeight('24fp').fontColor(this.colors().subdued)
          .margin({ top: 12 }).maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }.width('100%').alignItems(HorizontalAlign.Start).padding({ bottom: 26 })
      .borderWidth({ bottom: 1 }).borderColor(this.letter.variant === 'magic' ? '#337FBCAF' : '#2E413829')
  }

  @Builder
  private horizontalParagraph(segment: LetterSegment, current: boolean) {
    Text() {
      Span(this.controller.visibleText(segment))
      if (current && this.controller.showCursor(segment)) {
        Span('▏').fontColor(this.controller.caretVisible ? (this.design?.accent ?? this.colors().ink) : Color.Transparent)
      }
    }.id('narrative-letter-paragraph-' + segment.paragraph + '-' + segment.start)
      .width('100%').constraintSize({ minHeight: this.lineHeightVp() }).fontFamily(this.bodyFont())
      .fontSize(this.bodySize(segment)).lineHeight(`${this.bodyLine()}fp`).letterSpacing(this.bodySpacing(segment))
      .fontColor(this.bodyInk(segment)).textAlign(this.displayAlign(segment)).wordBreak(WordBreak.BREAK_WORD)
  }

  @Builder
  private verticalParagraph(segment: LetterSegment, current: boolean) {
    Row() {
      ForEach(this.verticalColumns(this.controller.visibleText(segment), current && this.controller.showCursor(segment)),
        (column: LetterColumn, index: number) => {
          Column() {
            if (column.text.length > 0) {
              // 随包字体的 OpenType 竖排替换保持标点直立。
              Text(column.text).id('narrative-letter-column-' + segment.paragraph + '-' + segment.start + '-' + index)
                .fontFamily(this.displayFont).fontSize(FONT).lineHeight('19.04fp').fontFeature('"vert" on')
                .width('100%').textAlign(TextAlign.Center).textDirection(TextDirection.LTR).fontColor(this.colors().ink)
                .accessibilityText(column.text.replace(/\n/g, ''))
            } else if (!column.caret) {
              Blank().height(this.fontVp(VERTICAL_LETTER)).accessibilityLevel('no')
            }
            if (column.caret) {
              Column().id('narrative-letter-vertical-caret')
                .width(this.fontVp(VERTICAL_CARET_WIDTH)).height(this.fontVp(VERTICAL_CARET_HEIGHT))
                .backgroundColor(this.colors().ink).opacity(this.controller.caretVisible ? 1 : 0).accessibilityLevel('no')
            }
          }.width(this.fontVp(VERTICAL_COLUMN)).height('100%').justifyContent(
            this.displayAlign(segment) === TextAlign.Center ? FlexAlign.Center :
              this.displayAlign(segment) === TextAlign.End ? FlexAlign.End : FlexAlign.Start)
        }, (column: LetterColumn, index: number) => index + ':' + column.text + ':' + column.caret)
    }.height('100%').direction(Direction.Rtl).justifyContent(FlexAlign.Start)
  }

  @Builder
  private paperBody(current: boolean) {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.letter.variant === 'postmark') {
        ForEach(letterRuleOffsets(this.controller.bodyHeight, this.fontVp(this.bodyLine())), (offset: number) => {
          Divider().width('100%').strokeWidth(0.7).color(this.colors().frame).opacity(0.5)
            .position({ x: 0, y: offset - 0.7 }).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        }, (offset: number) => offset.toString())
      }
      if (this.classical()) {
        Row({ space: VERTICAL_PARAGRAPH_GAP }) {
          ForEach(this.controller.pages[current ? this.controller.pageIndex : this.controller.previousPage] ?? [], (segment: LetterSegment) => {
            this.verticalParagraph(segment, current)
          }, (segment: LetterSegment) => segment.paragraph + ':' + segment.start + ':' + segment.end)
        }.width('100%').height('100%').direction(Direction.Rtl).justifyContent(FlexAlign.Start)
      } else {
        Column({ space: this.fontVp(this.paragraphGap()) }) {
          ForEach(this.controller.pages[current ? this.controller.pageIndex : this.controller.previousPage] ?? [], (segment: LetterSegment) => {
            this.horizontalParagraph(segment, current)
          }, (segment: LetterSegment) => segment.paragraph + ':' + segment.start + ':' + segment.end)
        }.width('100%').alignItems(HorizontalAlign.Start)
      }
    }.width('100%').layoutWeight(1).clip(true)
      .onAreaChange((_previous: Area, area: Area) => { if (current) { this.bodyChanged(area); } })
  }

  @Builder
  private sheet(current: boolean) {
    if (this.design !== undefined) {
      this.designedSheet(current, this.design)
    } else {
      this.legacySheet(current)
    }
  }

  @Builder
  private legacySheet(current: boolean) {
    Stack() {
      if (this.paperImage().length > 0 && this.ownerKey.length > 0) {
        NarrativeLetterImage({ source: this.paperImage(), ownerKey: this.ownerKey, imageCache: this.imageCache,
          imageOpacity: 0.18, reducedMotion: this.reducedMotion })
      }
      Column().width('100%').height('100%').padding(12)
        .overlay(this.paperFrame(), { align: Alignment.Center })
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      Column() {
        this.paperHeader()
        Column() {
          this.paperBody(current)
        }.width('100%').layoutWeight(1).padding({ top: 30, bottom: 16 })
      }.width('100%').height('100%').padding({ top: 48, bottom: 32, left: 30, right: 30 })
    }.width('100%').height('100%').backgroundColor(this.colors().paper)
      .border({ width: 1, color: this.colors().edge }).clip(true)
  }

  @Builder
  private designedSheet(current: boolean, design: LetterDesign) {
    Stack() {
      if (this.paperImage().length > 0 && this.ownerKey.length > 0) {
        NarrativeLetterImage({ source: this.paperImage(), ownerKey: this.ownerKey, imageCache: this.imageCache,
          imageOpacity: design.paperImageOpacity, reducedMotion: this.reducedMotion })
      }
      if (design.literaryName !== undefined) {
        NarrativeLetterLiteraryPaper({ variant: this.letter.variant, colors: this.colors(), design: design })
      } else if (this.editorial()) {
        Column().width('100%').height('100%').linearGradient({ direction: GradientDirection.Bottom,
          colors: [[Color.Transparent, 0], [Color.Transparent, 0.65], [design.sheen, 1]] })
          .opacity(0.44).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        Column() {
          Column().width('100%').height('100%').borderWidth({ left: 1 }).borderColor(this.colors().frame)
        }.width('100%').height('100%').padding({ left: 19, top: 22, bottom: 22 })
          .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
      } else {
        Column().width('100%').height('100%').radialGradient({ center: ['50%', '13%'], radius: '78%',
          colors: [[design.sheen, 0], [Color.Transparent, 0.88]] })
          .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        if (this.golden() && this.paperWidth > 0) {
          NarrativeLetterOrbitEtching({ diameter: this.paperWidth, tint: design.ornament })
        }
        NarrativeLetterBezel({ design: design, frame: this.colors().frame, golden: this.golden(), inset: 7 })
      }
      Column() {
        NarrativeLetterPaperHeader({ variant: this.letter.variant, title: this.title, description: this.letter.description,
          coverMeta: this.letter.coverMeta, displayFont: this.displayFont, colors: this.colors(), design: design })
        Column() {
          this.paperBody(current)
        }.width('100%').layoutWeight(1).padding({ top: this.letter.variant === 'postmark' ? 12 :
          design.literaryName !== undefined ? 34 : 23, bottom: design.literaryName !== undefined ? 10 : 12 })
        // 伴读提示预留同样的高度，段落配音结束时不触发重新分页。
        NarrativeLetterVoiceFooter({ variant: this.letter.variant, design: design, textColor: this.colors().subdued,
          active: this.controller.voicePlaying && this.ownerKey.length > 0 })
      }.width('100%').height('100%').padding(this.sheetPadding())
    }.width('100%').height('100%').backgroundColor(this.colors().paper)
      .border({ width: 1, radius: design.paperRadius, color: this.colors().edge }).clip(true)
  }

  @Builder
  private paperFrame() {
    Column().width('100%').height('100%').border({ width: 1, color: this.colors().frame })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
  }

  build() {
    Stack() {
      if (this.design === undefined) {
        Column().width('100%').height('100%').backgroundColor(this.colors().paper)
          .border({ width: 1, color: this.colors().edge }).opacity(0.74)
          .translate({ x: -7, y: 5 }).rotate({ angle: -0.28 }).hitTestBehavior(HitTestMode.None)
        Column().width('100%').height('100%').backgroundColor(this.colors().paper)
          .border({ width: 1, color: this.colors().edge })
          .translate({ x: 9, y: 10 }).rotate({ angle: 0.35 }).hitTestBehavior(HitTestMode.None)
      }
      Stack() {
        this.sheet(true)
      }.id('narrative-letter-paper').width('100%').height('100%')
        .onAreaChange((_previous: Area, area: Area) => {
          this.paperWidth = Number(area.width);
          this.paperHeight = Number(area.height);
        })
        .accessibilityDescription(this.controller.pages.length <= 1 ? '' : this.controller.canTurn() ?
          (this.classical() ? '可左右滑动翻页。' : '可上下滑动翻页。') : '打字完成或显示全文后可以翻页。')
        .gesture(PanGesture({ fingers: 1, direction: this.classical() ? PanDirection.Horizontal : PanDirection.Vertical,
          distance: 12 }).onActionEnd((event: GestureEvent) => this.finishSwipe(event)))
      if (this.controller.previousPage >= 0) {
        Stack() {
          this.sheet(false)
        }.id('narrative-letter-turning').width('100%').height('100%')
          .rotate({ x: this.classical() ? 0 : 1, y: this.classical() ? 1 : 0, perspective: 1200,
            angle: this.controller.turnMotion ? this.controller.turnDirection * (this.classical() ? -28 : 28) : 0 })
          .translate({ x: this.controller.turnMotion && this.classical() ? this.controller.turnDirection * -this.controller.bodyWidth : 0,
            y: this.controller.turnMotion && !this.classical() ? this.controller.turnDirection * -this.controller.bodyHeight : 0 })
          .opacity(this.controller.turnMotion ? 0 : 1).hitTestBehavior(HitTestMode.None)
          .accessibilityLevel('no-hide-descendants').onAppear(() => this.startTurnMotion())
        if (!this.reducedMotion && this.paperWidth > 0 && this.paperHeight > 0) {
          NarrativeLetterCurl({ paper: this.colors().paper, horizontal: this.classical(), turnSign: this.controller.turnDirection,
            sheetWidth: this.paperWidth, sheetHeight: this.paperHeight })
        }
      }
    }.width('100%').layoutWeight(1).transition(this.readerTransition())
  }
}
