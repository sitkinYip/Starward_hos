import { AppStorageV2, ColorMetrics, LengthMetrics } from '@kit.ArkUI';
import { ArcButton, ArcButtonOptions, ArcButtonStyleMode } from '@ohos.arkui.advanced.ArcButton';
import { DAY_MARK_VP, PULSE_MARK_VP, IDLE_MARK_VP, RADAR_MARK_VP, FINALE_MARK_VP,
  finaleHaloColor } from '../ui/WearArtwork';
import { WatchViewModel } from '../WatchViewModel';
import { GOLD, MUTED, STRONG, PulseRays, StarRing, WatchHalo } from '../ui/StarRing';

@Entry
@ComponentV2
struct Index {
  @Local private model: WatchViewModel = AppStorageV2.connect(WatchViewModel, () => new WatchViewModel())!;
  @Local private serif: string = 'serif';

  aboutToAppear(): void {
    try {
      this.getUIContext().getFont().registerFont({ familyName: 'StarwardSerif', familySrc: $rawfile('fonts/NotoSerifSC.ttf') });
      this.serif = 'StarwardSerif';
    } catch {}
  }

  @Computed
  get motion(): boolean { return this.model.active && !this.model.reduced; }

  private button(): ArcButtonOptions {
    return new ArcButtonOptions({
      label: this.model.view.caption, styleMode: ArcButtonStyleMode.CUSTOM, shadowEnabled: false,
      backgroundColor: ColorMetrics.rgba(141, 180, 255), fontColor: ColorMetrics.rgba(7, 10, 18),
      fontSize: LengthMetrics.fp(16), onClick: () => this.model.tap()
    });
  }

  @Builder
  private home() {
    Column({ space: 8 }) {
      if (this.model.view.primary) {
        if (this.model.view.icon) {
          StarRing({ diameter: DAY_MARK_VP, icon: this.model.view.icon })
        }
        Text() {
          if (this.model.view.arrival) {
            Span(this.model.view.primary).fontSize(Math.min(29, Math.floor(320 / this.model.view.primary.length))).fontWeight(FontWeight.Medium).fontColor(STRONG)
          } else {
            if (this.model.view.dayPrefix) {
              Span(this.model.view.dayPrefix + ' ').fontSize(14).fontColor(MUTED)
            }
            Span(this.model.view.primary).fontSize(Math.min(52,
              Math.floor((this.model.view.dayPrefix.length + this.model.view.dayUnit.length > 5 ? 138 :
                this.model.view.dayPrefix ? 158 : 210) / this.model.view.primary.length)))
              .fontWeight(FontWeight.Medium).fontColor(STRONG)
            Span(' ' + this.model.view.dayUnit).fontSize(14).fontColor(MUTED)
          }
        }.id('watch-days').fontFeature("'tnum' 1").maxLines(this.model.view.arrival ||
          this.model.view.dayPrefix.length + this.model.view.dayUnit.length > 5 ? 2 : 1)
          .constraintSize({ maxWidth: '90%' }).textAlign(TextAlign.Center)
      } else {
        StarRing({ diameter: IDLE_MARK_VP, icon: this.model.view.icon })
      }
      if (this.model.view.caption) {
        Text(this.model.view.caption).id('watch-rank').fontSize(14).fontColor(GOLD).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).textAlign(TextAlign.Center)
      }
    }.width('76%')
  }

  @Builder
  private ringPage(radar: boolean) {
    Column({ space: 9 }) {
      StarRing({ diameter: RADAR_MARK_VP, motion: this.motion, radar, icon: this.model.view.icon,
        tone: radar ? this.model.view.tone : '' })
        .opacity(radar ? this.model.intensity : 1)
      Text(this.model.view.caption).id('watch-caption').fontSize(radar ? 16 : 14)
        .fontColor(radar ? STRONG : MUTED).maxLines(1).textAlign(TextAlign.Center)
    }.width('74%')
  }

  @Builder
  private finaleLine() {
    Text(this.model.view.primary).id('watch-finale-line').fontFamily(this.serif).fontColor(STRONG)
      .fontSize(20).maxFontSize(20).minFontSize(14).maxLines(2).width('78%')
      .textAlign(TextAlign.Center).lineBreakStrategy(LineBreakStrategy.BALANCED)
  }

  @Builder
  private scene() {
    if (this.model.view.scene === 'home') {
      this.home()
    } else if (this.model.view.scene === 'waiting' || this.model.view.scene === 'radar') {
      this.ringPage(this.model.view.scene === 'radar')
    } else if (this.model.view.scene === 'ready' || this.model.view.scene === 'pending') {
      WatchHalo({ motion: this.motion })
      StarRing({ awake: true, icon: this.model.view.icon }).translate({ y: -12 })
      Stack({ alignContent: Alignment.Bottom }) {
        ArcButton({ options: this.button() }).id('watch-sync')
      }.width('100%').height('100%').padding({ bottom: 8 }).hitTestBehavior(HitTestMode.Transparent)
    } else if (this.model.view.scene === 'pulse') {
      PulseRays({ motion: this.motion })
      Column({ space: 4 }) {
        if (this.model.view.icon) {
          StarRing({ diameter: PULSE_MARK_VP, icon: this.model.view.icon })
        }
        Text(this.model.view.primary).id('watch-xp').fontColor(GOLD).fontFeature("'tnum' 1")
          .fontWeight(FontWeight.Bold).maxLines(1).maxFontSize(34).minFontSize(16).width('72%')
          .textAlign(TextAlign.Center)
      }.width('100%')
      .transition(this.motion ? TransitionEffect.OPACITY.animation({ duration: 180 }) : TransitionEffect.IDENTITY)
    } else {
      WatchHalo({ motion: this.motion, finale: true,
        haloColor: finaleHaloColor(this.model.view.icon, this.model.view.haloColor) })
      if (this.model.view.icon) {
        Column({ space: 7 }) {
          StarRing({ icon: this.model.view.icon, diameter: FINALE_MARK_VP })
          this.finaleLine()
        }.width('100%')
      } else {
        this.finaleLine()
      }
    }
  }

  build() {
    Stack() {
      ForEach([this.model.view.scene + this.model.view.tone + this.model.view.icon + String(this.motion)], (_key: string) => {
        Stack() { this.scene() }.width('100%').height('100%')
          .id('watch-' + this.model.view.scene).onClick(() => this.model.tap())
      }, (key: string) => key)
    }.width('100%').height('100%').backgroundColor($r('app.color.space'))
      .focusable(true).defaultFocus(true).onDigitalCrown((event: CrownEvent) => this.model.crown(event.degree))
  }
}
