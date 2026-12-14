import { GameNotification } from '../../business/GameNotification';
import { journeyNotificationPreviewSpans } from '../../business/JourneyNotificationContent';
import { legacyPreviewKey } from '../../business/LegacyRichContent';
import { AssignmentSummary } from '../../business/Models';
import { SessionClueEntry, StarLetterEntry } from '../../business/StarLetters';

// 长度前缀避免不同字段值拼出相同的标识。
function keyFields(fields: string[]): string {
  return fields.map((field: string) => `${field.length}:${field}`).join('');
}

export function journeyNotificationKey(note: GameNotification,
  previewKey: string = legacyPreviewKey(journeyNotificationPreviewSpans(note.content))): string {
  return keyFields([note.id, note.title, note.popupTitle, previewKey, note.buttonText, note.sentAt, note.readAt,
    note.assignmentId]);
}

export function starLetterKey(entry: StarLetterEntry): string {
  return keyFields([entry.id, entry.title, entry.description, entry.sessionTitle, entry.sentAt, entry.origin,
    entry.assignmentId, entry.contentId, entry.dateDisplay.key()]);
}

export function sessionClueKey(entry: SessionClueEntry): string {
  return keyFields([entry.id, entry.assignmentId, entry.clueId, entry.sessionTitle, entry.title, entry.unlockedAt,
    entry.dateDisplay.key()]);
}

export function assignmentCardKey(item: AssignmentSummary, index: number): string {
  return keyFields([index.toString(), item.id, item.title, item.status, item.startsAt, item.endsAt,
    item.minLevel.toString(), item.maxLevel?.toString() ?? '', item.completedLevels.toString(),
    item.totalLevels.toString()]);
}
