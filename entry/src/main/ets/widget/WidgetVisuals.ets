import { StarwardRingLabel } from '../ui/primitives/StarwardRingLabel';

type WidgetMark = 'orbit' | 'reward' | 'quiet' | 'missing' | 'rank' | 'spark' | 'inbox';

@ComponentV2
export struct WidgetText {
  @Require @Param value: string;
  @Param textSize: number = 12;
  @Param color: ResourceColor = $r('app.color.strong');
  @Param weight: FontWeight = FontWeight.Regular;
  @Param lines: number = 1;
  @Param textAlignment: TextAlign = TextAlign.Start;

  build() {
    Text(this.value).fontSize(this.textSize).fontColor(this.color).fontWeight(this.weight)
      .maxLines(this.lines).textOverflow({ overflow: TextOverflow.Ellipsis })
      .fontFeature("'tnum' 1").textAlign(this.textAlignment)
  }
}

@ComponentV2
export struct WidgetPill {
  @Require @Param label: string;
  @Param gold: boolean = false;
  @Param solid: boolean = false;

  build() {
    WidgetText({ value: this.label, textSize: 11, weight: FontWeight.Medium,
      color: this.solid ? $r('app.color.widget_on_gold') :
        (this.gold ? $r('app.color.widget_gold_text') : $r('app.color.accent_text')) })
      .padding({ left: 9, right: 9, top: 3, bottom: 3 })
      .backgroundColor(this.solid ? $r('app.color.widget_level_fill') :
        (this.gold ? $r('app.color.reward_soft') : $r('app.color.accent_faint')))
      .border({ radius: 999, width: this.solid ? 0 : 1, color: this.gold ?
        $r('app.color.widget_reward_edge') : $r('app.color.widget_edge') })
  }
}

@ComponentV2
export struct WidgetGlyph {
  @Require @Param mark: WidgetMark;
  @Require @Param diameter: number;

  private gold(): boolean { return this.mark === 'reward' || this.mark === 'quiet'; }

  private starPoints(size: number, outlined: boolean): number[][] {
    const center: number = size / 2;
    const inset: number = size * (outlined ? 3 : 1) / 64;
    const notch: number = size * (outlined ? 5.5 : 7) / 64;
    const near: number = center - notch;
    const far: number = center + notch;
    const tip: number = size - inset;
    return [[center, inset], [far, near], [tip, center], [far, far],
      [center, tip], [near, far], [inset, center], [near, near]];
  }

  @Builder
  private star(size: number, color: ResourceColor, outlined: boolean) {
    // Polygon vertices and dimensions both use vp.
    Polygon({ width: size, height: size }).points(this.starPoints(size, outlined))
      .fill(outlined ? Color.Transparent : color).stroke(color)
      .strokeWidth(outlined ? size * 2.4 / 64 : 0).strokeLineJoin(LineJoinStyle.Round)
  }

  @Builder
  private orbit(width: number, height: number, angle: number, color: ResourceColor, opacity: number) {
    Ellipse().width(width).height(height).fill(Color.Transparent).stroke(color)
      .strokeWidth(1.2).opacity(opacity).rotate({ angle })
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.mark === 'reward' || this.mark === 'missing') {
        Circle().width(this.diameter * 0.96).height(this.diameter * 0.96)
          .fill(this.gold() ? $r('app.color.reward_soft') : Color.Transparent)
          .stroke(this.gold() ? $r('app.color.reward_border') : $r('app.color.widget_edge'))
          .strokeWidth(1.2).strokeDashArray(this.gold() ? [] : [3, 3])
      } else if (this.mark === 'rank') {
        Circle().width(this.diameter).height(this.diameter).fill($r('app.color.widget_crest_surface'))
          .stroke($r('app.color.widget_edge')).strokeWidth(1)
        Circle().width(this.diameter * 0.76).height(this.diameter * 0.76).fill(Color.Transparent)
          .stroke($r('app.color.reward_border')).strokeWidth(0.8).strokeDashArray([2, 4])
      } else if (this.mark === 'orbit' || this.mark === 'quiet') {
        this.orbit(this.diameter * 0.99, this.diameter * 0.39, -18,
          this.gold() ? $r('app.color.reward') : $r('app.color.accent'), 0.55)
        if (this.mark === 'orbit') {
          this.orbit(this.diameter * 0.72, this.diameter * 0.28, 12, $r('app.color.accent_strong'), 0.72)
        }
      }
      if (this.mark === 'inbox') {
        Image($r('app.media.icon_nav_envelope_regular')).width(this.diameter * 0.74).height(this.diameter * 0.74)
          .fillColor($r('app.color.accent')).objectFit(ImageFit.Contain)
      } else if (this.mark === 'rank') {
        this.star(this.diameter * 0.72, $r('app.color.widget_crest_star'), true)
        Circle().width(this.diameter * 0.10).height(this.diameter * 0.10).fill($r('app.color.reward'))
      } else {
        this.star(this.diameter * (this.mark === 'spark' ? 1 : 0.7),
          this.gold() ? $r('app.color.reward') :
            (this.mark === 'missing' ? $r('app.color.accent_muted') : $r('app.color.widget_orbit_star')), false)
      }
    }.width(this.diameter).height(this.diameter).accessibilityLevel('no')
  }
}

@ComponentV2
export struct WidgetRing {
  @Require @Param value: number;
  @Require @Param total: number;
  @Require @Param diameter: number;
  @Param rank: boolean = false;
  @Param spark: boolean = false;
  @Param avatarKey: string = '';
  @Param quietRank: boolean = false;
  @Local private decodedAvatarKey: string = '';

  private avatarReady(): boolean {
    return this.avatarKey.length > 0 && this.decodedAvatarKey === this.avatarKey;
  }

  private strokeWidth(): number { return this.diameter > 70 ? 4.5 : 3.8; }

  @Builder
  private rankCenter() {
    if (!this.avatarReady()) {
      WidgetGlyph({ mark: this.quietRank ? 'quiet' : 'rank', diameter: this.diameter * (this.quietRank ? 1 : 0.77) })
    }
    ForEach(this.avatarKey.length > 0 ? [this.avatarKey] : [], (key: string) => {
      Image('memory://' + key)
        .width(this.diameter * 0.77).height(this.diameter * 0.77)
        .objectFit(ImageFit.Cover).backgroundColor($r('app.color.widget_crest_surface'))
        .border({ radius: 999, width: 1, color: $r('app.color.widget_edge') }).clip(true)
        .opacity(this.decodedAvatarKey === key ? 1 : 0).accessibilityLevel('no')
        .onComplete((event) => {
          if (this.avatarKey === key && event?.loadingStatus === 1) { this.decodedAvatarKey = key; }
        })
        .onError(() => {
          if (this.avatarKey === key) { this.decodedAvatarKey = ''; }
        })
    }, (key: string) => key)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (!this.quietRank || this.avatarReady()) {
        Progress({ value: Math.min(this.value, this.total), total: Math.max(1, this.total), type: ProgressType.Ring })
          .width(this.diameter).height(this.diameter).color(this.rank ? $r('app.color.reward') : $r('app.color.accent'))
          .backgroundColor($r('app.color.accent_soft'))
          .style({ strokeWidth: this.strokeWidth(), enableSmoothEffect: false })
          .accessibilityLevel('no')
      }
      if (this.rank) {
        this.rankCenter()
      } else {
        if (this.total > 0) {
          StarwardRingLabel({ value: this.value, total: this.total, diameter: this.diameter, stroke: this.strokeWidth(),
            valueSize: this.diameter > 70 ? 23 : 19, totalSize: this.diameter > 70 ? 14 : 12 })
        } else {
          WidgetText({ value: '—', textSize: 19, color: $r('app.color.muted') })
        }
        if (this.spark) {
          Column() {
            WidgetGlyph({ mark: 'spark', diameter: this.diameter > 70 ? 12 : 9 })
          }.width('100%').height('100%').justifyContent(FlexAlign.Start)
        }
      }
    }.width(this.diameter).height(this.diameter)
  }
}

@ComponentV2
export struct WidgetQuiet {
  @Require @Param wide: boolean;
  @Require @Param mark: WidgetMark;
  @Require @Param title: string;
  @Require @Param subtitle: string;
  @Param avatarKey: string = '';
  @Param experience: number = 0;

  @Builder
  private copy(align: TextAlign) {
    Column({ space: 5 }) {
      WidgetText({ value: this.title, textSize: this.wide ? 18 : 14, weight: FontWeight.Bold, textAlignment: align, lines: 2 })
      WidgetText({ value: this.subtitle, textSize: 11, color: $r('app.color.muted'), textAlignment: align, lines: 2 })
    }.alignItems(this.wide ? HorizontalAlign.Start : HorizontalAlign.Center)
  }

  build() {
    if (this.wide) {
      Row({ space: 20 }) {
        WidgetGlyph({ mark: this.mark, diameter: 60 })
        this.copy(TextAlign.Start)
      }.width('100%').height('100%').padding({ left: 25, right: 18 })
    } else {
      Column({ space: 12 }) {
        if (this.mark === 'quiet' && this.avatarKey.length > 0) {
          WidgetRing({ value: this.experience, total: 100, diameter: 52, rank: true, quietRank: true,
            avatarKey: this.avatarKey })
        } else {
          WidgetGlyph({ mark: this.mark, diameter: this.mark === 'missing' ? 38 : 52 })
        }
        this.copy(TextAlign.Center)
      }.width('100%').height('100%').padding(11).justifyContent(FlexAlign.Center)
    }
  }
}
