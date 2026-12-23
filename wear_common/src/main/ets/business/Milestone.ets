import { AnnualRepeat } from './Recurrence';

const DAY_MS: number = 86400000;
const CHINA_OFFSET_MS: number = 8 * 3600000;

export type MilestoneType = 'anniversary' | 'countdown';

export interface Milestone { date: string; label: string; type?: MilestoneType; repeat?: AnnualRepeat; }

export interface MilestoneEntry {
  id: string;
  date: string;
  label: string;
  type: MilestoneType;
  repeat?: AnnualRepeat;
}

export class MilestoneCalendar {
  items: MilestoneEntry[] = [];
  defaultId: string = '';
}

// A card's own selected date does not change the default for other cards or the watch.
export function selectMilestone(calendar: MilestoneCalendar, preferredId: string = ''): MilestoneEntry | null {
  const id = preferredId || calendar.defaultId;
  return calendar.items.find((item: MilestoneEntry) => item.id === id) ?? null;
}

export function validCalendarDay(day: string): boolean {
  if (typeof day !== 'string' || day.length !== 10 || !/^\d{4}-\d{2}-\d{2}$/.test(day) || day.startsWith('0000')) { return false; }
  const utc: Date = new Date(day + 'T00:00:00Z');
  return Number.isFinite(utc.getTime()) && utc.toISOString().slice(0, 10) === day;
}

export class DayRules {
  includeStart: boolean = true;
  hidePrefix?: boolean;
  today: string = '';
  before: string = '';
  after: string = '';
  ordinal: string = '';
  unit: string = '';

  constructor(type: MilestoneType = 'anniversary', source?: DayRules) {
    this.includeStart = type === 'anniversary';
    if (source) {
      this.includeStart = source.includeStart;
      if (source.hidePrefix !== undefined) { this.hidePrefix = source.hidePrefix; }
      this.today = source.today;
      this.before = source.before;
      this.after = source.after;
      this.ordinal = source.ordinal;
      this.unit = source.unit;
    }
  }
}

function validPhrase(value: string, max: number): boolean {
  if (typeof value !== 'string' || value.length > max || value.trim() !== value ||
    /[\x00-\x1f\x7f-\x9f\u2028\u2029\u202a-\u202e\u2066-\u2069]/.test(value)) { return false; }
  try { encodeURIComponent(value); return true; } catch { return false; }
}

export function validDayRules(rules: DayRules): boolean {
  return !!rules && Object.keys(rules).length === (rules.hidePrefix === undefined ? 6 : 7) &&
    (rules.hidePrefix === undefined || typeof rules.hidePrefix === 'boolean') && typeof rules.includeStart === 'boolean' &&
    validPhrase(rules.today, 16) && validPhrase(rules.before, 6) && validPhrase(rules.after, 6) &&
    validPhrase(rules.ordinal, 6) && validPhrase(rules.unit, 4);
}

export function customDayRules(rules: DayRules, type: MilestoneType): boolean {
  return rules.hidePrefix === true || rules.includeStart !== (type === 'anniversary') || !!rules.today || !!rules.before ||
    !!rules.after || !!rules.ordinal || !!rules.unit;
}

export function milestonePrefix(days: number, type: MilestoneType, rules?: DayRules): string {
  if (days < 0) { return rules?.before || '还有'; }
  return type === 'countdown' || rules?.includeStart === false ? rules?.after || '已过' : rules?.ordinal || '第';
}

// Anniversaries can count the first day. Countdowns can count today while the target is ahead.
// Reaching a countdown target always shows the chosen arrival message.
export function milestoneDays(day: string, now: number, type: MilestoneType = 'anniversary',
  includeStart: boolean = type === 'anniversary'): number | null {
  if (!validCalendarDay(day) || !Number.isFinite(now)) { return null; }
  const days: number = Math.floor((now + CHINA_OFFSET_MS) / DAY_MS) - Date.parse(day + 'T00:00:00Z') / DAY_MS;
  if (type === 'countdown') { return days < 0 && includeStart ? days - 1 : days; }
  return days < 0 || !includeStart ? days : days + 1;
}

export function nextMilestoneTick(now: number): number {
  return DAY_MS - (now + CHINA_OFFSET_MS) % DAY_MS;
}
