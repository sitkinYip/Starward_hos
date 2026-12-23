import { datePreviewTransition } from './DateMotion';
import { SegmentButtonV2Items } from '@kit.ArkUI';
import { StarwardChoice, StarwardPercentSlider } from '../../ui/primitives/StarwardAppearanceControls';
import { DateCrop, DateFrame } from '../../business/MilestoneBook';
import { InlineError } from '../../ui/core/ErrorMessages';
import { SecondaryAction } from '../../ui/primitives/SecondaryAction';
import { StarwardGlassCard } from '../../ui/primitives/StarwardGlassCard';
import { DateBackgroundControls } from './DateBackgroundControls';
import { DateDraft } from './DateDraft';
import { MilestoneBookViewModel } from './MilestoneBookViewModel';
import { DateCropSurface } from './DateCropSurface';
import { DatePreview, DateSize, DATE_FORM_SIZES } from './DatePreview';

export const DATE_SCENES: SelectOption[] = [{ value: '极光湖' }, { value: '晚霞' }, { value: '青岚' }];

@ComponentV2
export struct DateFramingEditor {
  @Require @Param book: MilestoneBookViewModel;
  @Require @Param draft: DateDraft;
  @Require @Param now: number;
  @Require @Param pageWidth: number;
  @Require @Param pageHeight: number;
  @Param topInset: number = 0;
  @Param bottomInset: number = 0;
  @Param sideInsets: number = 0;
  @Param reducedMotion: boolean = true;

  @Local private fine: boolean = false;
  private readonly fits = new SegmentButtonV2Items([{ text: '铺满裁剪' }, { text: '完整显示' }]);

  @Computed
  get shared(): boolean { return this.draft.framing === 'shared'; }
  @Computed
  get picture(): boolean { return !!this.frame.photo || this.frame.background === 0; }
  @Computed
  get sizes(): DateSize[] {
    return [new DateSize('列表卡片', 0, 'list', Math.max(1, this.pageWidth - 36 - this.sideInsets), 140),
      new DateSize('展开全屏', 0, 'full', this.pageWidth, this.pageHeight), ...DATE_FORM_SIZES];
  }

  @Computed
  get index(): number { return this.sizes.findIndex((size: DateSize) => size.format === this.draft.target); }

  @Computed
  get options(): SelectOption[] {
    return this.sizes.map((size: DateSize) => {
      const option: SelectOption = { value: size.label };
      return option;
    });
  }

  @Computed
  get frame(): DateFrame { return this.draft.frame(); }

  private reset(fit: boolean = false): void {
    const crop = new DateCrop();
    crop.fit = fit;
    this.draft.setCrop(crop);
  }

  @Builder
  private header() {
    Row({ space: 6 }) {
      Select(this.options).selected(this.index).value(this.sizes[this.index].label).height(44)
        .id('day-frame-size').enabled(!this.draft.preparing).onSelect((index: number) => {
          if (!this.sizes[index] || this.index === index) { return; }
          this.draft.target = this.sizes[index].format;
          this.draft.error = '';
        })
      Blank()
      if (this.shared) {
        Text('预览比例').fontSize(14).fontColor($r('app.color.muted'))
      } else if (this.draft.hasFrame()) {
        SecondaryAction({ label: '恢复共用背景', nodeId: 'day-frame-reset', actionEnabled: !this.draft.preparing,
          reducedMotion: this.reducedMotion, action: () => { this.draft.updateFrame(); } })
      } else {
        Text('跟随共用').fontSize(14).fontColor($r('app.color.muted'))
      }
    }.width('100%')
  }

  @Builder
  private fineControls() {
    if (this.picture) {
      StarwardPercentSlider({ label: '左右', nodeId: 'day-focus-x', percent: this.frame.x,
        changed: (value: number) => {
          this.draft.updateFrame((frame: DateFrame) => { frame.x = value; });
        } })
      StarwardPercentSlider({ label: '上下', nodeId: 'day-focus-y', percent: this.frame.y,
        changed: (value: number) => {
          this.draft.updateFrame((frame: DateFrame) => { frame.y = value; });
        } })
    }
    DateBackgroundControls({ book: this.book, draft: this.draft, framing: true })
  }

  @Builder
  private controls() {
    StarwardGlassCard({ clipContent: false }) {
      Column({ space: 4 }) {
        if (this.picture && !this.fine) {
          StarwardChoice({ items: this.fits, index: this.frame.fit ? 1 : 0, title: '照片显示方式',
            nodeId: 'day-fit', choose: (index: number) => {
              if ((index === 1) !== this.frame.fit) { this.reset(index === 1); }
            } })
          StarwardPercentSlider({ label: '缩放', nodeId: 'day-zoom', percent: this.frame.zoom,
            minimum: 100, maximum: 400, changed: (value: number) => {
              this.draft.updateFrame((frame: DateFrame) => { frame.zoom = value; });
            } })
        } else {
          this.fineControls()
        }
        Divider().color($r('app.color.border'))
        Row({ space: 4 }) {
          if (!this.shared) {
            Select(DATE_SCENES).selected(this.frame.photo ? -1 : this.frame.background)
              .value(this.frame.photo ? '相册' : DATE_SCENES[this.frame.background].value)
              .height(44).id('day-frame-scene').onSelect((index: number) => {
                if (!DATE_SCENES[index]) { return; }
                this.draft.updateFrame((frame: DateFrame) => {
                  frame.background = index;
                  frame.photo = '';
                  frame.fit = false;
                  frame.zoom = 100;
                  frame.x = 50;
                  frame.y = 50;
                });
              })
          }
          SecondaryAction({ label: this.draft.preparing ? '处理中…' : '换照片', nodeId: 'day-frame-photo',
            horizontalInset: 8, actionEnabled: !this.draft.preparing, reducedMotion: this.reducedMotion,
            action: () => { void this.book.pickPhoto(); } })
          Blank()
          if (this.picture) {
            SecondaryAction({ label: '重置', nodeId: 'day-crop-reset', horizontalInset: 8,
              reducedMotion: this.reducedMotion, action: () => this.reset(this.frame.fit) })
            SecondaryAction({ label: this.fine ? '缩放' : '微调', nodeId: 'day-fine', tone: 'soft', horizontalInset: 10,
              reducedMotion: this.reducedMotion, action: () => { this.fine = !this.fine; } })
          }
        }.width('100%')
      }.width('100%').padding({ left: 12, right: 12, top: 12, bottom: 8 }).enabled(!this.draft.preparing)
    }
  }

  build() {
    Column({ space: 10 }) {
      this.header()
      if (this.picture) {
        Stack() {
          ForEach([this.index], (size: number) => {
            DateCropSurface({ item: this.draft.preview(), frame: this.frame, common: this.shared,
              source: this.book.image(this.draft.preview(), this.sizes[size].format, true, this.shared),
              layoutSize: this.sizes[size], now: this.now, topInset: this.topInset, bottomInset: this.bottomInset,
              changed: (crop: DateCrop) => {
                if (this.index === size && this.draft.framing) { this.draft.setCrop(crop); }
              } })
              .width('100%').height('100%').transition(datePreviewTransition(this.reducedMotion))
          }, (size: number) => this.sizes[size].format)
        }.width('100%').layoutWeight(1).enabled(!this.draft.preparing)
        Text(this.frame.fit ? '同图柔化补边，拖动照片可调整位置' : '拖动照片或双指缩放，白框内为显示范围')
          .fontSize(13).lineHeight('19fp').fontColor($r('app.color.muted')).maxLines(2)
      } else {
        DatePreview({ item: this.draft.preview(), source: '', layoutSize: this.sizes[this.index],
          now: this.now, top: this.topInset, bottom: this.bottomInset, enlarge: true,
          maxHeight: Math.min(344, Math.max(96, this.pageHeight - this.topInset - this.bottomInset - 356)) })
      }
      InlineError({ message: this.draft.error, fieldId: 'day-frame-error' })
      Scroll() {
        Column({ space: 8 }) {
          this.controls()
          Text(this.shared ? '共用取景适用于跟随共用的版式。独立背景不变。' :
            '只调整当前版式。完成后，回到编辑页保存。')
            .fontSize(13).lineHeight('19fp').width('100%').fontColor($r('app.color.muted'))
        }.width('100%').padding({ top: 2, bottom: 6 })
      }.width('100%').align(Alignment.Top).scrollBar(BarState.Off)
        .constraintSize({ maxHeight: Math.min(292, Math.max(120, this.pageHeight - this.topInset - this.bottomInset - 330)) })
    }.width('100%').height('100%').padding({ left: 16, right: 16, top: 8, bottom: this.bottomInset + 6 }).id('day-framing')
  }
}
