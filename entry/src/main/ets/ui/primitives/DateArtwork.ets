import { preparedPhoto } from '../../business/DatePhotoPlan';
import { DatePhoto } from './DatePhoto';
import { annualTarget, milestonePrefix } from 'wear_common';
import { BookEntry, DateFormat, DateFrame, DateLook, DEFAULT_SHADE_COLOR, dateShadowTint, dateText,
  dayName, dayNumber, formattedDay } from '../../business/MilestoneBook';

// Kept free of platform kits so the phone preview and Form host use the same typography and artwork.
@ComponentV2
export struct DateArtwork {
  @Require @Param item: BookEntry;
  @Require @Param now: number;
  @Require @Param format: DateFormat;
  @Param source: string = '';
  @Param placeholder: string = '';
  @Param inkTransition: TransitionEffect = TransitionEffect.IDENTITY;
  @Param top: number = 0;
  @Param bottom: number = 0;
  @Param side: number = 0;
  @Param common: boolean = false;
  @Param editingPhoto: boolean = false;
  @Local private broken: string = '';
  @Local private boxWidth: number = 0;

  @Computed
  get look(): DateLook { return this.item.look ?? new DateLook(); }
  @Computed
  get frame(): DateFrame {
    const frame = new DateFrame(this.format, this.look, this.common);
    if (!this.editingPhoto && preparedPhoto(frame) && !frame.fit) { frame.zoom = 100; }
    return frame;
  }

  @Computed
  get targetDate(): string { return annualTarget(this.item.date, this.item.repeat, this.now); }
  @Computed
  get days(): number { return dayNumber(this.item, this.now); }
  @Computed
  get full(): boolean { return this.format === 'full'; }
  @Computed
  get poster(): boolean { return this.format === 'large' || this.format === 'portrait'; }
  @Computed
  get portrait(): boolean { return this.format === 'portrait'; }
  @Computed
  get photoStyle(): boolean { return this.look.photoLayout?.enabled === true; }
  @Computed
  get showPrefix(): boolean { return dateText(this.look).showPrefix; }
  @Computed
  get placement(): number { return dateText(this.look).position; }
  @Computed
  get list(): boolean { return this.format === 'list'; }
  @Computed
  get inkAlign(): HorizontalAlign {
    return this.placement % 3 === 0 ? HorizontalAlign.Start :
      this.placement % 3 === 2 ? HorizontalAlign.End : HorizontalAlign.Center;
  }

  private stackAlignment(): FlexAlign {
    return this.placement < 3 ? FlexAlign.Start : this.placement < 6 ? FlexAlign.Center : FlexAlign.End;
  }

  private textAlign(): TextAlign {
    return this.inkAlign === HorizontalAlign.Start ? TextAlign.Start : this.inkAlign === HorizontalAlign.End ?
      TextAlign.End : TextAlign.Center;
  }

  @Computed
  get prefix(): string { return milestonePrefix(this.days, this.item.type, this.look.rules); }

  @Computed
  get unit(): string { return this.look.rules?.unit || '天'; }

  @Computed
  get longer(): boolean { return (this.showPrefix ? this.prefix.length : 0) + this.unit.length > 4; }

  @Computed
  get ink(): string {
    const color = this.look.color;
    // A fully transparent foreground must never make the counter disappear.
    return color.length === 9 && parseInt(color.slice(1, 3), 16) < 166 ? '#A6' + color.slice(3) : color;
  }

  @Computed
  get splitPrefix(): boolean {
    return !this.list && this.showPrefix && this.longer && (this.format === 'square' ||
      Math.abs(this.days) >= 10000);
  }

  private captionSize(): number {
    return this.full ? 18 : this.poster ? 16 : this.list ? 13 : this.format === 'wide' ? 14 : this.prefix.length >= 3 ? 11 : 12;
  }

  // With short labels, equal side bearings keep the digits on the title/date axis.
  private bearing(): number | undefined {
    if (this.list || this.longer || this.inkAlign !== HorizontalAlign.Center || !this.showPrefix ||
      Math.abs(this.days) >= 10000) { return undefined; }
    return Math.ceil(Math.max(this.prefix.length, this.unit.length) * this.captionSize() * 1.05);
  }

  private numberSize(): number {
    const max = this.full ? 116 : this.portrait ? 98 : this.poster ? 78 : this.list ? 44 : this.format === 'wide' ? 54 : 38;
    const budget = this.full ? 406 : this.poster ? 332 : this.list ? 135 :
      this.format === 'wide' ? 295 : 135;
    const digits = Math.abs(this.days).toString().length;
    const desired = Math.min(max, Math.floor(budget * (this.longer ? 0.75 : 1) / digits));
    if (!this.boxWidth) { return desired; }
    const gutter = this.full ? this.side + 28 : this.poster ? 26 : 12;
    const content = this.list ? (this.boxWidth - 40) * 0.47 : this.boxWidth - 2 * gutter;
    const gap = this.full ? 9 : 4;
    const inline = !this.list && this.showPrefix && !this.splitPrefix;
    const captions = this.bearing() ?? 0;
    const reserved = captions ? 2 * (captions + gap) :
      (this.unit.length + (inline ? this.prefix.length : 0)) * this.captionSize() + (inline ? 2 : 1) * gap;
    return Math.max(this.full ? 32 : 13, Math.min(desired, Math.floor((content - reserved) / (digits * 0.59))));
  }

  @Computed
  get inkShadow(): ShadowOptions[] {
    if (this.look.shadowStrength === 0) { return []; }
    return [{ radius: this.full ? 8 : 3, color: dateShadowTint(this.look), offsetY: 1 }];
  }

  @Builder
  private backgroundImageLayer() {
    Stack() {
      if (this.source && this.source !== this.broken) {
        ForEach([this.source], (src: string) => {
          DatePhoto({ frame: this.frame, source: src, placeholder: this.placeholder, failed: (key: string) => {
            if (key === this.source) { this.broken = key; }
          } })
        }, (src: string) => src)
      } else if (this.frame.background === 0) {
        DatePhoto({ frame: this.frame, source: '',
          placeholder: this.full ? $r('app.media.milestone_fjord_thumb') : '' })
      } else {
        Column().width('100%').height('100%')
          .linearGradient({ angle: 148, colors: this.frame.background === 1 ?
            [['#332451', 0], ['#97577D', 0.51], ['#F7AE8C', 1]] :
            [['#062830', 0], ['#146168', 0.55], ['#77CBB0', 1]] })
        Column().width('100%').height('100%').radialGradient({ center: ['85%', '28%'],
          radius: '55%', colors: [['#45FFFADE', 0], [Color.Transparent, 1]] })
      }
    }.width('100%').height('100%').clip(true).blur((this.frame.blur ?? 0) * 0.64)
  }

  @Builder
  private painting() {
    Stack() {
      this.backgroundImageLayer()
      Column().width('100%').height('100%').backgroundColor(this.frame.shadeColor ?? DEFAULT_SHADE_COLOR)
        .opacity(this.frame.shade / 100)
      if (this.full) {
        Column().width('100%').height('100%').linearGradient({ angle: 180,
          colors: [['#85050D25', 0], [Color.Transparent, 0.17], [Color.Transparent, 0.80], ['#99050D25', 1]] })
      }
    }.width('100%').height('100%').backgroundColor('#102242').clip(true).accessibilityLevel('no')
      .onSizeChange((_old: SizeOptions, size: SizeOptions) => {
        this.boxWidth = Number(size.width);
      })
  }

  @Builder
  private numeral() {
    if (this.days === 0) {
      Text(this.look.rules?.today || '就是今天').minFontSize(this.full ? 21 : 10)
        .maxFontSize(this.full ? 54 : this.list ? 25 : this.poster ? 39 : 24)
        .fontWeight(FontWeight.Medium).fontColor(this.ink).textShadow(this.inkShadow)
        .lineBreakStrategy(LineBreakStrategy.BALANCED)
        .maxFontScale(1.1).maxLines(2).textAlign(this.list ? TextAlign.End : this.textAlign())
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    } else {
      if (this.splitPrefix) {
        Text(this.prefix).fontSize(this.captionSize()).maxLines(1).fontColor(this.ink)
          .maxFontScale(1).textShadow(this.inkShadow)
      }
      Row({ space: this.full ? 9 : 4 }) {
        if (this.showPrefix && !this.list && !this.splitPrefix) {
          Text(this.prefix).fontSize(this.captionSize()).width(this.bearing()).textAlign(TextAlign.End)
            .maxLines(1).maxFontScale(1).fontColor(this.ink).textShadow(this.inkShadow).flexShrink(0)
            .margin({ bottom: Math.max(0, (this.numberSize() - this.captionSize()) * 0.245) })
        }
        Text(Math.abs(this.days).toString()).fontWeight(this.full ? 400 : 500)
          .minFontSize(this.full ? 32 : 13).maxFontSize(this.numberSize()).maxFontScale(1)
          .fontFeature("'tnum' 1").maxLines(1).fontColor(this.ink).textShadow(this.inkShadow).flexShrink(1)
        Text(this.unit).fontSize(this.captionSize()).width(this.bearing()).textAlign(TextAlign.Start)
          .maxLines(1).maxFontScale(1).fontColor(this.ink).textShadow(this.inkShadow).flexShrink(0)
          .margin({ bottom: Math.max(0, (this.numberSize() - this.captionSize()) * 0.245) })
      }.constraintSize({ maxWidth: '100%' }).alignItems(VerticalAlign.Bottom)
    }
  }

  @Builder
  private listBody() {
    Row({ space: 12 }) {
      Column({ space: 8 }) {
        Text(dayName(this.item)).minFontSize(14).maxFontSize(19).maxLines(2).fontWeight(FontWeight.Medium)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).fontColor(this.ink).textShadow(this.inkShadow)
        if (this.look.showDate) {
          Text(formattedDay(this.targetDate, this.look.showWeekday)).minFontSize(10).maxFontSize(13).fontColor(this.ink)
            .fontFeature("'tnum' 1").textShadow(this.inkShadow).maxLines(1)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Column() {
        if (this.days !== 0 && this.showPrefix) {
          Text(this.prefix).fontSize(12).fontColor(this.ink)
            .textShadow(this.inkShadow).maxLines(1)
        }
        this.numeral()
      }.alignItems(HorizontalAlign.End).constraintSize({ maxWidth: '47%' })
    }.width('100%').padding({ left: 20, right: 20 })
  }

  @Computed
  get photoCount(): string {
    if (this.days === 0) { return this.look.rules?.today || '就是今天'; }
    return (this.showPrefix ? this.prefix : '') + Math.abs(this.days).toString() + this.unit;
  }

  @Computed
  get square(): boolean { return this.format === 'square'; }

  private photoCounterSize(): number {
    if (this.days === 0) { return this.full ? 38 : this.poster ? 32 : this.square ? 18 : 22; }
    return this.full ? 74 : this.portrait ? 62 : this.poster ? 54 : this.square ? 27 : this.list ? 30 : 32;
  }

  // Align the three lines to one edge, leaving the subject on the opposite side unobstructed.
  @Builder
  private photoBody() {
    Column() {
      Column({ space: this.full || this.poster ? 16 : 6 }) {
        if (this.look.showTitle || this.list) {
          Text(dayName(this.item)).minFontSize(this.full || this.poster ? 14 : 11)
            .maxFontSize(this.full ? 24 : this.poster ? 21 : this.square ? 14 : 16)
            .fontColor(this.ink).fontWeight(FontWeight.Bold).textShadow(this.inkShadow)
            .textAlign(this.textAlign()).maxLines(this.full || this.poster ? 2 : 1)
            .maxFontScale(1.1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        Text(this.photoCount).minFontSize(this.full || this.poster ? 18 : this.square ? 11 : 13)
          .maxFontSize(this.photoCounterSize()).maxLines(this.days === 0 || (this.square && this.longer) ? 2 : 1)
          .fontColor(this.ink).fontWeight(FontWeight.Bold).fontFeature("'tnum' 1")
          .textAlign(this.textAlign()).lineBreakStrategy(LineBreakStrategy.BALANCED)
          .maxFontScale(1.05).textShadow(this.inkShadow).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.look.showDate) {
          Text(formattedDay(this.targetDate, this.look.showWeekday, true, true))
            .minFontSize(9).maxFontSize(this.full || this.poster ? 15 : this.square ? 10 : 11)
            .fontColor(this.ink).fontWeight(FontWeight.Medium).fontFeature("'tnum' 1")
            .maxFontScale(1.05).maxLines(1).textShadow(this.inkShadow).opacity(0.94)
        }
      }.width('100%').alignItems(this.inkAlign)
        .height(this.stackAlignment() === FlexAlign.Center && (this.look.showTitle || this.list) &&
          this.look.showDate ? (this.full || this.portrait ? 292 : this.poster ? 216 : '100%') : undefined)
        .justifyContent(FlexAlign.SpaceBetween)
    }.width('100%').height('100%').justifyContent(this.stackAlignment())
      .padding({ top: this.full ? this.top + 80 : this.poster ? 30 : 14,
        bottom: this.full ? this.bottom + 98 : this.poster ? 30 : 14,
        left: this.full ? this.side + 28 : this.poster ? 26 : this.square ? 13 : 16,
        right: this.full ? this.side + 28 : this.poster ? 26 : this.square ? 13 : 16 })
  }

  @Builder
  private posterBody() {
    Column({ space: this.full ? 16 : this.portrait ? 38 : this.poster ? 10 : 4 }) {
      if (this.look.showTitle) {
        Text(dayName(this.item)).fontWeight(FontWeight.Medium).minFontSize(this.full ? 18 : this.poster ? 15 : 11)
          .maxFontSize(this.full || this.portrait ? 26 : this.poster ? 22 :
          this.format === 'wide' ? 18 : 14)
          .textAlign(this.textAlign()).maxFontScale(this.full ? 1.3 : 1.05)
          .fontColor(this.ink).textShadow(this.inkShadow).maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      this.numeral()
      if (this.look.showDate) {
        Text(formattedDay(this.targetDate, this.look.showWeekday, this.format === 'square'))
          .minFontSize(9).maxFontSize(this.full || this.portrait ? 16 : this.poster ? 14 : 12)
          .maxLines(1).maxFontScale(1.05).fontFeature("'tnum' 1").fontColor(this.ink)
          .textShadow(this.inkShadow).opacity(0.9)
      }
    }.width('100%').height('100%').alignItems(this.inkAlign).justifyContent(this.stackAlignment())
      .padding({ top: this.full ? this.top + 80 : this.poster ? 30 : 14,
        bottom: this.full ? this.bottom + 98 : this.poster ? 30 : 12,
        left: this.full ? this.side + 28 : this.poster ? 26 : 12,
        right: this.full ? this.side + 28 : this.poster ? 26 : 12 })
  }

  build() {
    Stack() {
      this.painting()
      Stack() {
        if (this.photoStyle) {
          this.photoBody()
        } else if (this.list) {
          this.listBody()
        } else {
          this.posterBody()
        }
      }.width('100%').height('100%').transition(this.inkTransition)
    }.width('100%').height('100%').clip(true)
  }
}
