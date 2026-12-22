import { StarwardImageOrigins } from '../media/StarwardImageOrigins';
import { uiMaterial } from '@kit.ArkUI';
import { HomeLetter, HomeLetterLinkKind, homeLetterLinkKind } from '../../business/HomeLetter';
import { JourneyNotificationBlock } from '../../business/JourneyNotificationContent';
import { HomeLetterMotion } from '../../features/HomeLetterMotion';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { starwardAccentGradient, starwardPress, starwardShadow, StarwardTopEdgeHighlight } from '../core/StarwardLighting';
import { StarwardMaterial } from '../core/StarwardMaterial';
import { STARWARD_RADIUS_BADGE, STARWARD_RADIUS_PANEL, STARWARD_RADIUS_ROUND } from '../core/StarwardRadii';
import { StarwardHomeLetterContent } from '../media/StarwardHomeLetterContent';
import { StarwardHomeLetterHero } from '../media/StarwardHomeLetterHero';
import { HomeLetterVideoPlayback } from '../media/StarwardHomeLetterVideo';
import { StarwardImmersiveHomeLetter } from './StarwardImmersiveHomeLetter';
import { StarwardBgmWave } from '../media/StarwardBgmControl';

const INVITATION_BEZEL: number = 6;
const PANEL_INSET: number = 24;

@ComponentV2
export struct StarwardHomeLetterPanel {
  @Require @Param letter: HomeLetter;
  @Require @Param blocks: JourneyNotificationBlock[];
  @Require @Param widthVp: number;
  @Require @Param maxHeight: number;
  @Require @Param owner: string;
  @Require @Param current: () => boolean;
  @Require @Param imageCache: QuestionImageCache;
  @Require @Param playback: HomeLetterVideoPlayback;
  @Param active: boolean = false;
  @Param heroActive: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param narrativeFont: string = 'serif';
  @Require @Param accessibleTitle: string;
  @Require @Param motion: HomeLetterMotion;
  @Param musicWanted: boolean = false;
  @Event toggleMusic: () => void = () => {};
  @Event dismiss: () => void = () => {};
  @Event acknowledge: () => void = () => {};
  @Event fullscreen: () => void = () => {};
  @Event previewHero: (origins: StarwardImageOrigins) => void = () => {};
  @Event openImage: (index: number, origins: StarwardImageOrigins) => void = () => {};
  @Event openVideo: (index: number) => void = () => {};
  @Event openLink: (href: string) => void = () => {};
  @Local private material: uiMaterial.ImmersiveMaterial | undefined = undefined;

  aboutToAppear(): void {
    if (this.letter.template === 'welcome') {
      this.material = StarwardMaterial.create(uiMaterial.ImmersiveStyle.THIN, false, undefined, false);
    }
  }

  private invitation(): boolean { return this.letter.template === 'invitation'; }
  private immersive(): boolean { return this.letter.template === 'immersive'; }
  private primaryLabel(): string { return this.letter.buttonText.trim() || (this.immersive() ? '确认' : '知道了'); }
  private announcement(): boolean { return this.letter.template === 'announcement'; }
  private innerRadius(): number { return STARWARD_RADIUS_PANEL - (this.invitation() ? INVITATION_BEZEL : 0); }
  private inset(): number { return this.invitation() ? PANEL_INSET - 2 : PANEL_INSET; }

  private actionHasLink(): boolean {
    const kind: HomeLetterLinkKind = homeLetterLinkKind(this.letter.actionUrl);
    return kind === 'internal' || kind === 'external';
  }

  private panelGradient(): LinearGradientOptions {
    return { direction: GradientDirection.Bottom, colors: this.invitation() ?
      [[$r('app.color.home_letter_paper'), 0], [$r('app.color.home_letter_paper_shade'), 1]] :
      [[$r('app.color.glass_card_top'), 0], [$r('app.color.glass_card_bottom'), 1]] };
  }

  private buttonGradient(): LinearGradientOptions {
    return this.invitation() ? { direction: GradientDirection.Bottom,
      colors: [[$r('app.color.home_letter_invitation_button_top'), 0],
        [$r('app.color.home_letter_invitation_button_bottom'), 1]] } : starwardAccentGradient();
  }

  private buttonTextColor(): ResourceColor {
    return this.invitation() ? $r('app.color.home_letter_on_invitation_button') : $r('app.color.on_accent');
  }

  @Builder
  private badge() {
    if (this.letter.badgeText.length > 0) {
      Row({ space: 5 }) {
        if (!this.announcement()) {
          Image($r('app.media.icon_star_four')).width(12).height(12)
            .fillColor($r('app.color.accent_text')).accessibilityLevel('no')
        }
        Text(this.letter.badgeText).fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.accent_text'))
          .fontFeature("'tnum' 1")
      }.padding({ left: 10, right: 10, top: 4, bottom: 4 }).backgroundColor($r('app.color.accent_faint'))
        .border({ width: this.announcement() ? 0 : 1, color: $r('app.color.accent_border'),
          radius: this.announcement() ? STARWARD_RADIUS_BADGE : STARWARD_RADIUS_ROUND })
    }
  }

  @Builder
  private ornament() {
    Row({ space: 10 }) {
      Row().width(32).height(1).linearGradient({ direction: GradientDirection.Right,
        colors: [[Color.Transparent, 0], [$r('app.color.home_letter_gold_border'), 1]] })
      Image($r('app.media.icon_star_four')).width(16).height(16).fillColor($r('app.color.home_letter_gold_text'))
      Row().width(32).height(1).linearGradient({ direction: GradientDirection.Left,
        colors: [[Color.Transparent, 0], [$r('app.color.home_letter_gold_border'), 1]] })
    }.accessibilityLevel('no-hide-descendants').hitTestBehavior(HitTestMode.None)
  }

  @Builder
  private heading() {
    Column({ space: this.invitation() ? 8 : 12 }) {
      if (this.invitation()) {
        this.ornament()
      } else {
        if (this.announcement()) {
          Row().width(32).height(4).borderRadius(STARWARD_RADIUS_ROUND)
            .backgroundColor($r('app.color.accent')).accessibilityLevel('no')
        }
        this.badge()
      }
      Text(this.letter.title).id('home-letter-title').width('100%')
        .accessibilityText(this.accessibleTitle)
        .fontSize(this.announcement() ? 24 : 26).fontWeight(FontWeight.Bold)
        .fontFamily(this.invitation() ? this.narrativeFont : 'sans-serif')
        .lineHeight(this.announcement() ? '33fp' : '35fp').lineBreakStrategy(LineBreakStrategy.BALANCED)
        .wordBreak(WordBreak.BREAK_WORD)
        .fontColor(this.invitation() ? $r('app.color.home_letter_paper_title') : $r('app.color.strong'))
        .textAlign(this.invitation() ? TextAlign.Center : TextAlign.Start)
      if (this.invitation() && (this.letter.badgeText.length > 0 || this.letter.subtitle.length > 0)) {
        Text([this.letter.badgeText, this.letter.subtitle].filter((part: string) => part.length > 0).join(' · '))
          .fontSize(13).lineHeight('20fp').fontFeature("'tnum' 1").textAlign(TextAlign.Center)
          .fontColor($r('app.color.home_letter_gold_text'))
      }
    }.width('100%').alignItems(this.invitation() ? HorizontalAlign.Center : HorizontalAlign.Start)
      .padding({ left: this.inset(), right: this.inset() + (this.announcement() ? 32 : 0),
        top: this.letter.bgmUrl && (this.announcement() || this.letter.heroType === 'none') ? 66 :
          this.announcement() ? 24 : 16, bottom: this.announcement() ? 22 : 12 })
      .border({ width: { bottom: this.announcement() ? 1 : 0 }, color: $r('app.color.border') })
  }

  @Builder
  private hero() {
    StarwardHomeLetterHero({ letter: this.letter, motion: this.motion, imageCache: this.imageCache, current: this.current,
      playback: this.playback, active: this.heroActive, reducedMotion: this.reducedMotion,
      fullscreen: () => this.fullscreen(), previewHero: (origins: StarwardImageOrigins) => this.previewHero(origins) })
  }

  @Builder
  private richContent() {
    StarwardHomeLetterContent({ blocks: this.blocks, owner: this.owner, current: this.current,
      imageCache: this.imageCache, active: this.active, reducedMotion: this.reducedMotion, gold: this.invitation(),
      centered: this.immersive(), openImage: (index: number, origins: StarwardImageOrigins) => this.openImage(index, origins),
      openVideo: (index: number) => this.openVideo(index), openLink: (href: string) => this.openLink(href) })
  }

  @Builder
  private reading() {
    Column() {
      if ((!this.announcement() && this.letter.heroType !== 'none') || this.letter.heroType === 'lottie') {
        Column() {
          this.hero()
        }.width('100%').padding({ left: this.invitation() ? 0 : 14, right: this.invitation() ? 0 : 14 })
      }
      this.heading()
      if (this.blocks.length > 0) {
        Column() { this.richContent() }.width('100%')
          .padding({ left: this.inset(), right: this.inset(), top: this.announcement() ? 18 : 1, bottom: 18 })
      }
    }.width('100%')
  }

  @Builder
  private primary() {
    Button({ type: ButtonType.Capsule }) {
      Row({ space: 7 }) {
        Text(this.primaryLabel()).fontSize(17).fontWeight(FontWeight.Medium)
          .fontColor(this.buttonTextColor()).textAlign(TextAlign.Center).flexShrink(1)
        if (this.immersive() || (!this.announcement() && this.actionHasLink())) {
          Image($r('app.media.icon_arrow_right')).width(18).height(18).fillColor(this.buttonTextColor())
            .accessibilityLevel('no')
        }
      }.justifyContent(FlexAlign.Center).padding({ left: 18, right: 18, top: 8, bottom: 8 })
    }.id('home-letter-cta').enabled(this.active).padding(0)
      .constraintSize({ minHeight: this.announcement() ? 50 : this.immersive() ? 44 : 54, minWidth: 44,
        maxWidth: this.announcement() ? Math.max(44, this.widthVp / 2) : undefined })
      .width(this.immersive() ? Math.min(300, this.widthVp * 0.78) : this.letter.template === 'welcome' ? '100%' : undefined)
      .layoutWeight(this.invitation() ? 1 : 0).linearGradient(this.buttonGradient())
      .border({ width: 1, radius: STARWARD_RADIUS_ROUND,
        color: this.invitation() ? $r('app.color.home_letter_gold_border') : $r('app.color.glass_highlight') })
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: 20, offsetYVp: 9,
        color: this.announcement() ? Color.Transparent : this.invitation() ? $r('app.color.home_letter_gold_tint') :
          $r('app.color.accent_soft') }))
      .accessibilityText(this.primaryLabel())
      .clickEffect(starwardPress(this.reducedMotion)).onClick(() => this.acknowledge())
  }

  @Builder
  private footer() {
    Column() {
      if (this.letter.template === 'welcome') {
        this.primary()
        if (this.letter.subtitle.trim().length > 0) {
          Text(this.letter.subtitle).fontSize(13).lineHeight('20fp').fontColor($r('app.color.muted'))
            .fontFeature("'tnum' 1").textAlign(TextAlign.Center).margin({ top: 10 })
        }
      } else {
        Row({ space: 12 }) {
          if (this.announcement() && this.letter.subtitle.trim().length > 0) {
            Text(this.letter.subtitle).fontSize(13).lineHeight('19fp').fontFeature("'tnum' 1")
              .fontColor($r('app.color.muted')).maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
              .accessibilityText(this.letter.subtitle).layoutWeight(1)
          } else if (this.announcement()) {
            Blank()
          }
          this.primary()
        }.width('100%')
      }
    }.width('100%').flexShrink(0)
      .padding({ left: this.inset(), right: this.inset(), top: this.announcement() ? 15 : 12, bottom: 20 })
      .backgroundColor(this.announcement() ? $r('app.color.accent_faint') : Color.Transparent)
      .border({ width: { top: this.announcement() ? 1 : 0 }, color: $r('app.color.border') })
  }

  @Builder
  private musicButton() {
    Button({ type: ButtonType.Circle }) {
      if (this.musicWanted) {
        Row({ space: 3 }) {
          StarwardBgmWave({ barHeight: 8, phaseDelay: 0, animated: !this.reducedMotion && this.heroActive })
          StarwardBgmWave({ barHeight: 14, phaseDelay: 180, animated: !this.reducedMotion && this.heroActive })
          StarwardBgmWave({ barHeight: 8, phaseDelay: 340, animated: !this.reducedMotion && this.heroActive })
        }
      } else {
        SymbolGlyph($r('sys.symbol.speaker_slash')).fontSize('18vp')
          .fontColor([$r('app.color.text')]).accessibilityLevel('no')
      }
    }.id('home-letter-audio').width(44).height(44).padding(0)
      .backgroundColor($r('app.color.glass_floating'))
      .border({ width: 1, color: $r('app.color.border'), radius: STARWARD_RADIUS_ROUND })
      .accessibilityText(this.musicWanted ? '暂停信件音乐' : '播放信件音乐').enabled(this.active)
      .clickEffect(starwardPress(this.reducedMotion)).onClick(() => this.toggleMusic())
  }

  @Builder
  private closeButton() {
    Button({ type: ButtonType.Normal }) {
      Stack() {
        Image($r('app.media.icon_close')).width(17).height(17)
          .fillColor(this.invitation() ? '#F6F1EA' : $r('app.color.text')).accessibilityLevel('no')
      }.width(36).height(36).backgroundColor(this.invitation() ? '#C4111620' : $r('app.color.accent_faint'))
        .border({ width: this.announcement() ? 0 : 1, color: this.invitation() ? '#55FFFFFF' : $r('app.color.border_strong'),
          radius: STARWARD_RADIUS_ROUND })
    }.id('home-letter-close').width(44).height(44).padding(0)
      .backgroundColor(Color.Transparent).margin({ top: this.announcement() ? 16 : 9, right: this.announcement() ? 18 : 10 })
      .accessibilityText(this.motion.closeLabel(this.letter)).enabled(this.active)
      .clickEffect(starwardPress(this.reducedMotion)).onClick(() => this.dismiss())
  }

  @Builder
  private card() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Stack({ alignContent: Alignment.TopEnd }) {
        Flex({ direction: FlexDirection.Column }) {
          Scroll() {
            this.reading()
          }.id('home-letter-scroll').width('100%').flexShrink(1).align(Alignment.Top).scrollBar(BarState.Off)
          this.footer()
        }.width('100%').height('auto').constraintSize({ maxHeight: this.maxHeight - (this.invitation() ? 12 : 0) })
        if (this.letter.dismissible || this.motion.canSkip(this.letter)) { this.closeButton() }
        if (this.letter.bgmUrl) {
          Row() { this.musicButton() }.margin({ top: this.announcement() ? 16 : 9,
            right: (this.announcement() ? 18 : 10) + (this.letter.dismissible || this.motion.canSkip(this.letter) ? 52 : 0) })
        }
        if (!this.announcement()) {
          StarwardTopEdgeHighlight({ radius: this.innerRadius(),
            color: this.invitation() ? $r('app.color.home_letter_gold_border') : $r('app.color.glass_highlight') })
        }
      }.width('100%').linearGradient(this.panelGradient())
        .border({ width: this.invitation() ? 1 : 0, radius: this.innerRadius(), color: $r('app.color.home_letter_gold_border') })
        .clip(true)
    }.id(`home-letter-${this.letter.template}`).width(this.widthVp).constraintSize({ maxHeight: this.maxHeight })
      .padding(this.invitation() ? INVITATION_BEZEL : 0)
      .backgroundColor(this.invitation() ? $r('app.color.home_letter_paper') :
        this.material === undefined ? $r('app.color.raised') : Color.Transparent)
      .systemMaterial(this.material)
      .border({ width: 1, radius: STARWARD_RADIUS_PANEL, color: this.invitation() ? $r('app.color.home_letter_gold_border') :
        this.announcement() ? $r('app.color.border') : $r('app.color.accent_border') }).clip(true)
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: 42, offsetYVp: 20, color: $r('app.color.journey_notice_shadow') }))
      .hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
  }

  build() {
    if (this.immersive()) {
      StarwardImmersiveHomeLetter({ letter: this.letter, widthVp: this.widthVp, heightVp: this.maxHeight,
        active: this.active, reducedMotion: this.reducedMotion, accessibleTitle: this.accessibleTitle, motion: this.motion,
        dismiss: () => this.dismiss(), hero: () => { this.hero() }, copy: () => { this.richContent() },
        primary: () => { this.primary() }, music: () => { this.musicButton() } })
    } else {
      this.card()
    }
  }
}
