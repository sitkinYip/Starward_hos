import { BackgroundEffects, DEFAULT_SHADE_COLOR, validTextColor } from '../../business/MilestoneBook';
import { StarwardColorPicker, StarwardPercentSlider } from '../../ui/primitives/StarwardAppearanceControls';
import { DateDraft } from './DateDraft';
import { MilestoneBookViewModel } from './MilestoneBookViewModel';

@ComponentV2
export struct DateBackgroundControls {
  @Require @Param draft: DateDraft;
  @Require @Param book: MilestoneBookViewModel;
  @Param framing: boolean = false;

  @Computed
  get effects(): BackgroundEffects { return this.framing ? this.draft.frame() : this.draft.look; }

  private change(update: (effects: BackgroundEffects) => void): void {
    if (this.framing) { this.draft.updateFrame(update); }
    else { this.draft.change(update); }
  }

  build() {
    Column() {
      StarwardColorPicker({ label: '遮罩颜色', nodeId: this.framing ? 'day-frame-tint' : 'day-tint',
        colorValue: this.effects.shadeColor ?? DEFAULT_SHADE_COLOR, favorites: this.book.favorites,
        changed: (color: string) => {
          // The strength slider owns opacity, even for a translucent favorite.
          if (validTextColor(color)) { this.change((e: BackgroundEffects) => { e.shadeColor = '#' + color.slice(-6); }); }
        },
        saved: (colors: string[]) => this.book.saveFavorites(colors, this.draft) })
      StarwardPercentSlider({ label: '遮罩', nodeId: this.framing ? 'day-frame-shade' : 'day-shade',
        percent: this.effects.shade, maximum: 80, dragOnly: true,
        changed: (value: number) => this.change((e: BackgroundEffects) => { e.shade = value; }) })
      StarwardPercentSlider({ label: '模糊', nodeId: this.framing ? 'day-frame-blur' : 'day-blur',
        percent: this.effects.blur ?? 0, dragOnly: true,
        changed: (value: number) => this.change((e: BackgroundEffects) => { e.blur = value; }) })
    }.width('100%')
  }
}
