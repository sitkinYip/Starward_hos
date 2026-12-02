import { GameplayClue } from '../business/GameplayModels';
import { GameFailure } from '../business/models';
import { MAILBOX_ARCHIVE_LIMIT, MailboxArchiveCategory, MailboxArchivePage, MailboxClueDetail, SessionClueEntry,
  StarLetterEntry } from '../business/StarLetters';
import { decodeGameplayClue } from './GameplayDecoder';

function invalid(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '服务返回了不兼容的归档数据，请重试或联系管理员。');
}

function record(value: Object): Record<string, Object> {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) { throw invalid(); }
  return value as Record<string, Object>;
}

function parse(body: string): Record<string, Object> {
  try { return record(JSON.parse(body) as Object); } catch { throw invalid(); }
}

function text(row: Record<string, Object>, field: string): string {
  const value: Object = row[field];
  if (typeof value !== 'string') { throw invalid(); }
  return value as string;
}

function resourceId(row: Record<string, Object>, field: string): string {
  const value: string = text(row, field);
  if (!/^[A-Za-z0-9_-]{1,100}$/.test(value)) { throw invalid(); }
  return value;
}

function date(row: Record<string, Object>, field: string): string {
  const value: string = text(row, field);
  if (value.length > 0 && !Number.isFinite(Date.parse(value))) { throw invalid(); }
  return value;
}

function letter(row: Record<string, Object>): StarLetterEntry {
  const item: StarLetterEntry = new StarLetterEntry();
  item.id = text(row, 'id');
  item.assignmentId = resourceId(row, 'assignmentId');
  item.contentId = resourceId(row, 'contentId');
  const origin: string = text(row, 'origin');
  if (item.id !== `${item.assignmentId}:${item.contentId}` || (origin !== 'grant' && origin !== 'finale')) {
    throw invalid();
  }
  item.origin = origin;
  item.title = text(row, 'title');
  item.description = text(row, 'description');
  item.sessionTitle = text(row, 'sessionTitle');
  item.sentAt = date(row, 'sentAt');
  return item;
}

function sessionClue(row: Record<string, Object>): SessionClueEntry {
  const item: SessionClueEntry = new SessionClueEntry();
  item.id = text(row, 'id');
  item.assignmentId = resourceId(row, 'assignmentId');
  item.clueId = text(row, 'clueId');
  if (item.clueId.length === 0 || item.id !== `${item.assignmentId}:${item.clueId}`) { throw invalid(); }
  item.sessionTitle = text(row, 'sessionTitle');
  item.title = text(row, 'title');
  item.unlockedAt = date(row, 'unlockedAt');
  return item;
}

export function decodeMailboxArchive(body: string, category: MailboxArchiveCategory): MailboxArchivePage {
  const source: Record<string, Object> = parse(body);
  const items: Object = source['items'];
  const cursor: Object = source['nextCursor'];
  if (source['category'] !== category || !Array.isArray(items) || items.length > MAILBOX_ARCHIVE_LIMIT ||
    (cursor !== null && (typeof cursor !== 'string' || cursor.length === 0 || items.length === 0))) {
    throw invalid();
  }
  const page: MailboxArchivePage = new MailboxArchivePage(category);
  page.nextCursor = cursor === null ? null : cursor as string;
  const seen: Set<string> = new Set<string>();
  for (const value of items as Object[]) {
    const row: Record<string, Object> = record(value);
    if (category === 'star_letters') {
      page.letters.push(letter(row));
    } else {
      page.clues.push(sessionClue(row));
    }
    const id: string = text(row, category === 'star_letters' ? 'id' : 'assignmentId');
    if (seen.has(id)) { throw invalid(); }
    seen.add(id);
  }
  return page;
}

export function decodeMailboxClue(body: string, assignmentId: string): MailboxClueDetail {
  const source: Record<string, Object> = parse(body);
  const item: SessionClueEntry = sessionClue(record(source['item']));
  const clue: GameplayClue = decodeGameplayClue(source['clue']);
  if (item.assignmentId !== assignmentId || item.clueId !== clue.id || item.unlockedAt !== clue.unlockedAt ||
    clue.source !== 'session' || clue.kind !== 'text' || clue.trigger !== 'session_completed' ||
    clue.sessionLevel.length > 0) {
    throw invalid();
  }
  return new MailboxClueDetail(item, clue);
}
