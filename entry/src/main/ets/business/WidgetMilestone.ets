import { AnnualRepeat, validRepeat, MilestoneCalendar, MilestoneType, nextMilestoneTick, selectMilestone } from 'wear_common';
import { BookEntry, DateFormat, DateLook, formLook, validDateFields, validLook } from './MilestoneBook';

// Only this instance's selected item crosses the form boundary.
export class WidgetMilestone {
  date: string = '';
  label: string = '';
  type: MilestoneType = 'anniversary';
  repeat?: AnnualRepeat;
  refreshAt: number = 0;
  look?: DateLook;
}

export function validWidgetMilestone(value: WidgetMilestone): boolean {
  if (!value ||
    Object.keys(value).length !== (value.look === undefined ? 4 : 5) + (value.repeat === undefined ? 0 : 1) ||
    !validRepeat(value.date, value.type, value.repeat) ||
    (value.look !== undefined && !validLook(value.look)) || !Number.isSafeInteger(value.refreshAt)) { return false; }
  if (value.date === '') {
    return value.label === '' && value.type === 'anniversary' && value.refreshAt === 0 && value.look === undefined;
  }
  const frame = value.look?.frames?.[0];
  return !!frame && value.look?.frames?.length === 1 && frame.slot !== 'list' && frame.slot !== 'full' &&
    frame.photo === value.look.photo && value.refreshAt > 0 && validDateFields(value.date, value.label, value.type);
}

export function widgetMilestone(calendar: MilestoneCalendar, preferred: string, now: number,
  format: DateFormat = 'square'): WidgetMilestone {
  const view = new WidgetMilestone();
  const selected = selectMilestone(calendar, preferred) ?? selectMilestone(calendar);
  if (!selected) { return view; }
  view.look = formLook((selected as BookEntry).look ?? new DateLook(), format);
  view.date = selected.date;
  view.label = selected.label;
  view.type = selected.type;
  if (selected.repeat) { view.repeat = selected.repeat; }
  view.refreshAt = now + nextMilestoneTick(now);
  return view;
}
