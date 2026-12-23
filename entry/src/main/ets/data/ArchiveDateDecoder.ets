import { ArchiveDatePolicy } from '../business/ArchiveDatePolicy';
import { GameFailure } from '../business/Models';
import { JsonReader } from './JsonReader';
import { validCalendarDay } from 'wear_common';

function invalid(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '服务返回了不兼容的日期展示设置。');
}

const reader: JsonReader = new JsonReader(invalid);

export function decodeArchiveDate(value: Object | null | undefined): ArchiveDatePolicy {
  if (value === undefined) { return new ArchiveDatePolicy(); }
  const source: Record<string, Object> = reader.record(value);
  const mode: string = reader.oneOf(source['mode'], ['actual', 'custom', 'hidden']);
  if (Object.keys(source).length !== (mode === 'custom' ? 2 : 1)) { throw invalid(); }
  if (mode !== 'custom') { return new ArchiveDatePolicy(mode === 'hidden' ? 'hidden' : 'actual'); }
  const day: string = reader.text(source['date'], true, 10);
  if (!validCalendarDay(day)) { throw invalid(); }
  return new ArchiveDatePolicy('custom', day);
}
