import { WidgetJourney } from '../business/WidgetSnapshot';
import { WidgetGlyph, WidgetPill, WidgetQuiet, WidgetRing, WidgetText } from './WidgetVisuals';

@ComponentV2
export struct JourneyWidget {
  @Require @Param summary: WidgetJourney | null;
  @Require @Param wide: boolean;

  private status(): string {
    switch (this.summary?.state) {
      case 'active': return '进行中';
      case 'ready': return '待赴';
      case 'reward': return '待领星礼';
      default: return '未读来信';
    }
  }

  private title(): string {
    if (this.summary?.state === 'reward') {
      return this.wide ? '你有 ' + this.summary.pending + ' 份收藏待领取' : '待领收藏';
    }
    if (this.summary?.state === 'inbox') { return this.wide ? '有 ' + this.summary.unread + ' 封未读来信' : '未读来信'; }
    return this.summary?.title ?? '';
  }

  private caption(): string {
    switch (this.summary?.state) {
      case 'active':
        let value: string = this.wide ? '继续探索' : '进行中';
        if (this.wide && this.summary.unread > 0) { value += ' · ' + this.summary.unread + ' 封未读来信'; }
        if (this.wide && this.summary.pending > 0) { value += ' · ' + this.summary.pending + ' 份待领'; }
        return value;
      case 'ready': return this.wide ? '查看场次详情' : '待赴新场次';
      case 'reward': return this.wide ? '前往收藏页查看领取指引' : this.summary.pending + ' 份星礼待领取';
      case 'inbox': return this.wide ? '前往来信页查看' : this.summary.unread + ' 封来信待开启';
      default: return '';
    }
  }

  @Builder
  private illustration() {
    if (this.summary?.state === 'active') {
      WidgetRing({ value: this.summary.solved, total: this.summary.total, diameter: this.wide ? 80 : 62, spark: true })
    } else {
      WidgetGlyph({ mark: this.summary?.state === 'reward' ? 'reward' :
        (this.summary?.state === 'inbox' ? 'inbox' : 'orbit'), diameter: this.wide ? 57 : 49 })
    }
  }

  @Builder
  private copy() {
    Column({ space: this.wide ? 8 : 4 }) {
      if (this.wide) {
        WidgetPill({ label: this.status(), gold: this.summary?.state === 'reward' })
      }
      WidgetText({ value: this.title(), textSize: this.wide ? 18 : 14, weight: FontWeight.Bold,
        textAlignment: this.wide ? TextAlign.Start : TextAlign.Center, lines: this.wide ? 1 : 2 })
      Row({ space: 5 }) {
        if (this.wide && this.summary?.state === 'active' && (this.summary.unread > 0 || this.summary.pending > 0)) {
          Circle().width(5).height(5).fill($r('app.color.accent')).accessibilityLevel('no')
        }
        WidgetText({ value: this.caption(), textSize: 11, color: this.summary?.state === 'reward' ?
          $r('app.color.widget_gold_text') : $r('app.color.muted'), lines: 2,
          textAlignment: this.wide ? TextAlign.Start : TextAlign.Center })
      }
    }.alignItems(this.wide ? HorizontalAlign.Start : HorizontalAlign.Center)
  }

  build() {
    if (this.summary === null) {
      WidgetQuiet({ wide: this.wide, mark: 'orbit', title: '赴星之约', subtitle: '登录开启星途' })
    } else if (this.summary.state === 'idle' || this.summary.state === 'complete') {
      WidgetQuiet({ wide: this.wide, mark: this.summary.state === 'complete' ? 'quiet' : 'orbit',
        title: this.summary.state === 'complete' ? '全场次已通关' : '星途动态',
        subtitle: this.summary.state === 'complete' ? '星海静候下一次赴约' : '暂无待赴场次' })
    } else if (this.wide) {
      Row({ space: this.summary.state === 'active' ? 20 : 24 }) {
        this.illustration()
        Column() { this.copy() }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%').padding({ left: 26, right: 18 })
    } else {
      Column({ space: 8 }) {
        this.illustration()
        this.copy()
      }.width('100%').height('100%').padding({ left: 10, right: 10, top: 22, bottom: 16 })
        .justifyContent(FlexAlign.SpaceBetween)
    }
  }
}
