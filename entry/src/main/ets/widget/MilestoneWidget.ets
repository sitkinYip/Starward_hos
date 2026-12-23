import { photoVariant } from '../business/DatePhotoPlan';
import { BookEntry, DateFormat } from '../business/MilestoneBook';
import { WidgetMilestone } from '../business/WidgetMilestone';
import { DateArtwork } from '../ui/primitives/DateArtwork';
import { WidgetQuiet } from './WidgetVisuals';

@ComponentV2
export struct MilestoneWidget {
  @Require @Param summary: WidgetMilestone | undefined;
  @Event open: () => void = () => {};
  @Require @Param wide: boolean;

  @Computed
  get format(): DateFormat {
    return this.summary?.look?.frames?.[0]?.slot ?? (this.wide ? 'wide' : 'square');
  }

  @Computed
  get item(): BookEntry {
    const summary = this.summary ?? new WidgetMilestone();
    return { id: '', label: summary.label, type: summary.type, date: summary.date, repeat: summary.repeat, look: summary.look };
  }

  @Computed
  get source(): string {
    const frame = this.item.look?.frames?.[0];
    return frame?.photo ? 'memory://' + photoVariant(frame) : '';
  }

  build() {
    Stack() {
      if (!this.summary || !this.summary.date) {
        WidgetQuiet({ wide: this.wide, mark: 'orbit', title: '星约纪念日',
          subtitle: this.summary ? '打开应用添加日期' : '打开应用同步日期' }).onClick(() => this.open())
      } else {
        DateArtwork({ item: this.item, now: Math.max(Date.now(), this.summary.refreshAt - 1), format: this.format,
          source: this.source })
          .onClick(() => this.open())
      }
    }.width('100%').height('100%')
  }
}
