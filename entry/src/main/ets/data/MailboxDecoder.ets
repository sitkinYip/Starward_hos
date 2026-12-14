import { GameplayClue } from '../business/GameplayModels';
import { GameFailure } from '../business/Models';
import { MAILBOX_ARCHIVE_LIMIT, MailboxArchiveCategory, MailboxArchivePage, MailboxClueDetail, SessionClueEntry,
  StarLetterEntry } from '../business/StarLetters';
import { decodeGameplayClue } from './GameplayDecoder';
import { JsonReader } from './JsonReader';
import { decodeArchiveDate } from './ArchiveDateDecoder';

function invalid(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '服务返回了不兼容的归档数据，请重试或联系管理员。');
}

const reader: JsonReader = new JsonReader(invalid);

function resourceId(row: Record<string, Object>, field: string): string {
  const value: string = reader.text(row[field]);
  if (!/^[A-Za-z0-9_-]{1,100}$/.test(value)) { throw invalid(); }
  return value;
}

function letter(row: Record<string, Object>): StarLetterEntry {
  const item: StarLetterEntry = new StarLetterEntry();
  item.id = reader.text(row['id']);
  item.assignmentId = resourceId(row, 'assignmentId');
  item.contentId = resourceId(row, 'contentId');
  const origin: string = reader.text(row['origin']);
  if (item.id !== `${item.assignmentId}:${item.contentId}` || (origin !== 'grant' && origin !== 'finale')) {
    throw invalid();
  }
  item.origin = origin;
  item.title = reader.text(row['title']);
  item.description = reader.text(row['description']);
  item.sessionTitle = reader.text(row['sessionTitle']);
  item.sentAt = reader.date(row['sentAt']);
  item.dateDisplay = decodeArchiveDate(row['dateDisplay']);
  return item;
}

function sessionClue(row: Record<string, Object>): SessionClueEntry {
  const item: SessionClueEntry = new SessionClueEntry();
  item.id = reader.text(row['id']);
  item.assignmentId = resourceId(row, 'assignmentId');
  item.clueId = reader.text(row['clueId']);
  if (item.clueId.length === 0 || item.id !== `${item.assignmentId}:${item.clueId}`) { throw invalid(); }
  item.sessionTitle = reader.text(row['sessionTitle']);
  item.title = reader.text(row['title']);
  item.unlockedAt = reader.date(row['unlockedAt']);
  item.dateDisplay = decodeArchiveDate(row['dateDisplay']);
  return item;
}

export function decodeMailboxArchive(body: string, category: MailboxArchiveCategory): MailboxArchivePage {
  const source: Record<string, Object> = reader.parse(body);
  const items: Object[] = reader.array(source['items'], MAILBOX_ARCHIVE_LIMIT);
  const cursor: Object = source['nextCursor'];
  if (source['category'] !== category ||
    (cursor !== null && (typeof cursor !== 'string' || cursor.length === 0 || items.length === 0))) {
    throw invalid();
  }
  const page: MailboxArchivePage = new MailboxArchivePage(category);
  page.nextCursor = cursor === null ? null : cursor as string;
  const seen: Set<string> = new Set<string>();
  for (const value of items) {
    const row: Record<string, Object> = reader.record(value);
    if (category === 'star_letters') {
      page.letters.push(letter(row));
    } else {
      page.clues.push(sessionClue(row));
    }
    const id: string = reader.text(row[category === 'star_letters' ? 'id' : 'assignmentId']);
    if (seen.has(id)) { throw invalid(); }
    seen.add(id);
  }
  return page;
}

export function decodeMailboxClue(body: string, assignmentId: string): MailboxClueDetail {
  const source: Record<string, Object> = reader.parse(body);
  const item: SessionClueEntry = sessionClue(reader.record(source['item']));
  const clue: GameplayClue = decodeGameplayClue(source['clue']);
  if (item.assignmentId !== assignmentId || item.clueId !== clue.id || item.unlockedAt !== clue.unlockedAt ||
    clue.source !== 'session' || clue.kind !== 'text' || clue.trigger !== 'session_completed' ||
    clue.sessionLevel.length > 0) {
    throw invalid();
  }
  return new MailboxClueDetail(item, clue);
}
