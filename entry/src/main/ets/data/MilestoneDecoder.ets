import { AnnualRepeat, validRepeat, MilestoneEntry, MilestoneCalendar, MilestoneType, validCalendarDay } from 'wear_common';
import { GameFailure } from '../business/Models';
import { JsonReader } from './JsonReader';

function invalidMilestone(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '纪念日数据异常，请刷新后重试。');
}

const reader = new JsonReader(invalidMilestone);

export function decodeMilestones(body: string, owner: string): MilestoneCalendar {
  const source = reader.parse(body);
  if (!owner || source['v'] !== 1 || source['player'] !== owner) { throw invalidMilestone(); }
  const calendar = new MilestoneCalendar();
  calendar.defaultId = reader.text(source['defaultId'], false, 15);
  const seen = new Set<string>();
  for (const value of reader.array(source['items'], 32)) {
    const raw = reader.record(value);
    const id = reader.text(raw['id'], true, 15);
    const date = reader.text(raw['date'], true, 10);
    const label = reader.text(raw['label'], false, 8);
    const type = reader.oneOf(raw['type'], ['anniversary', 'countdown']) as MilestoneType;
    if (!/^[a-z0-9]{15}$/.test(id) || seen.has(id) || !validCalendarDay(date) ||
      /[\x00-\x1f\x7f-\x9f\u2028\u2029\u202a-\u202e\u2066-\u2069]/.test(label)) {
      throw invalidMilestone();
    }
    const item: MilestoneEntry = { id, date, label, type };
    if (raw['repeat'] !== undefined) {
      const repeat = reader.oneOf(raw['repeat'], ['solar', 'lunar']) as AnnualRepeat;
      if (!validRepeat(date, type, repeat)) { throw invalidMilestone(); }
      item.repeat = repeat;
    }
    calendar.items.push(item);
    seen.add(id);
  }
  if (calendar.defaultId !== (calendar.items[0]?.id ?? '')) { throw invalidMilestone(); }
  return calendar;
}
