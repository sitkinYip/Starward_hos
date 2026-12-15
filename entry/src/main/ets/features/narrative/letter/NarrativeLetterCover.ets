import { NarrativeLetter } from '../../../business/NarrativeModels';
import { QuestionImageCache } from '../../../platform/media/QuestionImageCache';
import { starwardShadow } from '../../../ui/core/StarwardLighting';
import { STARWARD_RADIUS_BADGE, STARWARD_RADIUS_CONTROL, STARWARD_RADIUS_ROUND } from '../../../ui/core/StarwardRadii';
import { NarrativeLetterLiteraryCover } from './NarrativeLetterLiteraryCover';
import { NarrativeLetterOrbitalSeal, NarrativeLetterOrbitEtching,
  NarrativeLetterRegistrationRow, NarrativeLetterStar } from './NarrativeLetterOrnaments';
import { letterCoverSource, LetterColors, LetterDesign, LETTER_TOUCH_SIZE, lightLetterCanvas } from './NarrativeLetterPalette';
import { LETTER_OPEN_ID, NarrativeLetterImage } from './NarrativeLetterSubcomponents';

@ComponentV2
export struct NarrativeLetterCover {
  @Require @Param letter: NarrativeLetter;
  @Require @Param title: string;
  @Require @Param displayFont: string;
  @Require @Param colors: LetterColors;
  @Require @Param design: LetterDesign;
  @Require @Param coverWidth: number;
  @Require @Param sceneHeight: number;
  @Require @Param ownerKey: string;
  @Require @Param imageCache: QuestionImageCache;
  @Require @Param reducedMotion: boolean;
  @Event open: () => void = () => {};
  @Local private failedImages: string[] = [];

  @Monitor('ownerKey', 'letter')
  resetCover(): void { this.failedImages = []; }

  @Computed
  get source(): string { return letterCoverSource(this.letter, this.failedImages); }

  private light(): boolean { return lightLetterCanvas(this.letter.variant); }

  private editorial(): boolean { return this.letter.variant === 'editorial'; }
  private golden(): boolean { return this.letter.variant === 'celestial'; }
  private caption(): string { return this.title || '一封未署名的来信'; }

  private artWidth(): number {
    return Math.max(0, Math.min(this.coverWidth - (this.golden() ? 40 : 36), this.coverWidth * (this.golden() ? 0.88 : 0.65)));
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
  private darkCover() {
    // 用内层边框直接包裹正文内容，避免无固定高度容器上使用 overlay height('100%') 导致底边内框被裁切。
    Column() {
      Column() {
        if (this.golden()) {
          Column() {
            NarrativeLetterRegistrationRow({ tint: this.design.highlight })
          }.width('100%').padding({ left: 9, right: 9, top: 9 })
        } else {
          Column().width('72%').height(1).linearGradient({ direction: GradientDirection.Right,
            colors: [[Color.Transparent, 0], [this.design.highlight, 0.5], [Color.Transparent, 1]] }).opacity(0.65)
            .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        }
        Column() {
          Stack() {
            if (this.golden()) {
              NarrativeLetterOrbitEtching({ diameter: this.artWidth(), tint: this.design.ornament, cover: true })
            }
            NarrativeLetterOrbitalSeal({ diameter: this.artWidth() * (this.golden() ? 0.48 : 0.77), design: this.design,
              golden: this.golden() })
          }.width(this.artWidth()).height(this.artWidth()).margin({ bottom: this.golden() ? 22 : 10 })
          Column() {
            this.captionBlock()
          }.width('100%').padding({ left: this.golden() ? 10 : 0, right: this.golden() ? 10 : 0 })
          Row() { this.openLabel() }.justifyContent(FlexAlign.Center).width('100%')
            .margin({ top: this.coverWidth * (this.golden() ? 0.15 : 0.10) })
        }.width('100%')
          .padding({
            top: Math.max(8, this.coverWidth * (this.golden() ? 0.025 : 0.10)),
            bottom: Math.max(14, this.coverWidth * (this.golden() ? 0.08 : 0.10)),
            left: this.golden() ? 7 : 10,
            right: this.golden() ? 7 : 10
          })
        if (this.golden()) {
          Column() {
            NarrativeLetterRegistrationRow({ tint: this.design.highlight })
          }.width('100%').padding({ left: 9, right: 9, bottom: 9 })
        }
      }.width('100%')
        .border({ width: 1, radius: STARWARD_RADIUS_CONTROL, color: this.colors.frame })
    }.width('100%').padding(this.golden() ? 11 : 9)
      .radialGradient({ center: ['50%', '28%'], radius: '70%',
        colors: [[this.design.sheen, 0], [this.colors.envelope, 0.60], [this.colors.paper, 1]] })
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
  private coverImage() {
    if (this.source.length > 0 && this.ownerKey.length > 0) {
      NarrativeLetterImage({ source: this.source, ownerKey: this.ownerKey, imageCache: this.imageCache,
        reducedMotion: this.reducedMotion, failed: (source: string) => { this.failedImages = this.failedImages.concat(source); } })
    }
  }

  @Builder
  private galleryArtwork() {
    Stack() {
      Stack() {
        this.blankArtwork()
        this.coverImage()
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

  @Builder
  private coverButton() {
    Button({ type: ButtonType.Normal }) {
      if (this.design.literaryName !== undefined) {
        NarrativeLetterLiteraryCover({ letter: this.letter, title: this.title, displayFont: this.displayFont,
          colors: this.colors, design: this.design, coverWidth: this.coverWidth, sceneHeight: this.sceneHeight,
          coverImage: () => { this.coverImage() } })
      } else if (this.editorial()) {
        this.editorialCover()
      } else {
        this.darkCover()
      }
    }.id(LETTER_OPEN_ID).width(this.coverWidth).padding(0).backgroundColor(this.colors.envelope)
      .border({ width: 1, radius: this.design.coverRadius, color: this.colors.edge }).clip(true)
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: this.light() ? 14 : 24,
        offsetYVp: this.light() ? 7 : 10, color: this.light() ? '#242C3E56' : '#78000000' }))
      .accessibilityText(this.design.literaryName ? this.design.literaryName + '，' + this.caption() : this.caption())
      .accessibilityDescription(this.letter.hintText).onClick(() => this.open())
  }

  build() {
    if (this.letter.variant === 'postmark') {
      Column() {
        Text(this.letter.coverMeta.lead || '一封跨越山海的来信').fontFamily(this.displayFont).fontSize(12.5)
          .letterSpacing('2.75fp').fontColor(this.design.accent).opacity(0.72).width('100%')
          .textAlign(TextAlign.Center).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Column().width(1).height(22).margin({ top: 8, bottom: 28 }).opacity(0.35)
          .linearGradient({ direction: GradientDirection.Bottom, colors: [[this.design.accent, 0], [Color.Transparent, 1]] })
        Stack() {
          Column().width(this.coverWidth).height(this.coverWidth * 0.76).backgroundColor(this.colors.paper)
            .border({ width: 1, radius: this.design.coverRadius, color: this.colors.edge })
            .rotate({ angle: -2.2 }).translate({ x: -4, y: 6 })
            .shadow(starwardShadow(this.getUIContext(), { radiusVp: 18, offsetYVp: 9, color: '#1F2F4E73' }))
            .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
          this.coverButton()
        }.width(this.coverWidth)
      }.width(this.coverWidth)
    } else {
      this.coverButton()
    }
  }
}
