import { ArchiveDatePolicy } from './ArchiveDatePolicy';
import { GameplayClue } from './GameplayModels';
import { LegacyRichSpan, legacyPreviewPlainText, legacyPreviewSpans } from './LegacyRichContent';

export type MailboxArchiveCategory = 'star_letters' | 'session_clues';
export type StarLetterOrigin = 'grant' | 'finale';
export const MAILBOX_ARCHIVE_LIMIT: number = 24;
const STAR_LETTER_PREVIEW_MAX_LENGTH: number = 240;

export class StarLetterEntry {
  id: string = '';
  assignmentId: string = '';
  contentId: string = '';
  title: string = '';
  description: string = '';
  sessionTitle: string = '';
  sentAt: string = '';
  dateDisplay: ArchiveDatePolicy = new ArchiveDatePolicy();
  origin: StarLetterOrigin = 'grant';
}

export class SessionClueEntry {
  id: string = '';
  assignmentId: string = '';
  clueId: string = '';
  sessionTitle: string = '';
  title: string = '';
  unlockedAt: string = '';
  dateDisplay: ArchiveDatePolicy = new ArchiveDatePolicy();
}

export class MailboxArchivePage {
  readonly category: MailboxArchiveCategory;
  letters: StarLetterEntry[] = [];
  clues: SessionClueEntry[] = [];
  nextCursor: string | null = null;

  constructor(category: MailboxArchiveCategory) { this.category = category; }
}

export class MailboxClueDetail {
  readonly item: SessionClueEntry;
  readonly clue: GameplayClue;

  constructor(item: SessionClueEntry, clue: GameplayClue) {
    this.item = item;
    this.clue = clue;
  }
}

/** 解析星海信笺列表摘要并抑制与主/副标题重复或仅含媒体的空摘要。 */
export function starLetterSummarySpans(entry: StarLetterEntry): LegacyRichSpan[] {
  const spans: LegacyRichSpan[] = legacyPreviewSpans(entry.description, true, STAR_LETTER_PREVIEW_MAX_LENGTH);
  const plain: string = legacyPreviewPlainText(spans).trim();
  if (plain.length === 0 || plain === entry.title.trim() || plain === entry.sessionTitle.trim()) {
    return [];
  }
  return spans;
}
