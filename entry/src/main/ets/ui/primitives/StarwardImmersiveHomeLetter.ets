import { LengthMetrics, window } from '@kit.ArkUI';
import { hasHomeLetterMessage, HomeLetter, isPureHomeLetterLottie, showsHomeLetterAction } from '../../business/HomeLetter';
import { HomeLetterMotion } from '../../features/HomeLetterMotion';
import { ImmersiveSurfaces } from '../../platform/window/ImmersiveSurfaces';
import { safeBottomInset, safeLeftInset, safeRightInset, safeTopInset } from '../core/SafeAreaInsets';
import { starwardPress } from '../core/StarwardLighting';
import { STARWARD_RADIUS_ROUND } from '../core/StarwardRadii';
import { StarwardGlassBackdrop } from './StarwardGlassBackdrop';

@ComponentV2
export struct StarwardImmersiveHomeLetter {
  @Env(ReadonlyEnvKey.WINDOW_AVOID_AREA) private avoidArea: window.UIEnvWindowAvoidAreaInfoVP;
  @Require @Param letter: HomeLetter;
  @Require @Param widthVp: number;
  @Require @Param heightVp: number;
  @Param active: boolean = false;
  @Param reducedMotion: boolean = true;
  @Require @Param accessibleTitle: string;
  @Require @Param motion: HomeLetterMotion;
  @Event dismiss: () => void = () => {};
  @BuilderParam hero: () => void;
  @BuilderParam copy: () => void;
  @BuilderParam primary: () => void;
  @BuilderParam music: () => void;
  private barLease: number = 0;

  aboutToAppear(): void {
    if (this.letter.themeMode !== 'auto') { this.barLease = ImmersiveSurfaces.acquire(this.letter.themeMode); }
  }

  aboutToDisappear(): void {
    if (this.barLease > 0) { ImmersiveSurfaces.release(this.barLease); }
  }

  private top(): number { return safeTopInset(this.avoidArea, true); }
  private bottom(): number { return safeBottomInset(this.avoidArea) + 16; }
  private gutter(): number { return Math.max(18, safeLeftInset(this.avoidArea), safeRightInset(this.avoidArea)); }
  private titleSize(): number { return Math.max(26, Math.min(38, this.widthVp * 0.068)); }
  private landscape(): boolean {
    return this.widthVp > this.heightVp && this.heightVp <= 540 && this.letter.heroType !== 'none' &&
      hasHomeLetterMessage(this.letter);
  }

  @Builder
  private controls() {
    if (this.letter.bgmUrl) {
      Row() { this.music() }.position({ top: this.top() + 16,
        right: this.gutter() + (this.letter.dismissible || this.motion.canSkip(this.letter) ? 52 : 0) })
    }
    if (this.letter.dismissible || this.motion.canSkip(this.letter)) {
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.icon_close')).width(19).height(19).fillColor($r('app.color.text')).accessibilityLevel('no')
      }.id('home-letter-close').width(44).height(44).padding(0)
        .backgroundColor($r('app.color.glass_floating'))
        .border({ width: 1, color: $r('app.color.border'), radius: STARWARD_RADIUS_ROUND })
        .position({ right: this.gutter(), top: this.top() + 16 })
        .accessibilityText(this.motion.closeLabel(this.letter)).enabled(this.active).clickEffect(starwardPress(this.reducedMotion))
        .onClick(() => this.dismiss())
    }
  }

  @Builder
  private message() {
    Column() {
      if (this.letter.badgeText || this.letter.subtitle) {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center, alignItems: ItemAlign.Center,
          space: { main: LengthMetrics.vp(8), cross: LengthMetrics.vp(4) } }) {
          if (this.letter.badgeText) {
            Text(this.letter.badgeText).fontColor($r('app.color.accent_text')).fontWeight(FontWeight.Medium)
              .fontSize(14).lineHeight('22fp').textAlign(TextAlign.Center)
              .padding({ top: 4, bottom: 4, left: 9, right: 9 })
              .backgroundColor($r('app.color.accent_soft')).borderRadius(STARWARD_RADIUS_ROUND)
          }
          if (this.letter.subtitle) {
            Text(this.letter.subtitle).fontSize(14).lineHeight('22fp').textAlign(TextAlign.Center)
              .fontColor($r('app.color.text')).fontFeature("'tnum' 1")
          }
        }.width('100%').margin({ bottom: 12 })
      }
      if (!this.letter.hideTitle) {
        Text(this.letter.title).id('home-letter-title').width('100%').fontSize(this.titleSize())
          .accessibilityText(this.accessibleTitle)
          .fontWeight(FontWeight.Bold).lineHeight(`${this.titleSize() * 1.3}fp`).fontColor($r('app.color.strong'))
          .lineBreakStrategy(LineBreakStrategy.BALANCED).textAlign(TextAlign.Center).wordBreak(WordBreak.BREAK_WORD)
      }
      if (this.letter.content.trim()) {
        Column() { this.copy() }.width('100%').constraintSize({ maxWidth: 512 }).padding({ top: 12 })
      }
    }.id('home-letter-message').width('100%').constraintSize({ maxWidth: 660 })
      .padding({ top: this.landscape() ? 0 : 14, bottom: this.landscape() ? 0 : 14,
        left: this.gutter(), right: this.gutter() })
      .radialGradient({ center: ['50%', '50%'], radius: '72%',
        colors: [[$r('app.color.burst_glow_card'), 0], [$r('app.color.burst_glow_card_clear'), 1]] })
  }

  @Builder
  private reading() {
    if (this.landscape()) {
      Row() {
        Column() { this.hero() }.layoutWeight(2)
        Column() { this.message() }.layoutWeight(3)
      }.width('100%').padding({ left: this.gutter(), right: this.gutter() })
    } else {
      Column() {
        if (this.letter.heroType !== 'none') { this.hero() }
        if (hasHomeLetterMessage(this.letter)) { this.message() }
      }.width('100%')
    }
  }

  @Builder
  private mixed() {
    Flex({ direction: FlexDirection.Column, alignItems: ItemAlign.Center, justifyContent: FlexAlign.Center }) {
      Scroll() { this.reading() }
        .id('home-letter-scroll').width('100%').height('auto').flexShrink(1).scrollBar(BarState.Off)
        .hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
      if (showsHomeLetterAction(this.letter)) {
        Column() { this.primary() }.flexShrink(0)
          .padding({ top: 12, bottom: this.landscape() ? 0 : 12, left: this.gutter(), right: this.gutter() })
      }
    }.width('100%').height('100%').padding({ top: this.top() + 68, bottom: this.bottom() })
      .hitTestBehavior(HitTestMode.None)
  }

  build() {
    Stack() {
      StarwardGlassBackdrop({ nodeId: 'home-letter-backdrop', tint: $r('app.color.answer_result_mask'),
        blurStrength: this.getUIContext().vp2px(22), opaqueFallback: $r('app.color.canvas'),
        dismissible: this.active && this.letter.dismissible, dismiss: () => this.dismiss() })
      Column().width('100%').height('100%').hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        .radialGradient({ center: ['50%', '47%'], radius: '69%',
          colors: [[$r('app.color.glow_accent_soft'), 0], [$r('app.color.burst_glow_stage_clear'), 1]] })
      if (isPureHomeLetterLottie(this.letter)) {
        this.hero()
        if (showsHomeLetterAction(this.letter)) {
          Row() { this.primary() }.width('100%').justifyContent(FlexAlign.Center)
            .padding({ left: this.gutter(), right: this.gutter() }).position({ bottom: this.bottom() })
            .hitTestBehavior(HitTestMode.None)
        }
      } else {
        this.mixed()
      }
      this.controls()
    }.id('home-letter-immersive').width('100%').height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
        [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
      .accessibilityText(this.letter.hideTitle ? this.accessibleTitle : '').accessibilityLevel(this.letter.hideTitle ? 'yes' : 'auto')
  }
}
