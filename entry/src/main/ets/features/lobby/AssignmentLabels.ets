import { AssignmentSummary } from '../../business/Models';
import { formatYearMonthDayTime } from '../../ui/core/StarwardDateFormat';

export function assignmentTimeLabel(value: string): string {
  return value.length === 0 ? '时间待确认' : formatYearMonthDayTime(value);
}

export function assignmentLevelLabel(item: AssignmentSummary): string {
  return item.maxLevel === null ? `等级 ${item.minLevel} 及以上` : `等级 ${item.minLevel}—${item.maxLevel}`;
}
