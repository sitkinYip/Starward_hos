import { NarrativeLetter } from '../../../business/NarrativeModels';
import { QuestionImageCache } from '../../../platform/media/QuestionImageCache';
import { starwardShadow } from '../../../ui/core/StarwardLighting';
import { STARWARD_RADIUS_BADGE, STARWARD_RADIUS_ROUND } from '../../../ui/core/StarwardRadii';
import { NarrativeLetterBezel, NarrativeLetterOrbitalSeal, NarrativeLetterOrbitEtching,
  NarrativeLetterStar } from './NarrativeLetterOrnaments';
import { editorialCoverSource, LetterColors, LetterDesign, LETTER_TOUCH_SIZE } from './NarrativeLetterPalette';
import { LETTER_OPEN_ID, NarrativeLetterImage } from './NarrativeLetterSubcomponents';

@ComponentV2
export struct NarrativeLetterCover {
  @Require @Param letter: NarrativeLetter;
  @Require @Param title: string;
  @Require @Param displayFont: string;
  @Require @Param colors: LetterColors;
  @Require @Param design: LetterDesign;
  @Require @Param coverWidth: number;
  @Require @Param ownerKey: string;
  @Require @Param imageCache: QuestionImageCache;
  @Require @Param reducedMotion: boolean;
  @Event open: () => void = () => {};

  private editorial(): boolean { return this.letter.variant === 'editorial'; }
  private golden(): boolean { return this.letter.variant === 'celestial'; }
  private caption(): string { return this.title || '一封未署名的来信'; }

  private artWidth(): number {
    return Math.max(0, Math.min(this.coverWidth - 36, this.coverWidth * (this.golden() ? 0.90 : 0.65)));
  }

  private photoHeight(): number { return Math.max(0, (this.coverWidth - 24) * 1.07); }

  @Builder
  private captionBlock() {
    Column({ space: 6 }) {
      Text(this.caption()).fontFamily(this.letter.variant === 'aurora' ? 'sans-serif' : this.displayFont)
        .fontSize(this.letter.variant === 'aurora' ? 27 : 31).fontWeight(this.golden() ? 500 : 600)
        .fontColor(this.colors.envelopeInk).letterSpacing(this.golden() ? '1.5fp' : '0fp')
        .textAlign(this.editorial() ? TextAlign.Start : TextAlign.Center).lineBreakStrategy(LineBreakStrategy.BALANCED)
        .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.letter.description.length > 0) {
        Text(this.letter.description).fontSize(14).lineHeight('20fp').fontColor(this.colors.envelopeMuted)
          .textAlign(this.editorial() ? TextAlign.Start : TextAlign.Center)
          .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }.width('100%').alignItems(this.editorial() ? HorizontalAlign.Start : HorizontalAlign.Center)
  }

  @Builder
  private openLabel() {
    Text(this.letter.hintText + (this.editorial() ? ' ↗' : '')).fontSize(15).fontWeight(this.golden() ? 500 : 600)
      .fontColor(this.design.hintInk).textAlign(TextAlign.Center).maxLines(2)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .constraintSize({ minHeight: LETTER_TOUCH_SIZE }).padding({ left: 20, right: 20, top: 4, bottom: 4 })
      .backgroundColor(this.design.hintFill)
      .border({ width: 1, radius: STARWARD_RADIUS_ROUND,
        color: this.editorial() ? this.design.hintFill : this.design.highlight })
  }

  @Builder
  private bezel() {
    NarrativeLetterBezel({ design: this.design, frame: this.colors.frame, golden: this.golden(), inset: this.golden() ? 11 : 9 })
  }

  @Builder
  private darkCover() {
    Column() {
      Stack() {
        if (this.golden()) {
          NarrativeLetterOrbitEtching({ diameter: this.artWidth(), tint: this.design.ornament, cover: true })
        }
        NarrativeLetterOrbitalSeal({ diameter: this.artWidth() * (this.golden() ? 0.48 : 0.77), design: this.design,
          golden: this.golden() })
      }.width(this.artWidth()).height(this.artWidth()).margin({ bottom: this.golden() ? 24 : 10 })
      this.captionBlock()
      Row() { this.openLabel() }.justifyContent(FlexAlign.Center).width('100%')
        .margin({ top: this.coverWidth * (this.golden() ? 0.16 : 0.10) })
    }.width('100%').padding({ top: this.coverWidth * (this.golden() ? 0.075 : 0.12),
      bottom: this.coverWidth * (this.golden() ? 0.14 : 0.12), left: 18, right: 18 })
      .radialGradient({ center: ['50%', '28%'], radius: '70%',
        colors: [[this.design.sheen, 0], [this.colors.envelope, 0.60], [this.colors.paper, 1]] })
      .overlay(this.bezel(), { align: Alignment.Center })
  }

  @Builder
  private blankArtwork() {
    Column() {
      Column().width(30).height(2).backgroundColor(this.design.accent).opacity(0.75)
      Column({ space: 7 }) {
        Column().width('61%').height(1).backgroundColor(this.colors.frame)
        Column().width('38%').height(1).backgroundColor(this.colors.frame)
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').padding({ left: 18, top: 21, bottom: 26 })
      .alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.SpaceBetween)
      .linearGradient({ direction: GradientDirection.Bottom, colors: [['#FFFFFF', 0], ['#F4F7FC', 0.65], ['#FFFFFF', 1]] })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }

  @Builder
  private galleryArtwork() {
    Stack() {
      Stack() {
        this.blankArtwork()
        if (editorialCoverSource(this.letter).length > 0 && this.ownerKey.length > 0) {
          NarrativeLetterImage({ source: editorialCoverSource(this.letter), ownerKey: this.ownerKey,
            imageCache: this.imageCache, imageOpacity: 1, atmosphere: false, reducedMotion: this.reducedMotion })
        }
      }.width('100%').height('100%').borderRadius(STARWARD_RADIUS_BADGE).clip(true)
      Column().width(48).height('100%').position({ top: 0, right: 13 })
        .linearGradient({ direction: GradientDirection.Right,
          colors: [['#73EDF2F9', 0], ['#D6F7F9FC', 0.88], ['#EDF3F6FB', 1]] })
        .borderWidth({ left: 1, right: 1 }).borderColor('#91FFFFFF')
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      Stack() {
        NarrativeLetterStar({ diameter: 27, tint: this.design.accent })
      }.width(62).height(58).position({ top: this.photoHeight() * 0.61, right: 0 })
        .backgroundColor('#ECF7FAFF').border({ width: 1, radius: 2, color: '#F7FFFFFF' })
        .shadow(starwardShadow(this.getUIContext(), { radiusVp: 8, offsetYVp: 4, color: '#21303E50' }))
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
    }.width('100%').height(this.photoHeight())
  }

  @Builder
  private editorialCover() {
    Column({ space: 17 }) {
      this.galleryArtwork()
      Column() {
        this.captionBlock()
        Row() { this.openLabel() }.width('100%').justifyContent(FlexAlign.End).margin({ top: 25 })
      }.width('100%').padding({ left: 8, right: 8, bottom: 8 })
    }.width('100%').padding(12)
  }

  build() {
    Button({ type: ButtonType.Normal }) {
      if (this.editorial()) { this.editorialCover() }
      else { this.darkCover() }
    }.id(LETTER_OPEN_ID).width(this.coverWidth).padding(0).backgroundColor(this.colors.envelope)
      .border({ width: 1, radius: this.design.coverRadius, color: this.colors.edge }).clip(true)
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: this.editorial() ? 14 : 24,
        offsetYVp: this.editorial() ? 7 : 10, color: this.editorial() ? '#242C3E56' : '#78000000' }))
      .accessibilityText(this.caption()).accessibilityDescription(this.letter.hintText).onClick(() => this.open())
  }
}
