import { annualLabel, annualTarget } from 'wear_common';
import { BookEntry, dayName, localDateId } from '../../business/MilestoneBook';
import { InlineError } from '../../ui/core/ErrorMessages';
import { STARWARD_RADIUS_CONTROL } from '../../ui/core/StarwardRadii';
import { MilestoneBookViewModel } from './MilestoneBookViewModel';

function watchDateDetail(item: BookEntry): string {
  return item.repeat ? annualLabel(item.date, item.repeat) + ' · ' + annualTarget(item.date, item.repeat, Date.now()) : item.date;
}

@ComponentV2
struct WatchDateOption {
  @Param dateId: string = '';
  @Require @Param title: string;
  @Require @Param detail: string;
  @Require @Param selected: boolean;
  @Event choose: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 10 }) {
        Column({ space: 3 }) {
          Text(this.title).fontSize(15).fontColor(this.selected ? $r('app.color.accent_text') : $r('app.color.text'))
            .fontWeight(this.selected ? FontWeight.Medium : FontWeight.Regular)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.detail).fontSize(12).fontColor($r('app.color.muted')).fontFeature("'tnum' 1")
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Radio({ value: this.dateId || 'default', group: 'wear-date' }).checked(this.selected)
          .width(20).height(20).margin(0).hitTestBehavior(HitTestMode.None).focusable(false)
          .accessibilityLevel('no')
      }.width('100%').padding({ left: 12, right: 14, top: 8, bottom: 8 })
    }.width('100%').constraintSize({ minHeight: 58 }).padding(0).borderRadius(STARWARD_RADIUS_CONTROL)
      .accessibilityText(this.title + '，' + this.detail + (this.selected ? '，已选中' : ''))
      .backgroundColor(this.selected ? $r('app.color.accent_soft') : Color.Transparent)
      .onClick(() => this.choose())
  }
}

@ComponentV2
export struct WatchDatePicker {
  @Require @Param book: MilestoneBookViewModel;
  @Local private error: string = '';

  @Computed
  get defaultName(): string {
    const first = this.book.items[0];
    if (!first || localDateId(first.id)) { return '暂无后台日期'; }
    return dayName(first) + ' · ' + watchDateDetail(first);
  }

  build() {
    Column({ space: 6 }) {
      WatchDateOption({ title: '跟随后台默认', detail: this.defaultName, selected: !this.book.watchId,
        choose: () => { this.error = this.book.selectWatch(''); } }).id('wear-date-default')
      if (this.book.items.length) {
        List({ space: 2, initialIndex: Math.max(0, this.book.items.findIndex((item: BookEntry) =>
          item.id === this.book.watchId) - 1) }) {
          Repeat<BookEntry>(this.book.items)
            .each((row: RepeatItem<BookEntry>) => {
              ListItem() {
                WatchDateOption({ dateId: row.item.id, title: dayName(row.item),
                  detail: (localDateId(row.item.id) ? '本机' : '后台') + ' · ' + watchDateDetail(row.item),
                  selected: this.book.watchId === row.item.id,
                  choose: () => { this.error = this.book.selectWatch(row.item.id); } })
              }.id('wear-date-' + row.index)
            }).key((item: BookEntry) => item.id).virtualScroll()
        }.id('wear-date-list').width('100%').height(Math.min(this.book.items.length, 3) * 60 - 2)
          .nestedScroll({ scrollForward: NestedScrollMode.SELF_FIRST, scrollBackward: NestedScrollMode.SELF_FIRST })
      }
      InlineError({ message: this.error || this.book.storageError, fieldId: 'wear-date-error' })
    }.width('100%')
  }
}
