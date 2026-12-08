import { curves, MeasureUtils } from '@kit.ArkUI';
import { NarrativeLetter } from '../../../business/NarrativeModels';
import { QuestionImageCache } from '../../../platform/media/QuestionImageCache';
import { LetterColumn, LetterSegment, letterVerticalColumns } from '../NarrativeLetterPagination';
import { NarrativeLetterController } from './NarrativeLetterController';
import { FONT, LINE, LetterColors, letterColors, PARAGRAPH_GAP, TURN_MS, VERTICAL_CARET_HEIGHT, VERTICAL_CARET_WIDTH,
  VERTICAL_COLUMN, VERTICAL_LETTER, VERTICAL_PARAGRAPH_GAP } from './NarrativeLetterPalette';
import { NarrativeLetterCurl, NarrativeLetterImage } from './NarrativeLetterSubcomponents';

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

  private colors(): LetterColors { return letterColors(this.letter.variant); }
  private classical(): boolean { return this.letter.variant === 'classical'; }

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
      fontSize: FONT, lineHeight: LINE, fontFamily: this.displayFont, wordBreak: WordBreak.BREAK_WORD });
    const height: number = Number(size?.height);
    return Number.isFinite(height) && height > 0 ? this.getUIContext().px2vp(height) : this.fontVp(LINE);
  }

  private repaginate(): void {
    if (!this.controller.opened || this.controller.bodyWidth <= 0 || this.controller.bodyHeight <= 0) { return; }
    const utility: MeasureUtils = this.getUIContext().getMeasureUtils();
    const limit: number = this.classical() ? this.controller.bodyWidth : this.controller.bodyHeight;
    const gap: number = this.classical() ? VERTICAL_PARAGRAPH_GAP : this.fontVp(PARAGRAPH_GAP);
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
        Text(this.title).id('narrative-letter-title').fontFamily(this.displayFont).fontWeight(500)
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
        Span('▏').fontColor(this.controller.caretVisible ? this.colors().ink : Color.Transparent)
      }
    }.id('narrative-letter-paragraph-' + segment.paragraph + '-' + segment.start)
      .width('100%').constraintSize({ minHeight: LINE }).fontFamily(this.displayFont)
      .fontSize(FONT).lineHeight('32.3fp').fontColor(this.colors().ink)
      .textAlign(this.displayAlign(segment)).wordBreak(WordBreak.BREAK_WORD)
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
      if (this.classical()) {
        Row({ space: VERTICAL_PARAGRAPH_GAP }) {
          ForEach(this.controller.pages[current ? this.controller.pageIndex : this.controller.previousPage] ?? [], (segment: LetterSegment) => {
            this.verticalParagraph(segment, current)
          }, (segment: LetterSegment) => segment.paragraph + ':' + segment.start + ':' + segment.end)
        }.width('100%').height('100%').direction(Direction.Rtl).justifyContent(FlexAlign.Start)
      } else {
        Column({ space: this.fontVp(PARAGRAPH_GAP) }) {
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
  private paperFrame() {
    Column().width('100%').height('100%').border({ width: 1, color: this.colors().frame })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
  }

  build() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor(this.colors().paper)
        .border({ width: 1, color: this.colors().edge }).opacity(0.74)
        .translate({ x: -7, y: 5 }).rotate({ angle: -0.28 }).hitTestBehavior(HitTestMode.None)
      Column().width('100%').height('100%').backgroundColor(this.colors().paper)
        .border({ width: 1, color: this.colors().edge })
        .translate({ x: 9, y: 10 }).rotate({ angle: 0.35 }).hitTestBehavior(HitTestMode.None)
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
