import { widgetAttemptTime, WidgetCompanion } from '../business/WidgetSnapshot';
import { WidgetGlyph, WidgetQuiet, WidgetRing, WidgetText } from './WidgetVisuals';

@ComponentV2
export struct CompanionWidget {
  @Require @Param summary: WidgetCompanion | null;
  @Require @Param wide: boolean;

  private color(): ResourceColor {
    return this.summary?.result === 'correct' ? $r('app.color.success') : $r('app.color.danger');
  }

  private detail(): string {
    const summary: WidgetCompanion | null = this.summary;
    if (summary === null || summary.result === 'none') { return '尚无答题记录'; }
    const status: string = summary.result === 'correct' ? (this.wide ? '回答正确' : '已答对') : '尚未解出';
    const time: string = this.wide ? widgetAttemptTime(summary.lastAt) : '';
    return '第 ' + summary.lastPosition + ' 题 · ' + status + (time.length > 0 ? ' · ' + time : '');
  }

  @Builder
  private header() {
    Row({ space: 5 }) {
      if (this.wide) { WidgetGlyph({ mark: 'spark', diameter: 9 }) }
      WidgetText({ value: (this.wide ? '同行进度 · ' : '') + (this.summary?.playerName ?? ''), textSize: 11,
        weight: FontWeight.Medium, color: $r('app.color.accent_text') }).layoutWeight(1)
      if (this.summary?.result !== 'none') {
        Circle().width(5).height(5).fill(this.color()).accessibilityLevel('no')
        if (this.wide) {
          WidgetText({ value: this.summary?.result === 'correct' ? '最近答对' : '最近答错',
            textSize: 10, color: this.color(), weight: FontWeight.Medium })
        }
      }
    }.width('100%')
  }

  build() {
    if (this.summary === null) {
      WidgetQuiet({ wide: this.wide, mark: 'missing', title: '暂无同行订阅', subtitle: '授权失效或已撤回' })
    } else if (this.wide) {
      Column({ space: 10 }) {
        this.header()
        Row({ space: 19 }) {
          WidgetRing({ value: this.summary.position, total: this.summary.total, diameter: 70 })
          Column({ space: 7 }) {
            WidgetText({ value: this.summary.title, textSize: 17, weight: FontWeight.Bold })
            WidgetText({ value: this.detail(), textSize: 11, color: $r('app.color.muted'), lines: 2 })
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        }.width('100%')
      }.width('100%').height('100%').padding({ left: 21, right: 21, top: 17, bottom: 17 })
        .justifyContent(FlexAlign.SpaceBetween)
    } else {
      Column({ space: 5 }) {
        this.header()
        WidgetRing({ value: this.summary.position, total: this.summary.total, diameter: 59 })
        Column({ space: 4 }) {
          WidgetText({ value: this.detail(), textSize: 13, weight: FontWeight.Bold, textAlignment: TextAlign.Center })
          WidgetText({ value: this.summary.title, textSize: 10, color: $r('app.color.muted'), textAlignment: TextAlign.Center })
        }
      }.width('100%').height('100%').padding({ left: 15, right: 15, top: 15, bottom: 14 })
        .justifyContent(FlexAlign.SpaceBetween)
    }
  }
}
