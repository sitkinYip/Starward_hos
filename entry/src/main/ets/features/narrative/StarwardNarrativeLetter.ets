import { curves, LengthMetrics } from '@kit.ArkUI';
import { NarrativeLetter } from '../../business/NarrativeModels';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { NarrativeLetterController, splitCodePoints } from './letter/NarrativeLetterController';
import { NarrativeLetterControls, NarrativeLetterPill } from './letter/NarrativeLetterControls';
import { NarrativeLetterCover } from './letter/NarrativeLetterCover';
import { NarrativeLetterLiterarySky, NarrativeLetterNightSky } from './letter/NarrativeLetterOrnaments';
import { LetterColors, LetterDesign, letterColors, LETTER_TOUCH_SIZE } from './letter/NarrativeLetterPalette';
import { NarrativeLetterReader } from './letter/NarrativeLetterReader';
import { LETTER_AUDIO_ID, LETTER_CONTROLS_ID, LETTER_OPEN_ID, LETTER_PAGE_COUNT_ID,
  NarrativeLetterControl, NarrativeLetterImage, NarrativeMusicPulse } from './letter/NarrativeLetterSubcomponents';
import { starwardShadow, starwardTextShadow } from '../../ui/core/StarwardLighting';

const COVER_VIEWPORT_PADDING = 12;

/** 原生信件的封面、阅读会话和操作。 */
@ComponentV2
export struct StarwardNarrativeLetter {
  @Require @Param letter: NarrativeLetter;
  @Require @Param ownerKey: string;
  @Param title: string = '';
  @Param displayFont: string = 'serif';
  @Param reducedMotion: boolean = true;
  @Param foreground: boolean = true;
  @Param topInset: number = 0;
  @Param bottomInset: number = 0;
  @Event returnToQuest: () => void = () => {};
  @Local private controller: NarrativeLetterController = new NarrativeLetterController();
  @Local private sceneWidth: number = 388;
  @Local private sceneHeight: number = 0;
  private readonly imageCache = new QuestionImageCache(() => this.assetOwner());

  aboutToAppear(): void {
    this.controller.appear(this.letter, this.ownerKey, this.foreground, this.reducedMotion);
  }

  aboutToDisappear(): void {
    this.controller.disappear();
    this.imageCache.clear();
  }

  @Monitor('ownerKey', 'letter')
  letterChanged(): void {
    this.controller.reset(this.letter, this.ownerKey, this.foreground, this.reducedMotion);
    this.imageCache.validateOwner();
  }

  @Monitor('foreground')
  foregroundChanged(): void {
    this.imageCache.validateOwner();
    this.controller.setForeground(this.foreground);
  }

  @Monitor('reducedMotion')
  motionChanged(): void { this.controller.setReducedMotion(this.reducedMotion); }

  @Computed
  get design(): LetterDesign | undefined { return this.colors().design; }

  private colors(): LetterColors { return letterColors(this.letter.variant); }
  private classical(): boolean { return this.letter.variant === 'classical'; }
  private editorial(): boolean { return this.letter.variant === 'editorial'; }
  private assetOwner(): string { return this.foreground ? this.ownerKey : ''; }

  private envelopeWidth(): number { return Math.min(580, Math.max(160, this.sceneWidth - 42)); }

  private envelopeHeight(): number { return this.envelopeWidth() / (this.classical() ? 1.9 : 1.58); }

  private envelopeSeal(): string {
    return splitCodePoints(this.title || this.letter.hintText)[0] || '✦';
  }

  private envelopeCaptionShadow(title: boolean = false): ShadowOptions {
    let color: ResourceColor = Color.Transparent;
    if (this.letter.variant === 'magic') { color = title ? '#EF081411' : '#E9D6C8A8'; }
    if (this.classical()) { color = title ? '#E944231E' : '#90D6C8A8'; }
    return starwardTextShadow(this.getUIContext(), { color: color, radiusVp: title ? 3 : 2.4, offsetYVp: title ? 1 : 0 });
  }

  private controlOutline(panel: boolean = false): string {
    if (this.classical()) { return panel ? '#5A382F' : '#6F4239'; }
    if (this.letter.variant === 'magic') { return panel ? '#455E54' : '#53766C'; }
    return panel ? '#615841' : '#746746';
  }

  private envelopeTransition(): TransitionEffect {
    return this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.asymmetric(
      TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 28 }))
        .combine(TransitionEffect.rotate({ angle: -1.5 }))
        .animation({ duration: 700, curve: curves.cubicBezierCurve(0.2, 0.75, 0.25, 1) }),
      TransitionEffect.IDENTITY);
  }

  @Builder
  private envelope() {
    Button({ type: ButtonType.Normal }) {
      Stack() {
        Polygon({ width: this.envelopeWidth(), height: this.envelopeHeight() * 0.66 })
          .points([[0, this.envelopeHeight() * 0.66], [this.envelopeWidth() / 2, this.envelopeHeight() * 0.17],
            [this.envelopeWidth(), this.envelopeHeight() * 0.66]])
          .fill(this.colors().fold).position({ x: 0, y: this.envelopeHeight() * 0.34 }).hitTestBehavior(HitTestMode.None)
        Polygon({ width: this.envelopeWidth(), height: this.envelopeHeight() * 0.58 })
          .points([[0, 0], [this.envelopeWidth(), 0], [this.envelopeWidth() / 2, this.envelopeHeight() * 0.58]])
          .fill(this.colors().flap).position({ x: 0, y: 0 }).hitTestBehavior(HitTestMode.None)
        Column({ space: 7 }) {
          Stack() {
            Column().width(104).height(104).borderRadius(52).radialGradient({ center: ['50%', '50%'], radius: 52,
              colors: [[this.letter.variant === 'magic' ? '#6B59BEAB' : '#5946241E', 0.53],
                [Color.Transparent, 1]] }).position({ x: -16, y: -16 }).hitTestBehavior(HitTestMode.None)
            Circle({ width: 72, height: 72 }).fill(this.colors().seal).stroke(this.colors().sealEdge).strokeWidth(2)
            Circle({ width: 64, height: 64 }).fill(Color.Transparent).stroke(this.colors().sealEdge).strokeWidth(1)
            Text(this.envelopeSeal()).fontFamily(this.displayFont).fontSize(28).fontColor(this.colors().sealInk)
          }.width(72).height(72).margin({ bottom: 8 }).accessibilityLevel('no-hide-descendants')
          Text(this.title || '一封未署名的来信').fontFamily(this.displayFont).fontSize(22)
            .fontColor(this.letter.variant === 'magic' ? '#F0FAF4' : this.colors().envelopeInk)
            .textShadow(this.envelopeCaptionShadow(true))
            .textAlign(TextAlign.Center).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.letter.description.length > 0) {
            Text(this.letter.description).fontSize(13).textAlign(TextAlign.Center)
              .fontColor(this.letter.variant === 'magic' ? '#183A34' : this.colors().envelopeMuted)
              .textShadow(this.envelopeCaptionShadow())
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }.width('100%').padding({ left: 20, right: 20, bottom: 11 })
        Text(this.letter.hintText).fontSize(11).fontFamily('monospace')
          .fontColor(this.letter.variant === 'magic' ? '#183A34' : this.colors().envelopeMuted)
          .textShadow(this.envelopeCaptionShadow())
          .letterSpacing('0.88fp').position({ right: 20, bottom: 17 })
      }.width('100%').height('100%')
    }.id(LETTER_OPEN_ID).width(this.envelopeWidth()).height(this.envelopeHeight()).padding(0)
      .borderRadius(0).backgroundColor(this.colors().envelope)
      .border({ width: 1, color: this.classical() ? '#D9AF76' : this.letter.variant === 'magic' ? '#4D8D82' : '#958568' })
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: 54, offsetYVp: 20, color: '#7A000000' })).clip(true)
      .accessibilityText(this.title || '一封未署名的来信').accessibilityDescription(this.letter.hintText)
      .onClick(() => this.controller.open()).transition(this.envelopeTransition())
  }

  @Builder
  private musicButton() {
    Stack() {
      if (this.controller.musicState === 'playing' && this.foreground && !this.reducedMotion) {
        NarrativeMusicPulse()
      }
      Button(this.controller.musicState === 'playing' ? 'Ⅱ' : '♪', { type: ButtonType.Circle })
        .id(LETTER_AUDIO_ID).width(48).height(48).backgroundColor('#E011120F')
        .fontColor('#D9C98F').fontSize(19).border({ width: 1, color: '#665B3E' })
        .accessibilityText(this.controller.musicState === 'playing' || this.controller.musicState === 'loading' ? '暂停' : '播放')
        .onClick(() => this.controller.toggleMusic())
    }.width(48).height(48)
  }

  @Builder
  private controls() {
    Column({ space: 8 }) {
      if (this.controller.pages.length > 1) {
        Flex({ justifyContent: FlexAlign.SpaceBetween, alignItems: ItemAlign.Center, wrap: FlexWrap.Wrap,
          space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(4) } }) {
          NarrativeLetterControl({ controlId: 'narrative-letter-previous', label: '上一页',
            available: this.controller.canTurn() && this.controller.pageIndex > 0, strokeTint: this.controlOutline(),
            action: () => this.controller.manualTurn(-1) })
          Text((this.controller.pageIndex + 1) + ' / ' + this.controller.pages.length).id(LETTER_PAGE_COUNT_ID)
            .fontSize(12).fontFamily('monospace').fontColor('#AAA79F').textAlign(TextAlign.Center)
            .accessibilityText('第 ' + (this.controller.pageIndex + 1) + ' 页，共 ' + this.controller.pages.length + ' 页')
          NarrativeLetterControl({ controlId: 'narrative-letter-next', label: '下一页',
            available: this.controller.canTurn() && this.controller.pageIndex + 1 < this.controller.pages.length, strokeTint: this.controlOutline(),
            action: () => this.controller.manualTurn(1) })
        }.width('100%')
      }
      Flex({ justifyContent: FlexAlign.SpaceBetween, alignItems: ItemAlign.Center, wrap: FlexWrap.Wrap,
        space: { main: LengthMetrics.vp(6), cross: LengthMetrics.vp(4) } }) {
        if (!this.controller.finished) {
          NarrativeLetterControl({ controlId: 'narrative-letter-show-all', label: '显示全文',
            strokeTint: this.controlOutline(), action: () => this.controller.skipTyping() })
        }
        Row({ space: 8 }) {
          NarrativeLetterControl({ controlId: 'narrative-letter-close', label: '收起信件',
            strokeTint: this.controlOutline(), action: () => this.controller.close() })
          if (!this.controller.finished && this.letter.mainAudioUrl.length > 0) { this.musicButton() }
        }
        if (this.controller.finished && this.letter.mainAudioUrl.length > 0) { this.musicButton() }
      }.width('100%')
    }.id(LETTER_CONTROLS_ID).width('100%').padding({ left: 10, right: 10, top: 9, bottom: 9 })
      .backgroundColor('#C70E0F0C').border({ width: 1, color: this.controlOutline(true) })
  }

  @Builder
  private designedScene(design: LetterDesign) {
    if (design.literaryName !== undefined) {
      NarrativeLetterLiterarySky({ variant: this.letter.variant })
    } else if (this.editorial()) {
      Column().width('100%').height('100%').linearGradient({ direction: GradientDirection.Bottom,
        colors: [[this.colors().canvas, 0], ['#EDF2FA', 0.57], [this.colors().canvas, 1]] })
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
    } else {
      if (this.letter.pageBackgroundUrl.length > 0 && this.assetOwner().length > 0) {
        NarrativeLetterImage({ source: this.letter.pageBackgroundUrl, ownerKey: this.assetOwner(),
          imageCache: this.imageCache, reducedMotion: this.reducedMotion, imageOpacity: 0.13 })
      }
      NarrativeLetterNightSky({ design: design })
    }
    if (this.controller.opened) {
      Column({ space: 12 }) {
        Column() {
          NarrativeLetterReader({ controller: this.controller, letter: this.letter, ownerKey: this.assetOwner(),
            imageCache: this.imageCache, title: this.title, displayFont: this.displayFont, reducedMotion: this.reducedMotion })
        }.width('100%').layoutWeight(1).padding({ left: this.editorial() ? design.readerGutter : 0,
          right: this.editorial() ? design.readerGutter : 0 })
        NarrativeLetterControls({ controller: this.controller, colors: this.colors(), design: design,
          variant: this.letter.variant, hasMusic: this.letter.mainAudioUrl.length > 0,
          foreground: this.foreground, reducedMotion: this.reducedMotion })
      }.width('100%').constraintSize({ maxWidth: 624 }).height('100%')
        .padding({ top: this.topInset + design.readerTop, bottom: this.bottomInset + 10,
          left: this.editorial() ? 0 : design.readerGutter, right: this.editorial() ? 0 : design.readerGutter })
    } else {
      this.designedCover(design)
    }
  }

  @Builder
  private designedCover(design: LetterDesign) {
    Column() {
      Row() {
        NarrativeLetterPill({ controlId: 'narrative-letter-return', label: '← 返回', design: design,
          ink: this.colors().ink, select: () => this.returnToQuest() })
      }.width('100%').height(LETTER_TOUCH_SIZE)
        .padding({ left: design.literaryName !== undefined ? design.coverGutter : design.readerGutter })
      Scroll() {
        Column() {
          Stack() {
            NarrativeLetterCover({ letter: this.letter, title: this.title, displayFont: this.displayFont,
              colors: this.colors(), design: design, sceneHeight: this.sceneHeight,
              coverWidth: Math.max(0, Math.min(this.letter.variant === 'postmark' ? 336 :
                design.literaryName !== undefined ? 366 : 392, this.sceneWidth - 2 * design.coverGutter)),
              ownerKey: this.assetOwner(), imageCache: this.imageCache, reducedMotion: this.reducedMotion,
              open: () => this.controller.open() })
          }.transition(this.envelopeTransition())
        }.width('100%').constraintSize({ minHeight: Math.max(0, this.sceneHeight - this.topInset - this.bottomInset -
          LETTER_TOUCH_SIZE - 2 * COVER_VIEWPORT_PADDING) })
          .justifyContent(FlexAlign.Center)
      }.width('100%').layoutWeight(1).scrollBar(BarState.Off)
    }.width('100%').constraintSize({ maxWidth: 624 }).height('100%')
      .padding({ top: this.topInset + COVER_VIEWPORT_PADDING, bottom: this.bottomInset + COVER_VIEWPORT_PADDING })
  }

  @Builder
  private legacyScene() {
    if (this.letter.pageBackgroundUrl.length > 0 && this.assetOwner().length > 0) {
      NarrativeLetterImage({ source: this.letter.pageBackgroundUrl, ownerKey: this.assetOwner(),
        imageCache: this.imageCache, reducedMotion: this.reducedMotion, atmosphere: true })
    }
    Column().width('100%').height('100%').linearGradient({ direction: GradientDirection.Bottom,
      colors: this.letter.variant === 'magic' ? [['#B3040808', 0], ['#EB040808', 1]] :
        [['#A30A0B09', 0], ['#E00A0B09', 1]] }).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
    if (this.letter.variant === 'magic') {
      Column().width('100%').height('100%').radialGradient({ center: ['50%', '40%'], radius: '50%',
        colors: [['#3D2A6C63', 0], [Color.Transparent, 1]] }).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
    }
    if (this.controller.opened) {
      Column({ space: 12 }) {
        NarrativeLetterReader({ controller: this.controller, letter: this.letter, ownerKey: this.assetOwner(),
          imageCache: this.imageCache, title: this.title, displayFont: this.displayFont, reducedMotion: this.reducedMotion })
        this.controls()
      }.width('100%').constraintSize({ maxWidth: 808, maxHeight: 926 }).height('100%')
        .padding({ top: this.topInset + 48, bottom: this.bottomInset + 18, left: 14, right: 14 })
    } else {
      Column() {
        this.envelope()
      }.width('100%').height('100%').justifyContent(FlexAlign.Center)
        .padding({ top: this.topInset + 48, bottom: this.bottomInset + 18 })
      Column() {
        NarrativeLetterControl({ controlId: 'narrative-letter-return', label: '← 返回冒险',
          isReturn: true, action: () => this.returnToQuest() })
      }.position({ x: 14, y: this.topInset + 12 })
    }
  }

  build() {
    Stack() {
      if (this.design !== undefined) { this.designedScene(this.design) }
      else { this.legacyScene() }
    }.id('narrative-letter').width('100%').height('100%').clip(true).backgroundColor(this.colors().canvas)
      .onAreaChange((_previous: Area, current: Area) => {
        const width: number = Number(current.width);
        if (Number.isFinite(width) && width > 0) { this.sceneWidth = width; }
        if (this.design !== undefined) {
          const height: number = Number(current.height);
          if (Number.isFinite(height) && height > 0) { this.sceneHeight = height; }
        }
      })
  }
}
