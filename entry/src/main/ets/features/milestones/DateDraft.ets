import { AnnualRepeat, DayRules, MilestoneType } from 'wear_common';
import { beijingDay, BookEntry, DEFAULT_SHADE_COLOR, DateCrop, DateFormat, DateFrame, DateLook, DateText, dateText, datePhotoKeys,
  localDateId, PhotoLayout, validTextColor } from '../../business/MilestoneBook';

@ObservedV2
export class DateDraft {
  id: string = '';
  @Trace label: string = '';
  @Trace date: string = beijingDay(Date.now());
  @Trace type: MilestoneType = 'countdown';
  @Trace repeat?: AnnualRepeat;
  @Trace look: DateLook = new DateLook();
  @Trace ink: string = '#FFFFFF';
  @Trace error: string = '';
  @Trace preparing: boolean = false;
  @Trace onWatch: boolean = false;
  @Trace framing: 'shared' | 'single' | '' = '';
  private beforeFraming?: DateLook;
  private lastTarget: DateFormat = 'list';
  @Trace target: DateFormat = 'list';
  staged: string[] = [];

  beginFraming(mode: 'shared' | 'single'): void {
    if (this.framing) { return; }
    // All look edits use immutable copies, including while an import is pending.
    this.beforeFraming = this.look;
    this.target = mode === 'shared' ? 'wide' : this.lastTarget;
    this.error = '';
    this.framing = mode;
  }

  endFraming(keep: boolean): void {
    if (this.framing === 'single') { this.lastTarget = this.target; }
    if (!keep && this.beforeFraming) { this.look = this.beforeFraming; }
    this.beforeFraming = undefined;
    this.error = '';
    this.framing = '';
  }

  usedPhotos(): string[] {
    return datePhotoKeys(this.look).concat(datePhotoKeys(this.beforeFraming));
  }

  frame(): DateFrame { return new DateFrame(this.target, this.look, this.framing === 'shared'); }

  replacePhoto(key: string): void {
    if (!this.framing) { this.beginFraming('shared'); }
    this.updateFrame((frame: DateFrame) => {
      frame.photo = key;
      frame.fit = false;
      frame.zoom = 100;
      frame.x = 50;
      frame.y = 50;
    });
  }

  setCrop(crop: DateCrop): void {
    this.updateFrame((frame: DateFrame) => {
      frame.fit = crop.fit;
      frame.zoom = crop.zoom;
      frame.x = crop.x;
      frame.y = crop.y;
    });
  }

  hasFrame(): boolean { return this.look.frames?.some((frame: DateFrame) => frame.slot === this.target) === true; }

  updateFrame(update?: (frame: DateFrame) => void): void {
    const frame = this.frame();
    this.change((look: DateLook) => {
      if (this.framing === 'shared') {
        if (update) { update(frame); }
        look.photo = frame.photo;
        look.shade = frame.shade;
        look.shadeColor = frame.shadeColor ?? DEFAULT_SHADE_COLOR;
        look.blur = frame.blur ?? 0;
        look.crop = new DateCrop(frame);
        return;
      }
      const frames = (look.frames ?? []).filter((value: DateFrame) => value.slot !== this.target);
      if (update) { update(frame); frames.push(frame); }
      look.frames = frames;
    });
  }

  constructor(item?: BookEntry) {
    if (item) {
      this.id = item.id;
      this.label = item.label;
      this.date = item.date;
      this.type = item.type;
      this.repeat = item.repeat;
      if (item.look) { this.look = new DateLook(item.look); }
      this.ink = this.look.color;
    }
  }

  layout(photo: boolean): void {
    if (photo === !!this.look.photoLayout?.enabled) { return; }
    this.change((look: DateLook) => {
      const style = look.photoLayout ?? new PhotoLayout();
      style.enabled = photo;
      look.photoLayout = style;
    });
  }

  text(): DateText { return dateText(this.look); }

  changeText(update: (text: DateText) => void): void {
    this.change((look: DateLook) => { update(dateText(look)); });
  }

  rules(): DayRules { return this.look.rules ?? new DayRules(this.type); }

  setRule(update: (rules: DayRules) => void): void {
    const rules = new DayRules(this.type, this.rules());
    update(rules);
    this.change((look: DateLook) => { look.rules = rules; });
  }

  setType(type: MilestoneType, repeat?: AnnualRepeat): void {
    this.repeat = type === 'countdown' ? repeat : undefined;
    if (type === this.type) { return; }
    this.type = type;
    this.setRule((rules: DayRules) => { rules.includeStart = type === 'anniversary'; });
  }

  local(): boolean { return !this.id || localDateId(this.id); }

  preview(): BookEntry {
    const item: BookEntry = { id: this.id, date: this.date, type: this.type, label: this.label.trim(), look: this.look };
    if (this.repeat) { item.repeat = this.repeat; }
    return item;
  }

  change(update: (look: DateLook) => void): void {
    const look = new DateLook(this.look);
    update(look);
    this.look = look;
    this.error = '';
  }

  color(value: string): void {
    this.ink = value;
    if (validTextColor(value)) { this.change((look: DateLook) => { look.color = value; }); }
  }
}
