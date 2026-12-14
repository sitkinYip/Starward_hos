import { GameplayMinigameSubmissionMeta } from '../../../business/GameplayModels';
import { starwardTextShadow, StarwardTopEdgeHighlight } from '../../../ui/core/StarwardLighting';
import { StarwardMaterial } from '../../../ui/core/StarwardMaterial';
import { STARWARD_RADIUS_BADGE, STARWARD_RADIUS_CONTROL, STARWARD_RADIUS_ROUND } from '../../../ui/core/StarwardRadii';
import { MINIGAME_COMPLETED_LABEL, minigameMetricsSideBySide, minigameRecordMotionEnabled, MinigameRecordView,
  projectMinigameRecord } from '../MinigameRecordProjection';
import { MinigameRecordMedal, MinigameRecordSky, MinigameRecordSweep } from './MinigameRecordArt';

const RECORD_INSET = 12;

@ComponentV2
struct MinigameRecordMetric {
  @Require @Param value: string;
  @Require @Param score: boolean;
  @Require @Param solid: boolean;
  @Require @Param nodeId: string;

  private get label(): string { return this.score ? '得分' : '用时'; }

  private get unit(): string { return this.score ? '分' : '秒'; }

  build() {
    Row({ space: 8 }) {
      Row() {
        Image(this.score ? $r('app.media.icon_trophy') : $r('app.media.icon_timer'))
          .width(18).height(18).fillColor(this.score ? $r('app.color.celebration_gold_text') : $r('app.color.accent_text'))
      }.width(30).height(30).justifyContent(FlexAlign.Center).borderRadius(15).flexShrink(0)
        .backgroundColor(this.score ? $r('app.color.reward_soft') : $r('app.color.accent_soft'))
        .accessibilityLevel('no-hide-descendants')
      Column() {
        Text(this.label).fontSize(12).lineHeight('15.6fp').fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.minigame_metric_label'))
        Text() {
          Span(this.value).fontSize(21).fontWeight(FontWeight.Bold).fontColor($r('app.color.strong'))
          Span(' ' + this.unit).fontSize(12).fontWeight(FontWeight.Medium).fontColor($r('app.color.minigame_metric_label'))
        }.fontSize(21).lineHeight('24.15fp').fontFeature("'tnum' 1")
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.id(this.nodeId).padding({ left: 9, right: 9, top: 7, bottom: 7 })
      .backgroundColor(this.solid ? $r('app.color.minigame_metric_solid') : $r('app.color.minigame_metric_base'))
      .border({ radius: STARWARD_RADIUS_BADGE, width: { top: 1 }, color: $r('app.color.border') })
      .accessibilityGroup(true).accessibilityText(`${this.label} ${this.value} ${this.unit}`)
  }
}

@ComponentV2
export struct StarwardMinigameRecord {
  @Param meta: GameplayMinigameSubmissionMeta | null = null;
  @Param active: boolean = true;
  @Param motionEnabled: boolean = false;
  @Param reducedMotion: boolean = true;
  @Local private inView: boolean = false;
  @Local private blurAllowed: boolean = StarwardMaterial.backgroundBlurAllowed();
  @Local private bandWidth: number = 0;
  @Local private bandHeight: number = 0;
  @Local private sweepMounted: boolean = false;
  private sweepConsumed: boolean = false;

  @Computed private get record(): MinigameRecordView { return projectMinigameRecord(this.meta); }

  @Computed private get animated(): boolean {
    return minigameRecordMotionEnabled(this.motionEnabled && this.active, this.reducedMotion, this.inView);
  }

  @Computed private get sideBySide(): boolean {
    return minigameMetricsSideBySide(this.record, this.bandWidth - RECORD_INSET * 2 - 2);
  }

  @Monitor('animated', 'bandWidth', 'bandHeight', 'blurAllowed')
  private updateSweep(): void {
    if (!this.animated || !this.blurAllowed) {
      this.sweepMounted = false;
    } else if (!this.sweepConsumed && this.bandWidth > 0 && this.bandHeight > 0) {
      this.sweepConsumed = true;
      this.sweepMounted = true;
    }
  }

  @Builder
  private veil(x: number, y: number, radiusX: number, radiusY: number, color: ResourceColor, clear: ResourceColor) {
    Column().width(radiusY * 2).height(radiusY * 2).position({ x: x - radiusY, y: y - radiusY })
      .radialGradient({ center: ['50%', '50%'], radius: radiusY, colors: [[color, 0], [clear, 1]] })
      .scale({ x: radiusX / radiusY, y: 1 })
  }

  @Builder
  private backdrop() {
    if (this.bandWidth > 0 && this.bandHeight > 0) {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.blurAllowed) {
          this.veil(this.bandWidth, this.bandHeight * 0.88, this.bandWidth * 0.72, this.bandHeight * 1.12,
            $r('app.color.minigame_ice_veil'), $r('app.color.minigame_ice_veil_clear'))
          this.veil(this.bandWidth * 0.91, this.bandHeight * 1.1, this.bandWidth * 0.7, this.bandHeight,
            $r('app.color.minigame_jade_veil'), $r('app.color.minigame_jade_veil_clear'))
          this.veil(0, 0, this.bandWidth * 0.78, this.bandHeight * 1.12,
            $r('app.color.minigame_gold_veil'), $r('app.color.minigame_gold_veil_clear'))
        }
        MinigameRecordSky({ inkWidth: Math.min(this.bandWidth * 0.59, 216) })
        if (this.sweepMounted) {
          MinigameRecordSweep({ bandWidth: this.bandWidth, bandHeight: this.bandHeight })
        }
      }.width(this.bandWidth).height(this.bandHeight)
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
    }
  }

  @Builder
  private header() {
    Row({ space: 12 }) {
      MinigameRecordMedal({ animated: this.animated })
      Column({ space: 4 }) {
        if (this.record.showStatus) {
          Row({ space: 4 }) {
            Image($r('app.media.icon_check_circle')).width(13).height(13)
              .fillColor($r('app.color.minigame_status_text')).accessibilityLevel('no')
            Text(MINIGAME_COMPLETED_LABEL).fontSize(11).lineHeight('14.85fp').fontWeight(600)
              .fontColor($r('app.color.minigame_status_text'))
          }.padding({ left: 7, right: 7, top: 2, bottom: 2 })
            .border({ radius: STARWARD_RADIUS_ROUND, width: 1, color: $r('app.color.success_border') })
            .backgroundColor(this.blurAllowed ? $r('app.color.success_surface') : $r('app.color.minigame_seal'))
        }
        Text(this.record.title).id(this.active ? 'gameplay-minigame-record-title' : '')
          .fontSize(19).lineHeight('23.75fp').fontWeight(FontWeight.Bold).fontColor($r('app.color.strong'))
          .textShadow(starwardTextShadow(this.getUIContext(), { radiusVp: 14, color: $r('app.color.minigame_title_glow') }))
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%')
  }

  @Builder
  private metrics() {
    if (this.record.score !== null) {
      MinigameRecordMetric({ score: true, value: this.record.score ?? '', solid: !this.blurAllowed,
        nodeId: this.active ? 'gameplay-minigame-record-score' : '' }).width('100%')
        .layoutWeight(this.sideBySide ? 1 : 0)
    }
    if (this.record.duration !== null) {
      MinigameRecordMetric({ score: false, value: this.record.duration ?? '', solid: !this.blurAllowed,
        nodeId: this.active ? 'gameplay-minigame-record-duration' : '' }).width('100%')
        .layoutWeight(this.sideBySide ? 1 : 0)
    }
  }

  @Builder
  private topHighlight() {
    StarwardTopEdgeHighlight({ radius: STARWARD_RADIUS_CONTROL, color: $r('app.color.reward_highlight') })
  }

  build() {
    Column() {
      this.header()
      if (this.record.score !== null || this.record.duration !== null) {
        Row().width('100%').height(1).margin({ top: 11, bottom: 10 })
          .linearGradient({ direction: GradientDirection.Right,
            colors: [[$r('app.color.reward_border'), 0], [Color.Transparent, 1]] })
          .accessibilityLevel('no')
        if (this.sideBySide) {
          Row({ space: 8 }) { this.metrics() }.width('100%')
        } else {
          Column({ space: 8 }) { this.metrics() }.width('100%')
        }
      }
    }.id(this.active ? 'gameplay-minigame-record' : '').width('100%').padding(RECORD_INSET)
      .backgroundColor(this.blurAllowed ? $r('app.color.minigame_record_base') : $r('app.color.minigame_record_solid'))
      .background(this.backdrop(), { align: Alignment.TopStart })
      .border({ radius: STARWARD_RADIUS_CONTROL, width: 1, color: $r('app.color.reward_border') })
      .overlay(this.topHighlight(), { align: Alignment.Top }).clip(true)
      .onSizeChange((_previous: SizeOptions, size: SizeOptions) => {
        this.bandWidth = Number(size.width);
        this.bandHeight = Number(size.height);
      })
      .onVisibleAreaChange([0], (_expanding: boolean, ratio: number) => {
        this.inView = ratio > 0;
        if (this.inView) { this.blurAllowed = StarwardMaterial.backgroundBlurAllowed(); }
      })
  }
}
