import { annualTarget, validRepeat, wearIcon, DayRules, validDayRules, MilestoneCalendar, MilestoneEntry, milestoneDays, validCalendarDay } from 'wear_common';

export const LOCAL_DATE_LIMIT: number = 128;
export const MAX_BOOK_SIZE: number = LOCAL_DATE_LIMIT + 32;

export type DateFormat = 'list' | 'full' | 'square' | 'wide' | 'large' | 'portrait';
export const DATE_FORMATS: DateFormat[] = ['list', 'full', 'square', 'wide', 'large', 'portrait'];

export class DateCrop {
  zoom: number = 100;
  x: number = 50;
  y: number = 50;
  fit: boolean = false;

  constructor(source?: DateCrop) {
    if (!source) { return; }
    this.zoom = source.zoom;
    this.x = source.x;
    this.y = source.y;
    this.fit = source.fit ?? false;
  }
}

export const DEFAULT_SHADE_COLOR: string = '#040C21';

export interface BackgroundEffects {
  shade: number;
  shadeColor?: string;
  blur?: number;
}

export class DateFrame extends DateCrop implements BackgroundEffects {
  slot: DateFormat;
  photo: string = '';
  background: number = 0;
  shade: number = 32;
  shadeColor?: string;
  blur?: number;

  constructor(slot: DateFormat, look: DateLook, common: boolean = false) {
    const override = common ? undefined : look.frames?.find((value: DateFrame) => value.slot === slot);
    super(override ?? look.crop);
    this.slot = slot;
    this.photo = override?.photo ?? look.photo;
    this.background = override?.background ?? look.background;
    const effects = override ?? look;
    this.shade = effects.shade;
    if (effects.shadeColor !== undefined) { this.shadeColor = effects.shadeColor; }
    if (effects.blur !== undefined) { this.blur = effects.blur; }
  }
}

export interface DateText {
  position: number;
  showPrefix: boolean;
}

export class PhotoLayout implements DateText {
  enabled: boolean = true;
  position: number = 3;
  showPrefix: boolean = false;

  constructor(previous?: PhotoLayout) {
    if (previous) {
      this.enabled = previous.enabled;
      this.position = previous.position;
      this.showPrefix = previous.showPrefix;
    }
  }
}

export function dateText(look: DateLook): DateText {
  return look.photoLayout?.enabled ? look.photoLayout : look;
}

export const DEFAULT_SHADOW_COLOR: string = '#091528';
export const DEFAULT_SHADOW_STRENGTH: number = 45;

export class DateLook implements DateText, BackgroundEffects {
  photoLayout?: PhotoLayout;
  photo: string = '';
  background: number = 0;
  color: string = '#FFFFFF';
  shadowColor?: string;
  shadowStrength?: number;
  position: number = 4;
  showTitle: boolean = true;
  showDate: boolean = true;
  showPrefix: boolean = true;
  shade: number = 32;
  shadeColor?: string;
  blur?: number;
  showWeekday?: boolean;
  rules?: DayRules;
  frames?: DateFrame[];
  crop?: DateCrop;
  watchIcon?: string;

  constructor(source?: DateLook, forHost: boolean = false) {
    if (!source) { return; }
    if (source.watchIcon !== undefined && !forHost) { this.watchIcon = source.watchIcon; }
    if (source.crop && !forHost) { this.crop = new DateCrop(source.crop); }
    if (source.photoLayout) { this.photoLayout = new PhotoLayout(source.photoLayout); }
    this.photo = source.photo;
    this.background = source.background;
    this.color = source.color;
    if (source.shadowColor !== undefined) { this.shadowColor = source.shadowColor; }
    if (source.shadowStrength !== undefined) { this.shadowStrength = source.shadowStrength; }
    this.position = source.position;
    this.showTitle = source.showTitle;
    this.showDate = source.showDate;
    this.showPrefix = source.showPrefix;
    this.shade = source.shade;
    if (source.shadeColor !== undefined) { this.shadeColor = source.shadeColor; }
    if (source.blur !== undefined) { this.blur = source.blur; }
    if (source.showWeekday !== undefined) { this.showWeekday = source.showWeekday; }
    if (source.frames && !forHost) { this.frames = source.frames.slice(); }
    if (source.rules) { this.rules = new DayRules('anniversary', source.rules); }
  }
}

export interface BookEntry extends MilestoneEntry {
  look?: DateLook;
}

export interface WatchDateChoice {
  entry?: BookEntry;
  pinned: boolean;
  current: boolean;
}

export function localDateId(id: string): boolean {
  return typeof id === 'string' && /^local_[0-9a-f]{32}$/.test(id);
}

export function bookDateId(id: string): boolean {
  return localDateId(id) || (typeof id === 'string' && /^[a-z0-9]{15}$/.test(id));
}

export function validDatePhoto(key: string): boolean {
  return typeof key === 'string' && /^day2?_[0-9a-f]{32}$/.test(key);
}

export function validTextColor(color: string): boolean {
  return typeof color === 'string' && /^#(?:[a-fA-F0-9]{2})?[a-fA-F0-9]{6}$/.test(color);
}

export function datePhotoKeys(look?: DateLook): string[] {
  if (!look) { return []; }
  const keys = new Set<string>();
  if (look.photo) { keys.add(look.photo); }
  for (const frame of look.frames ?? []) {
    if (frame.photo) { keys.add(frame.photo); }
  }
  return Array.from(keys);
}

export function formLook(source: DateLook, format: DateFormat): DateLook {
  const look = new DateLook(source, true);
  const frame = new DateFrame(format, source);
  look.photo = frame.photo;
  look.shade = frame.shade;
  look.shadeColor = frame.shadeColor ?? DEFAULT_SHADE_COLOR;
  look.blur = frame.blur ?? 0;
  look.background = frame.background;
  // Do not forward references to pictures for any other layout.
  look.frames = [frame];
  return look;
}

function validCrop(crop: DateCrop): boolean {
  return !!crop && (crop.fit === undefined || typeof crop.fit === 'boolean') &&
    Number.isFinite(crop.zoom) && crop.zoom >= 100 && crop.zoom <= 400 &&
    Number.isFinite(crop.x) && crop.x >= 0 && crop.x <= 100 &&
    Number.isFinite(crop.y) && crop.y >= 0 && crop.y <= 100;
}

function extraEffects(effects: BackgroundEffects): number {
  return (effects.shadeColor === undefined ? 0 : 1) + (effects.blur === undefined ? 0 : 1);
}

function validEffectColor(color?: string): boolean {
  return color === undefined || (typeof color === 'string' && /^#[a-fA-F0-9]{6}$/.test(color));
}

function validPercent(value?: number): boolean {
  return value === undefined || (Number.isInteger(value) && value >= 0 && value <= 100);
}

function validEffects(effects: BackgroundEffects): boolean {
  return Number.isInteger(effects.shade) && effects.shade >= 0 && effects.shade <= 80 &&
    validEffectColor(effects.shadeColor) && validPercent(effects.blur);
}

function validFrames(frames: DateFrame[]): boolean {
  if (!Array.isArray(frames) || frames.length > DATE_FORMATS.length) { return false; }
  const slots = new Set<DateFormat>();
  for (const frame of frames) {
    // Older installations saved the three numeric offsets without a fit mode.
    if (!validCrop(frame) || Object.keys(frame).length !== (frame.fit === undefined ? 7 : 8) + extraEffects(frame) ||
      !DATE_FORMATS.includes(frame.slot) || slots.has(frame.slot) ||
      (frame.photo !== '' && !validDatePhoto(frame.photo)) ||
      !Number.isInteger(frame.background) || frame.background < 0 || frame.background > 2 ||
      !validEffects(frame)) { return false; }
    slots.add(frame.slot);
  }
  return true;
}

function validPhotoLayout(layout: PhotoLayout): boolean {
  return !!layout && Object.keys(layout).length === 3 && typeof layout.enabled === 'boolean' &&
    typeof layout.showPrefix === 'boolean' && Number.isInteger(layout.position) &&
    layout.position >= 0 && layout.position <= 8;
}

export function validLook(look: DateLook): boolean {
  return !!look && Object.keys(look).length === 8 + extraEffects(look) +
    (look.shadowColor !== undefined ? 1 : 0) + (look.shadowStrength !== undefined ? 1 : 0) +
    (look.crop !== undefined ? 1 : 0) + (look.photoLayout !== undefined ? 1 : 0) +
    (look.rules !== undefined ? 1 : 0) + (look.watchIcon !== undefined ? 1 : 0) +
    (look.showWeekday !== undefined ? 1 : 0) + (look.frames !== undefined ? 1 : 0) &&
    (look.watchIcon === undefined || look.watchIcon === '' || !!wearIcon(look.watchIcon)) &&
    (look.crop === undefined || (validCrop(look.crop) && Object.keys(look.crop).length === 4 &&
      typeof look.crop.fit === 'boolean')) &&
    (look.photoLayout === undefined || validPhotoLayout(look.photoLayout)) &&
    (look.frames === undefined || validFrames(look.frames)) &&
    (look.rules === undefined || validDayRules(look.rules)) &&
    (look.showWeekday === undefined || typeof look.showWeekday === 'boolean') && (look.photo === '' || validDatePhoto(look.photo)) &&
    Number.isInteger(look.background) && look.background >= 0 && look.background <= 2 &&
    validEffectColor(look.shadowColor) && validPercent(look.shadowStrength) &&
    validTextColor(look.color) && Number.isInteger(look.position) && look.position >= 0 && look.position <= 8 &&
    typeof look.showTitle === 'boolean' && typeof look.showDate === 'boolean' && typeof look.showPrefix === 'boolean' &&
    validEffects(look);
}

export function validDateFields(date: string, label: string, type: string, maxLength: number = 24): boolean {
  return validCalendarDay(date) && typeof label === 'string' && label.length <= maxLength &&
    !/[\x00-\x1f\x7f-\x9f\u2028\u2029\u202a-\u202e\u2066-\u2069]/.test(label) &&
    (type === 'anniversary' || type === 'countdown');
}

export function validBookEntry(item: BookEntry): boolean {
  if (!item || !bookDateId(item.id)) { return false; }
  const local = localDateId(item.id);
  if (!local && item.look?.watchIcon !== undefined) { return false; }
  return validRepeat(item.date, item.type, item.repeat) &&
    validDateFields(item.date, item.label, item.type, local ? 24 : 8) && (!local || !!item.label.trim()) &&
    Object.keys(item).length === 4 + (item.repeat === undefined ? 0 : 1) + (item.look === undefined ? 0 : 1) &&
    (item.look === undefined || validLook(item.look));
}

export function validCalendar(value: MilestoneCalendar): boolean {
  if (!value || Object.keys(value).length !== 2 || !Array.isArray(value.items) || value.items.length > MAX_BOOK_SIZE) {
    return false;
  }
  const ids = new Set<string>();
  let local = 0;
  for (const item of value.items) {
    if (!validBookEntry(item as BookEntry) || ids.has(item.id)) { return false; }
    if (localDateId(item.id)) { local++; }
    ids.add(item.id);
  }
  return local <= LOCAL_DATE_LIMIT && ids.size - local <= 32 && value.defaultId === (value.items[0]?.id ?? '');
}

export function makeBook(items: BookEntry[]): MilestoneCalendar {
  const calendar = new MilestoneCalendar();
  calendar.items = items;
  calendar.defaultId = items[0]?.id ?? '';
  return calendar;
}

export function withDateLook(raw: MilestoneEntry, look: DateLook): BookEntry {
  const item: BookEntry = { id: raw.id, type: raw.type, label: raw.label, date: raw.date, look };
  if (raw.repeat) { item.repeat = raw.repeat; }
  return item;
}

// Replace cloud facts as a set. Only an exact, same-owner ID can inherit a local appearance.
export function syncBook(current: BookEntry[], cloud: MilestoneCalendar): MilestoneCalendar {
  const combined: BookEntry[] = cloud.items.map((raw: MilestoneEntry) => {
    const look = current.find((entry: BookEntry) => entry.id === raw.id)?.look;
    return look ? withDateLook(raw, look) : raw as BookEntry;
  });
  return makeBook(combined.concat(current.filter((entry: BookEntry) => localDateId(entry.id))));
}

export function dayName(item: BookEntry): string {
  return item.label || (item.type === 'countdown' ? '倒数日' : '纪念日');
}

export function dayNumber(item: BookEntry, now: number): number {
  return milestoneDays(annualTarget(item.date, item.repeat, now), now, item.type, item.look?.rules?.includeStart) ?? 0;
}

export function formattedDay(date: string, weekday: boolean = false, compact: boolean = false, hyphens: boolean = false): string {
  const digits = hyphens ? date : date.replace(/-/g, '.');
  if (!weekday || !validCalendarDay(date)) { return digits; }
  const day = new Date(date + 'T00:00:00Z').getUTCDay();
  return digits + (compact ? ' 周' : ' 星期') + '日一二三四五六'.charAt(day);
}

export function beijingDay(now: number): string {
  return new Date(now + 28800000).toISOString().slice(0, 10);
}

// Slider strength is the only opacity applied to the selected RGB color.
export function dateShadowTint(look: DateLook): string {
  const strength = look.shadowStrength ?? DEFAULT_SHADOW_STRENGTH;
  const color = look.shadowColor ?? DEFAULT_SHADOW_COLOR;
  const alpha = Math.round(strength * 255 / 100).toString(16).padStart(2, '0');
  return '#' + alpha + color.slice(1);
}
