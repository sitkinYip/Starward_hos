import { ArchiveDatePolicy } from '../business/ArchiveDatePolicy';
import { GameFailure } from '../business/Models';
import { JsonReader } from './JsonReader';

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
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || day.startsWith('0000')) { throw invalid(); }
  const utc: Date = new Date(day + 'T00:00:00Z');
  if (!Number.isFinite(utc.getTime()) || utc.toISOString().slice(0, 10) !== day) { throw invalid(); }
  return new ArchiveDatePolicy('custom', day);
}
