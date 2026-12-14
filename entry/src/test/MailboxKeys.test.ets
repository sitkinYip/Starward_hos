import { describe, expect, it } from '@ohos/hypium';
import { GameNotification } from '../main/ets/business/GameNotification';
import { ArchiveDatePolicy } from '../main/ets/business/ArchiveDatePolicy';
import { AssignmentSummary } from '../main/ets/business/Models';
import { SessionClueEntry, StarLetterEntry } from '../main/ets/business/StarLetters';
import { assignmentCardKey, journeyNotificationKey, sessionClueKey, starLetterKey }
  from '../main/ets/features/mailbox/MailboxKeys';

function changesKey<T>(item: T, key: (item: T) => string, changes: ((item: T) => void)[]): void {
  changes.forEach((change: (item: T) => void) => {
    const previous: string = key(item);
    change(item);
    expect(key(item) === previous).assertFalse();
  });
}

export default function mailboxKeysTests(): void {
  describe('MailboxKeys', () => {
    it('updatesTheNotificationKeyForReadReceiptAndEveryRowField', 0, () => {
      const note: GameNotification = new GameNotification('note', '', '摘要甲', '来信', '收下', '发送时间', '', 'assignment');
      const key: string = journeyNotificationKey(note);
      const changes: GameNotification[] = [
        note.withReadAt('已读时间'),
        new GameNotification('another', '', note.content, note.popupTitle, note.buttonText, note.sentAt, '', note.assignmentId),
        new GameNotification(note.id, '主标题', note.content, note.popupTitle, note.buttonText, note.sentAt, '', note.assignmentId),
        new GameNotification(note.id, '', '摘要乙', note.popupTitle, note.buttonText, note.sentAt, '', note.assignmentId),
        new GameNotification(note.id, '', note.content, '新来信', note.buttonText, note.sentAt, '', note.assignmentId),
        new GameNotification(note.id, '', note.content, note.popupTitle, '收到', note.sentAt, '', note.assignmentId),
        new GameNotification(note.id, '', note.content, note.popupTitle, note.buttonText, '新时间', '', note.assignmentId),
        new GameNotification(note.id, '', note.content, note.popupTitle, note.buttonText, note.sentAt, '', 'new-assignment')
      ];
      changes.forEach((changed: GameNotification) => { expect(journeyNotificationKey(changed) === key).assertFalse(); });
      expect(journeyNotificationKey(note.withReadAt(''))).assertEqual(key);
    });

    it('usesTheVisibleSummaryAndKeepsFieldBoundariesUnambiguous', 0, () => {
      const summary: string = '星'.repeat(160);
      const first: GameNotification = new GameNotification('same', 'a:b', summary + '甲', 'c', '', '', '', '');
      const sameSummary: GameNotification = new GameNotification('same', 'a:b', summary + '乙', 'c', '', '', '', '');
      const shifted: GameNotification = new GameNotification('same', 'a', first.content, 'b:c', '', '', '', '');
      const plainHighlight: GameNotification = new GameNotification('same', 't', '重点', '', '', '', '', '');
      const markedHighlight: GameNotification = new GameNotification('same', 't', '[[重点]]', '', '', '', '', '');
      expect(journeyNotificationKey(first)).assertEqual(journeyNotificationKey(sameSummary));
      expect(journeyNotificationKey(first) === journeyNotificationKey(shifted)).assertFalse();
      expect(journeyNotificationKey(plainHighlight) === journeyNotificationKey(markedHighlight)).assertFalse();
    });

    it('updatesTheStarLetterKeyForDisplayAndOpeningFields', 0, () => {
      changesKey(new StarLetterEntry(), starLetterKey, [
        (entry: StarLetterEntry) => { entry.id = 'letter'; },
        (entry: StarLetterEntry) => { entry.assignmentId = 'assignment'; },
        (entry: StarLetterEntry) => { entry.contentId = 'content'; },
        (entry: StarLetterEntry) => { entry.title = '信笺标题'; },
        (entry: StarLetterEntry) => { entry.description = '信笺摘要'; },
        (entry: StarLetterEntry) => { entry.sessionTitle = '场次标题'; },
        (entry: StarLetterEntry) => { entry.sentAt = '发送时间'; },
        (entry: StarLetterEntry) => { entry.dateDisplay = new ArchiveDatePolicy('hidden'); },
        (entry: StarLetterEntry) => { entry.origin = 'finale'; }
      ]);
    });

    it('updatesTheSessionClueKeyForDisplayAndOpeningFields', 0, () => {
      changesKey(new SessionClueEntry(), sessionClueKey, [
        (entry: SessionClueEntry) => { entry.dateDisplay = new ArchiveDatePolicy('custom', '2026-03-17'); },
        (entry: SessionClueEntry) => { entry.dateDisplay = new ArchiveDatePolicy('custom', '2026-03-18'); },
        (entry: SessionClueEntry) => { entry.id = 'archive'; },
        (entry: SessionClueEntry) => { entry.assignmentId = 'assignment'; },
        (entry: SessionClueEntry) => { entry.clueId = 'clue'; },
        (entry: SessionClueEntry) => { entry.sessionTitle = '场次标题'; },
        (entry: SessionClueEntry) => { entry.title = '线索标题'; },
        (entry: SessionClueEntry) => { entry.unlockedAt = '解锁时间'; }
      ]);
    });

    it('updatesTheAssignmentKeyForStatusScheduleGatesProgressAndPosition', 0, () => {
      const item: AssignmentSummary = new AssignmentSummary();
      changesKey(item, (value: AssignmentSummary) => assignmentCardKey(value, 0), [
        (value: AssignmentSummary) => { value.id = 'assignment'; },
        (value: AssignmentSummary) => { value.title = '场次标题'; },
        (value: AssignmentSummary) => { value.status = 'active'; },
        (value: AssignmentSummary) => { value.startsAt = '开放时间'; },
        (value: AssignmentSummary) => { value.endsAt = '截止时间'; },
        (value: AssignmentSummary) => { value.minLevel = 1; },
        (value: AssignmentSummary) => { value.maxLevel = 0; },
        (value: AssignmentSummary) => { value.maxLevel = 8; },
        (value: AssignmentSummary) => { value.completedLevels = 1; },
        (value: AssignmentSummary) => { value.totalLevels = 6; }
      ]);
      expect(assignmentCardKey(item, 0) === assignmentCardKey(item, 1)).assertFalse();
    });
  });
}
