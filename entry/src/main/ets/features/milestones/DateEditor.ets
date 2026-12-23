import { WatchIconPicker } from './WatchIconPicker';
import { annualLabel, annualTarget, DayRules, milestonePrefix } from 'wear_common';
import { STARWARD_PAGE_TRANSITION_MS } from '../../ui/core/StarwardMotion';
import { applyDateUpdate } from './DateMotion';
import { SegmentButtonV2Items } from '@kit.ArkUI';
import { DateCrop, DateLook, DateText, dayNumber, DEFAULT_SHADOW_COLOR, DEFAULT_SHADOW_STRENGTH,
  localDateId, validTextColor } from '../../business/MilestoneBook';
import { DATE_SCENES } from './DateFramingEditor';
import { DateDraft } from './DateDraft';
import { MilestoneBookViewModel } from './MilestoneBookViewModel';
import { StarwardFeedback } from '../../ui/core/StarwardFeedback';
import { StarwardKeyboard } from '../../ui/core/StarwardKeyboard';
import { InlineError } from '../../ui/core/ErrorMessages';
import { STARWARD_RADIUS_PANEL } from '../../ui/core/StarwardRadii';
import { DateArtwork } from '../../ui/primitives/DateArtwork';
import { LabeledInput } from '../../ui/primitives/LabeledInput';
import { DateBackgroundControls } from './DateBackgroundControls';
import { StarwardChoice, StarwardColorPicker, StarwardPercentSlider } from '../../ui/primitives/StarwardAppearanceControls';
import { StarwardGlassCard } from '../../ui/primitives/StarwardGlassCard';
import { SecondaryAction } from '../../ui/primitives/SecondaryAction';

@ComponentV2
export struct DateEditor {
  @Require @Param book: MilestoneBookViewModel;
  @Require @Param draft: DateDraft;
  @Require @Param now: number;
  @Param keyboard: boolean = false;
  @Param bottomInset: number = 0;
  @Param reducedMotion: boolean = true;

  private readonly types = new SegmentButtonV2Items([{ text: '倒数日' }, { text: '纪念日' }, { text: '每年循环' }]);
  private readonly calendars = new SegmentButtonV2Items([{ text: '公历' }, { text: '农历' }]);
  private readonly layouts = new SegmentButtonV2Items([{ text: '经典' }, { text: '写真' }]);
  private readonly horizontal = new SegmentButtonV2Items([{ text: '靠左' }, { text: '居中' }, { text: '靠右' }]);
  private readonly vertical = new SegmentButtonV2Items([{ text: '顶部' }, { text: '中部' }, { text: '底部' }]);

  @Computed
  get frameLabel(): string {
    const count = this.draft.look.frames?.length ?? 0;
    return count ? '分别取景 · ' + count + ' 种' : '分别取景';
  }

  @Computed
  get prefixLabel(): string {
    const days = dayNumber(this.draft.preview(), this.now);
    return '显示前缀「' + milestonePrefix(days, this.draft.type, this.draft.rules()) + '」';
  }

  @Computed
  get dateLabel(): string {
    return this.draft.repeat ? annualLabel(this.draft.date, this.draft.repeat) : this.draft.date;
  }

  // Animate discrete layout changes only. Typing, slider values and crop
  // gestures stay directly coupled to the user's input.
  private changeLayout(update: () => void): void {
    if (this.reducedMotion) { update(); return; }
    this.getUIContext().animateTo({ duration: STARWARD_PAGE_TRANSITION_MS, curve: Curve.EaseOut },
      () => applyDateUpdate(update));
  }

  private festival(): void {
    const repeat = this.draft.repeat;
    if (!repeat) { return; }
    // Use an actual occurrence as the picker selection, including across Chinese New Year.
    this.draft.date = annualTarget(repeat === 'solar' ? '2024-01-01' : '2024-02-10', repeat, this.now);
    this.draft.error = '';
  }

  private chooseDay(): void {
    const draft = this.draft;
    StarwardKeyboard.dismiss(this.getUIContext());
    const parts = draft.date.split('-');
    this.getUIContext().showDatePickerDialog({
      lunar: draft.repeat === 'lunar', start: new Date(1900, 0, 1), end: new Date(2100, 11, 31),
      selected: new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2])),
      onDateAccept: (value: Date) => {
        if (this.book.draft !== draft) { return; }
        draft.date = value.getFullYear() + '-' + (value.getMonth() + 1).toString().padStart(2, '0') +
          '-' + value.getDate().toString().padStart(2, '0');
        draft.error = '';
      }
    });
  }

  private confirmDelete(): void {
    const draft = this.draft;
    StarwardFeedback.confirm(this.getUIContext(), '删除这个日子？', '本机保存的日期和卡片背景将一起删除，无法撤销。', () => {
      if (draft === this.book.draft) { this.book.remove(draft.id); }
    });
  }

  @Builder
  private detail() {
    StarwardGlassCard({ clipContent: false }) {
      Column({ space: 12 }) {
        if (this.draft.local()) {
          StarwardChoice({ items: this.types, index: this.draft.repeat ? 2 : this.draft.type === 'countdown' ? 0 : 1,
            title: '计日方式', nodeId: 'day-type',
            choose: (index: number) => {
              this.changeLayout(() => this.draft.setType(index === 1 ? 'anniversary' : 'countdown',
                index === 2 ? this.draft.repeat ?? 'solar' : undefined));
            } })
          LabeledInput({ label: '名称', value: this.draft.label, fieldId: 'day-name', fieldLimit: 24,
            placeholder: this.draft.type === 'countdown' ? '例如，一起去看海' : '例如，第一次见面',
            changed: (value: string) => { this.draft.label = value; this.draft.error = ''; } })
          if (this.draft.repeat) {
            StarwardChoice({ items: this.calendars, index: this.draft.repeat === 'lunar' ? 1 : 0,
              nodeId: 'day-calendar', title: '循环历法',
              choose: (index: number) => { this.draft.repeat = index === 1 ? 'lunar' : 'solar'; } })
          }
          Button({ type: ButtonType.Normal }) {
            Row({ space: 8 }) {
              Text(this.draft.type === 'countdown' ? '目标日期' : '纪念日期').fontSize(15)
                .fontColor($r('app.color.text')).layoutWeight(1)
              Text(this.dateLabel).fontSize(16).fontColor($r('app.color.accent_text')).fontFeature("'tnum' 1")
              SymbolGlyph($r('sys.symbol.chevron_right')).fontSize('14vp').fontColor([$r('app.color.muted')])
            }.width('100%')
          }.id('day-date').width('100%').padding(0).height(46).backgroundColor(Color.Transparent)
            .onClick(() => this.chooseDay())
          if (this.draft.repeat) {
            Row({ space: 6 }) {
              Text('下次 ' + annualTarget(this.draft.date, this.draft.repeat, this.now)).fontSize(14)
                .fontColor($r('app.color.muted')).fontFeature("'tnum' 1").layoutWeight(1)
              SecondaryAction({ label: this.draft.repeat === 'lunar' ? '设为春节' : '设为元旦', nodeId: 'day-festival',
                reducedMotion: this.reducedMotion, tone: 'soft', action: () => this.festival() })
            }.width('100%')
          }
        } else {
          if (this.draft.repeat) {
            Text(this.dateLabel + ' · 下次 ' + annualTarget(this.draft.date, this.draft.repeat, this.now))
              .fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.text'))
          }
          Text('名称和日期跟随账号同步，外观仅保存在这台设备上。')
            .fontSize(14).lineHeight('22fp').fontColor($r('app.color.muted'))
        }
        Divider().color($r('app.color.border'))
        this.toggleRow('固定到手表', 'day-watch', () => this.draft.onWatch,
          (value: boolean) => { this.draft.onWatch = value; })
        Text(this.draft.onWatch ? '保存后手表只显示这条日期。照片不会传到手表。' :
          (this.book.watchId && this.book.watchId !== this.draft.id ?
            '手表已固定其他日期。开启后将替换当前选择。' : '未固定日期时，手表跟随后台默认。'))
          .fontSize(13).lineHeight('20fp').fontColor($r('app.color.muted'))
        if (this.draft.local()) {
          WatchIconPicker({ draft: this.draft })
        }
        Divider().color($r('app.color.border'))
        this.toggleRow('包含起始日', 'day-include-start', () => this.draft.rules().includeStart, (value: boolean) =>
          this.draft.setRule((rules: DayRules) => { rules.includeStart = value; }))
        Text(this.draft.type === 'countdown' ?
          (this.draft.rules().includeStart ? '把今天也算进倒数，多计 1 天。目标日仍显示当天文案。' : '按相隔天数倒数，目标日显示当天文案。') :
          (this.draft.rules().includeStart ? '从起始日当天算起，记为第 1 天。' : '起始日显示当天文案，第二天显示已过 1 天。'))
          .fontSize(13).lineHeight('20fp').fontColor($r('app.color.muted'))
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  private wording() {
    StarwardGlassCard({ clipContent: false }) {
      Column({ space: 14 }) {
        Text('计日文案').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.strong'))
        Text('留空使用默认文案。手机、桌面和支持此功能的手表共用。')
          .fontSize(13).lineHeight('20fp').fontColor($r('app.color.muted'))
        LabeledInput({ label: '当天文案', placeholder: '就是今天', fieldId: 'day-today', fieldLimit: 16,
          value: this.draft.rules().today,
          changed: (value: string) => this.draft.setRule((rules: DayRules) => { rules.today = value; }) })
        Row({ space: 12 }) {
          LabeledInput({ label: '倒数时', placeholder: '还有', fieldId: 'day-before', fieldLimit: 6,
            value: this.draft.rules().before,
            changed: (value: string) => this.draft.setRule((rules: DayRules) => { rules.before = value; }) }).layoutWeight(1)
          if (this.draft.type === 'anniversary' && this.draft.rules().includeStart) {
            LabeledInput({ label: '纪念日计数', placeholder: '第', fieldId: 'day-ordinal', fieldLimit: 6,
              value: this.draft.rules().ordinal,
              changed: (value: string) => this.draft.setRule((rules: DayRules) => { rules.ordinal = value; }) }).layoutWeight(1)
          } else if (!this.draft.repeat) {
            LabeledInput({ label: '日期过后', placeholder: '已过', fieldId: 'day-after', fieldLimit: 6,
              value: this.draft.rules().after,
              changed: (value: string) => this.draft.setRule((rules: DayRules) => { rules.after = value; }) }).layoutWeight(1)
          }
        }.width('100%')
        LabeledInput({ label: '数字后缀', placeholder: '天', fieldId: 'day-unit', fieldLimit: 4,
          value: this.draft.rules().unit,
          changed: (value: string) => this.draft.setRule((rules: DayRules) => { rules.unit = value; }) })
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  private backgrounds() {
    StarwardGlassCard({ clipContent: false }) {
      Column({ space: 12 }) {
        Row({ space: 6 }) {
          Text('共用背景').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.strong')).layoutWeight(1)
          Select(DATE_SCENES).selected(this.draft.look.photo ? -1 : this.draft.look.background)
            .value(this.draft.look.photo ? '相册' : DATE_SCENES[this.draft.look.background].value)
            .id('day-scene').enabled(!this.draft.preparing).height(44)
            .onSelect((index: number) => {
              this.draft.change((look: DateLook) => { look.photo = ''; look.background = index; look.crop = new DateCrop(); });
            })
          SecondaryAction({ label: this.draft.preparing ? '处理中…' : '选照片', nodeId: 'day-photo', tone: 'soft',
            actionEnabled: !this.draft.preparing, reducedMotion: this.reducedMotion,
            action: () => { StarwardKeyboard.dismiss(this.getUIContext()); void this.book.pickPhoto(); } })
        }.width('100%')
        DateBackgroundControls({ book: this.book, draft: this.draft })
        Text('默认共用一张背景。列表、全屏和各尺寸桌面卡片可分别换图和调整取景。')
          .fontSize(13).lineHeight('20fp').fontColor($r('app.color.muted'))
        Row({ space: 8 }) {
          if (this.draft.look.photo || this.draft.look.background === 0) {
            SecondaryAction({ label: '裁剪共用背景', nodeId: 'day-crop', tone: 'soft', fullWidth: true,
              actionEnabled: !this.draft.preparing, reducedMotion: this.reducedMotion,
              action: () => { StarwardKeyboard.dismiss(this.getUIContext()); this.draft.beginFraming('shared'); } })
              .layoutWeight(1)
          }
          SecondaryAction({ label: this.frameLabel, nodeId: 'day-frames', tone: 'soft', fullWidth: true,
            actionEnabled: !this.draft.preparing, reducedMotion: this.reducedMotion,
            action: () => { StarwardKeyboard.dismiss(this.getUIContext()); this.draft.beginFraming('single'); } })
            .layoutWeight(1)
        }.width('100%')
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  private toggleRow(label: string, id: string, checked: () => boolean, change: (value: boolean) => void) {
    Row() {
      Text(label).fontSize(15).fontColor($r('app.color.text')).layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: checked() }).id(id).accessibilityText(label)
        .selectedColor($r('app.color.accent')).onChange((value: boolean) => change(value))
    }.width('100%').constraintSize({ minHeight: 46 })
  }

  @Builder
  private textControls() {
    StarwardGlassCard({ clipContent: false }) {
      Column({ space: 10 }) {
        Text('卡片版式').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.strong'))
        StarwardChoice({ items: this.layouts, index: this.draft.look.photoLayout?.enabled ? 1 : 0,
          title: '卡片版式', nodeId: 'day-layout',
          choose: (index: number) => this.changeLayout(() => this.draft.layout(index === 1)) })
        Row() {
          Text(this.prefixLabel).fontSize(15).fontColor($r('app.color.text')).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.draft.text().showPrefix })
            .id('day-show-prefix').accessibilityText(this.prefixLabel).selectedColor($r('app.color.accent'))
            .onChange((value: boolean) => this.draft.changeText((text: DateText) => { text.showPrefix = value; }))
        }.width('100%').constraintSize({ minHeight: 46 })
        Divider().color($r('app.color.border'))
        StarwardColorPicker({ label: '文字颜色', nodeId: 'day-color', colorValue: this.draft.ink, favorites: this.book.favorites,
          changed: (color: string) => this.draft.color(color),
          saved: (colors: string[]) => this.book.saveFavorites(colors, this.draft) })
        StarwardColorPicker({ label: '阴影颜色', nodeId: 'day-shadow-color',
          colorValue: this.draft.look.shadowColor ?? DEFAULT_SHADOW_COLOR, favorites: this.book.favorites,
          changed: (color: string) => {
            if (validTextColor(color)) {
              this.draft.change((look: DateLook) => { look.shadowColor = '#' + color.slice(-6); });
            }
          },
          saved: (colors: string[]) => this.book.saveFavorites(colors, this.draft) })
        StarwardPercentSlider({ label: '阴影强度', nodeId: 'day-shadow-strength',
          percent: this.draft.look.shadowStrength ?? DEFAULT_SHADOW_STRENGTH, dragOnly: true,
          changed: (value: number) => this.draft.change((look: DateLook) => { look.shadowStrength = value; }) })
        Divider().color($r('app.color.border'))
        Text('文字位置').fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.strong'))
        StarwardChoice({ items: this.horizontal, index: this.draft.text().position % 3,
          title: '水平位置', nodeId: 'day-horizontal', choose: (index: number) => {
            this.changeLayout(() => this.draft.changeText((text: DateText) => {
              text.position = Math.floor(text.position / 3) * 3 + index;
            }));
          } })
        StarwardChoice({ items: this.vertical, index: Math.floor(this.draft.text().position / 3),
          title: '垂直位置', nodeId: 'day-vertical', choose: (index: number) => {
            this.changeLayout(() => this.draft.changeText((text: DateText) => {
              text.position = index * 3 + text.position % 3;
            }));
          } })
        Divider().color($r('app.color.border'))
        this.toggleRow('显示名称', 'day-show-title', () => this.draft.look.showTitle, (value: boolean) =>
          this.draft.change((look: DateLook) => { look.showTitle = value; }))
        this.toggleRow('显示日期', 'day-show-date', () => this.draft.look.showDate, (value: boolean) =>
          this.draft.change((look: DateLook) => { look.showDate = value; }))
        if (this.draft.look.showDate) {
          this.toggleRow('显示星期', 'day-show-weekday', () => this.draft.look.showWeekday === true, (value: boolean) =>
            this.draft.change((look: DateLook) => { look.showWeekday = value; }))
        }
        Text('列表始终保留名称，方便查找。').fontSize(13).fontColor($r('app.color.muted'))
      }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
    }
  }

  build() {
    Column({ space: 10 }) {
      if (!this.keyboard) {
        Stack() {
          DateArtwork({ item: this.draft.preview(), source: this.book.image(this.draft.preview(), 'wide', true, true),
            common: true, editingPhoto: true,
            format: 'wide', now: this.now })
        }.width('100%').height(158).borderRadius(STARWARD_RADIUS_PANEL).clip(true).id('day-preview')
      }
      InlineError({ message: this.draft.error, fieldId: 'day-edit-error' })
      Scroll() {
        Column({ space: 16 }) {
          this.detail()
          this.backgrounds()
          this.textControls()
          this.wording()
          Row() {
            SecondaryAction({ label: '恢复默认外观', nodeId: 'day-reset', reducedMotion: this.reducedMotion,
              actionEnabled: !this.draft.preparing, action: () => this.book.resetLook() })
            Blank()
            if (localDateId(this.draft.id)) {
              SecondaryAction({ label: '删除日期', nodeId: 'day-delete', textColor: $r('app.color.danger_strong'),
                actionEnabled: !this.draft.preparing, reducedMotion: this.reducedMotion, action: () => this.confirmDelete() })
            }
          }.width('100%')
        }.width('100%').padding({ top: 6, bottom: this.bottomInset + 24 })
      }.layoutWeight(1).width('100%').scrollBar(BarState.Off).id('day-editor-scroll')
    }.width('100%').height('100%').padding({ left: 16, right: 16, top: 12 }).id('day-editor')
  }
}
