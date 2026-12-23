import { DateLook } from '../../business/MilestoneBook';
import { DateDraft } from './DateDraft';

class WatchIconOption implements SelectOption {
  readonly value: string;
  readonly key?: string;
  readonly icon?: Resource;

  constructor(value: string, key?: string, icon?: Resource) {
    this.value = value;
    this.key = key;
    this.icon = icon;
  }
}

const MARKS: WatchIconOption[] = [
  new WatchIconOption('跟随后台'),
  new WatchIconOption('无图标', ''),
  new WatchIconOption('星环', 'orbit', $r('app.media.watch_mark_orbit')),
  new WatchIconOption('心意', 'heart', $r('app.media.watch_mark_heart')),
  new WatchIconOption('星月', 'moon', $r('app.media.watch_mark_moon')),
  new WatchIconOption('双环', 'rings', $r('app.media.watch_mark_rings')),
  new WatchIconOption('花信', 'bloom', $r('app.media.watch_mark_bloom')),
  new WatchIconOption('星罗盘', 'compass', $r('app.media.watch_mark_compass')),
  new WatchIconOption('流星', 'comet', $r('app.media.watch_mark_comet')),
  new WatchIconOption('行星', 'planet', $r('app.media.watch_mark_planet')),
  new WatchIconOption('星笺', 'letter', $r('app.media.watch_mark_letter')),
  new WatchIconOption('晶石', 'gem', $r('app.media.watch_mark_gem'))
];

@ComponentV2
export struct WatchIconPicker {
  @Require @Param draft: DateDraft;

  @Computed
  get index(): number {
    const key = this.draft.look.watchIcon;
    return Math.max(0, MARKS.findIndex((item: WatchIconOption) => item.key === key));
  }

  build() {
    Row({ space: 8 }) {
      Text('手表图标').fontSize(15).fontColor($r('app.color.text')).layoutWeight(1)
      if (MARKS[this.index].icon) {
        Image(MARKS[this.index].icon).width(36).height(36).accessibilityLevel('no')
      }
      Select(MARKS).id('day-watch-icon').height(46).selected(this.index).value(MARKS[this.index].value)
        .onSelect((index: number) => {
          if (!MARKS[index] || index === this.index) { return; }
          this.draft.change((look: DateLook) => { look.watchIcon = MARKS[index].key; })
        })
    }.width('100%')
  }
}
