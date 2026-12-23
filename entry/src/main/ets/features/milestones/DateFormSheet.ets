import { datePreviewTransition } from './DateMotion';
import { DatePreview, DateSize, DATE_FORM_SIZES } from './DatePreview';
import { BookEntry } from '../../business/MilestoneBook';
import { InlineError } from '../../ui/core/ErrorMessages';
import { PrimaryAction } from '../../ui/primitives/PrimaryAction';
import { StarwardSheetHeader } from '../../ui/primitives/StarwardSheet';
import { MilestoneBookViewModel } from './MilestoneBookViewModel';

@ComponentV2
export struct DateFormSheet {
  @Require @Param book: MilestoneBookViewModel;
  @Require @Param entryId: string;
  @Require @Param now: number;
  @Param reducedMotion: boolean = true;
  @Param bottomInset: number = 0;
  @Event close: () => void = () => {};
  @Local private index: number = 0;
  @Local private busy: boolean = false;
  @Local private error: string = '';
  private readonly sizes: DateSize[] = DATE_FORM_SIZES;
  private readonly options: SelectOption[] = this.sizes.map((item: DateSize) => {
    const option: SelectOption = { value: item.label };
    return option;
  });

  @Computed
  get current(): BookEntry | undefined { return this.book.items.find((item: BookEntry) => item.id === this.entryId); }

  private async present(): Promise<void> {
    if (this.busy) { return; }
    this.busy = true;
    this.error = '';
    if (await this.book.add(this.entryId, this.sizes[this.index].dimension)) { this.close(); }
    else { this.error = '暂时无法打开这个尺寸，请换一个尺寸，或长按应用图标选择服务卡片。'; }
    this.busy = false;
  }

  build() {
    Column() {
      StarwardSheetHeader({ title: '添加到桌面', titleId: 'day-sheet-title', closeId: 'day-sheet-close',
        close: () => this.close() })
      Scroll() {
        Column({ space: 16 }) {
          if (this.current) {
            Stack() {
              ForEach([this.index], (size: number) => {
                if (this.current) {
                  DatePreview({ item: this.current, source: this.book.image(this.current, this.sizes[size].format),
                    now: this.now, layoutSize: this.sizes[size] })
                    .transition(datePreviewTransition(this.reducedMotion))
                }
              }, (size: number) => this.sizes[size].format)
            }.width('100%')
            Row() {
              Text('卡片尺寸').fontSize(15).fontColor($r('app.color.text')).layoutWeight(1)
              Select(this.options).selected(this.index).value(this.sizes[this.index].label).height(46)
                .id('day-size').onSelect((value: number) => {
                  if (this.busy || !this.sizes[value] || value === this.index) { return; }
                  this.index = value;
                  this.error = '';
                })
            }.width('100%')
            Text(this.sizes[this.index].format === 'portrait' ? '6 × 4 需桌面支持。登录到期后仍会继续展示日期和照片。' :
              '登录到期后，桌面仍会显示日期和照片。主动退出或切换账号时隐藏。')
              .fontSize(13).lineHeight('20fp').width('100%').fontColor($r('app.color.muted'))
            InlineError({ message: this.error, fieldId: 'day-add-error' })
            PrimaryAction({ label: '添加到桌面', nodeId: 'day-add-confirm', reducedMotion: this.reducedMotion,
              actionEnabled: !this.busy, action: () => { void this.present(); } })
          } else {
            Text('此日期已不可用。').fontSize(15).fontColor($r('app.color.muted'))
          }
        }.width('100%').padding({ left: 20, right: 20, top: 20, bottom: 18 + this.bottomInset })
      }.width('100%').layoutWeight(1)
    }.width('100%').height('100%')
  }
}
