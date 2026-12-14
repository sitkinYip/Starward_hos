import { LengthMetrics, UIUtils } from '@kit.ArkUI';
import { LegacyRichSpan } from '../business/LegacyRichContent';
import { ArchiveDatePolicy } from '../business/ArchiveDatePolicy';
import { formatArchiveDate } from '../ui/core/StarwardDateFormat';
import { StarwardGlassCard } from '../ui/primitives/StarwardGlassCard';
import { starwardListReveal } from '../ui/core/StarwardMotion';
import { STARWARD_RADIUS_CONTROL, STARWARD_RADIUS_PANEL, STARWARD_RADIUS_ROUND } from '../ui/core/StarwardRadii';

const OPENING_HINT_DELAY_MS: number = 180;

/** Shared card appearance. Each inbox owns loading, navigation and receipt writes. */
@ComponentV2
export struct StarwardMailboxRow {
  @Require @Param nodeId: string;
  @Require @Param title: string;
  @Require @Param icon: Resource;
  @Require @Param sentAt: string;
  @Param dateDisplay: ArchiveDatePolicy = new ArchiveDatePolicy();
  @Param summarySpans: LegacyRichSpan[] = [];
  @Param source: string = '';
  @Param unread: boolean = false;
  @Param reading: boolean = false;
  @Param opening: boolean = false;
  @Param actionId: string = '';
  @Param motionEnabled: boolean = false;
  @Param revealDelay: number = 0;
  @Event open: () => void = () => {};
  @Event markRead: () => void = () => {};
  @Local private revealed: boolean = false;
  @Local private openingHintVisible: boolean = false;
  private openingHintTimer: number = -1;

  aboutToAppear(): void { this.syncOpeningHint(); }

  aboutToDisappear(): void { clearTimeout(this.openingHintTimer); }

  @Monitor('opening')
  private syncOpeningHint(): void {
    clearTimeout(this.openingHintTimer);
    this.openingHintVisible = false;
    if (this.opening) {
      this.openingHintTimer = setTimeout(() => { this.openingHintVisible = this.opening; }, OPENING_HINT_DELAY_MS);
    }
  }

  private hasSource(): boolean {
    return this.source.length > 0 && this.source !== this.title;
  }

  @Builder
  private rowContent() {
    Stack({ alignContent: Alignment.End }) {
      Button({ type: ButtonType.Normal }) {
        Row({ space: 14 }) {
          Stack() {
            Image(this.icon).width(20).height(20).objectFit(ImageFit.Contain)
              .fillColor($r('app.color.accent_text')).accessibilityLevel('no')
          }.width(40).height(40).flexShrink(0).borderRadius(STARWARD_RADIUS_CONTROL)
            .backgroundColor($r('app.color.accent_soft'))
          Column({ space: 4 }) {
            Text(this.title).fontSize(17).fontWeight(FontWeight.Medium).lineHeight('23.8fp')
              .fontColor($r('app.color.strong')).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
              .wordBreak(WordBreak.BREAK_WORD).width('100%')
            if (this.summarySpans.length > 0) {
              Text() {
                ForEach(this.summarySpans, (span: LegacyRichSpan) => {
                  if (span.highlight) {
                    Span(span.text).fontColor($r('app.color.highlight_text'))
                      .textBackgroundStyle({ color: $r('app.color.highlight_surface'), radius: 4 })
                  } else {
                    Span(span.text)
                  }
                }, (span: LegacyRichSpan, index: number) => `${index}:${span.highlight}:${span.text}`)
              }.fontSize(13).lineHeight('20.15fp').fontColor($r('app.color.muted'))
                .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).wordBreak(WordBreak.BREAK_WORD)
                .width('100%')
            }
            if (this.hasSource() || this.dateDisplay.mode !== 'hidden') {
              Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(10), cross: LengthMetrics.vp(3) } }) {
                if (this.hasSource()) {
                  Text(this.source).fontSize(11).lineHeight('16.5fp').fontColor($r('app.color.muted'))
                }
                if (this.dateDisplay.mode !== 'hidden') {
                  Text(formatArchiveDate(this.sentAt, this.dateDisplay, true)).fontSize(11).lineHeight('16.5fp')
                    .fontColor($r('app.color.muted')).fontFeature("'tnum' 1")
                }
              }.width('100%')
            }
          }.layoutWeight(1).constraintSize({ minWidth: 0 }).alignItems(HorizontalAlign.Start)
          if (this.unread) {
            Circle().width(8).height(8).fill($r('app.color.accent')).accessibilityText('未读')
          } else if (this.opening && this.openingHintVisible) {
            if (this.motionEnabled) {
              LoadingProgress().id(`${this.nodeId}-opening`).width(16).height(16)
                .color($r('app.color.muted')).accessibilityLevel('no')
            } else {
              Image($r('app.media.icon_dots_three')).id(`${this.nodeId}-opening`).width(16).height(16)
                .objectFit(ImageFit.Contain).fillColor($r('app.color.muted')).accessibilityLevel('no')
            }
          } else {
            Image($r('app.media.icon_arrow_right')).width(16).height(16).objectFit(ImageFit.Contain)
              .fillColor($r('app.color.muted')).accessibilityLevel('no')
          }
        }.width('100%').alignItems(VerticalAlign.Center)
          .padding({ top: 14, bottom: 14, left: 16, right: this.unread ? 52 : 16 })
      }.id(this.nodeId).width('100%').constraintSize({ minHeight: 76 }).padding(0).borderRadius(STARWARD_RADIUS_PANEL)
        .backgroundColor(Color.Transparent).stateEffect(this.motionEnabled)
        .accessibilityDescription(this.opening ? '正在打开线索' : '')
        .onClick(() => { if (!this.opening) { this.open(); } })
      if (this.unread && this.actionId.length > 0) {
        Button({ type: ButtonType.Normal }) {
          Image($r('app.media.icon_dots_three')).width(22).height(22).objectFit(ImageFit.Contain)
            .fillColor($r('app.color.subtle')).accessibilityLevel('no')
        }.id(this.actionId).width(40).height(44).padding(0).margin({ right: 6 })
          .borderRadius(STARWARD_RADIUS_ROUND).backgroundColor(Color.Transparent).stateEffect(this.motionEnabled)
          .enabled(!this.reading).accessibilityText('来信操作')
          .bindMenu([{ value: '标为已读', action: () => this.markRead() }],
            { placement: Placement.BottomRight, borderRadius: STARWARD_RADIUS_PANEL })
      }
    }.width('100%')
  }

  build() {
    Column() {
      StarwardGlassCard({ tone: this.unread ? 'active' : 'default' }) {
        this.rowContent()
      }
    }.width('100%').opacity(!this.motionEnabled || this.revealed ? 1 : 0)
      .translate({ y: !this.motionEnabled || this.revealed ? 0 : 14 })
      .animation(starwardListReveal(this.motionEnabled, this.revealDelay))
      .onAppear(() => {
        try { UIUtils.applySync(() => { this.revealed = true; }); } catch { this.revealed = true; }
      })
  }
}
