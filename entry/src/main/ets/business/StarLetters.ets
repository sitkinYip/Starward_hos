import { GameplayClue } from './GameplayModels';

export type MailboxArchiveCategory = 'star_letters' | 'session_clues';
export type StarLetterOrigin = 'grant' | 'finale';
export const MAILBOX_ARCHIVE_LIMIT: number = 24;

export class StarLetterEntry {
  id: string = '';
  assignmentId: string = '';
  contentId: string = '';
  title: string = '';
  description: string = '';
  sessionTitle: string = '';
  sentAt: string = '';
  origin: StarLetterOrigin = 'grant';
}

export class SessionClueEntry {
  id: string = '';
  assignmentId: string = '';
  clueId: string = '';
  sessionTitle: string = '';
  title: string = '';
  unlockedAt: string = '';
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
