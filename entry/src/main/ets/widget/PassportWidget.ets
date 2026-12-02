import { WidgetPassport } from '../business/WidgetSnapshot';
import { WidgetPill, WidgetQuiet, WidgetRing, WidgetText } from './WidgetVisuals';

function passportCount(value: number | null): string { return value === null ? '—' : value.toString(); }

@ComponentV2
struct PassportMetric {
  @Require @Param value: number | null;
  @Require @Param title: string;

  build() {
    Column({ space: 2 }) {
      WidgetText({ value: passportCount(this.value), textSize: 20, weight: FontWeight.Medium })
      WidgetText({ value: this.title, textSize: 10, color: $r('app.color.muted') })
    }.alignItems(HorizontalAlign.Start)
  }
}

@ComponentV2
export struct PassportWidget {
  @Require @Param summary: WidgetPassport | null;
  @Require @Param wide: boolean;

  private experience(): string {
    const profile: WidgetPassport | null = this.summary;
    if (profile === null) { return ''; }
    return profile.nextLevel === null ? '已抵达当前最高等级' :
      '当前经验 ' + profile.experience + '% · 距 Lv.' + profile.nextLevel + ' 还差 ' + profile.remainingXp + ' EXP';
  }

  @Builder
  private measure() {
    Row({ space: 8 }) {
      PassportMetric({ value: this.summary?.solved ?? null, title: '已解开' }).layoutWeight(1)
      Divider().vertical(true).height(23).color($r('app.color.widget_edge'))
      PassportMetric({ value: this.summary?.sessions ?? null, title: '场次' }).layoutWeight(1)
      Divider().vertical(true).height(23).color($r('app.color.widget_edge'))
      PassportMetric({ value: this.summary?.collected ?? null, title: '收藏' }).layoutWeight(1)
    }.width('100%')
  }

  build() {
    if (this.summary === null) {
      WidgetQuiet({ wide: this.wide, mark: 'orbit', title: '星途护照', subtitle: '登录查看星途护照' })
    } else if (this.wide) {
      Row({ space: 19 }) {
        WidgetRing({ value: this.summary.experience, total: 100, diameter: 84, rank: true,
          avatarKey: this.summary.avatarKey ?? '' })
        Column({ space: 7 }) {
          Row({ space: 5 }) {
            WidgetText({ value: this.summary.name, textSize: 19, weight: FontWeight.Bold }).layoutWeight(1)
            WidgetPill({ label: 'Lv.' + this.summary.level, gold: true, solid: true })
          }.width('100%')
          WidgetText({ value: this.experience(), textSize: 10, color: $r('app.color.muted'), lines: 2 })
          Divider().color($r('app.color.widget_edge')).margin({ top: 4, bottom: 4 })
          this.measure()
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%').padding({ left: 23, right: 20 })
    } else if (this.summary.complete) {
      WidgetQuiet({ wide: false, mark: 'quiet', title: 'Lv.' + this.summary.level + ' · 已解 ' +
        passportCount(this.summary.solved) + ' 题', subtitle: '星海静候下一次赴约',
        avatarKey: this.summary.avatarKey ?? '', experience: this.summary.experience })
    } else {
      Column({ space: 6 }) {
        Row({ space: 5 }) {
          WidgetRing({ value: this.summary.experience, total: 100, diameter: 51, rank: true,
            avatarKey: this.summary.avatarKey ?? '' })
          Blank()
          WidgetPill({ label: 'Lv.' + this.summary.level, gold: true, solid: true })
        }.width('100%')
        Column({ space: 6 }) {
          WidgetText({ value: this.summary.name, textSize: 16, weight: FontWeight.Bold })
          WidgetText({ value: passportCount(this.summary.solved) + ' 解开 · ' + passportCount(this.summary.sessions) +
            ' 场次 · ' + passportCount(this.summary.collected) + ' 收藏', textSize: 10, lines: 2,
            color: $r('app.color.muted'), weight: FontWeight.Medium })
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%').padding({ left: 15, right: 15, top: 17, bottom: 17 })
        .justifyContent(FlexAlign.SpaceBetween)
    }
  }
}
