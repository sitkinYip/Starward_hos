import { describe, expect, it } from '@ohos/hypium';
import { formatMonthDayTime, formatShortDateTime, formatYearMonthDayTime } from '../main/ets/ui/core/StarwardDateFormat';

export default function starwardDateFormatTests(): void {
  describe('StarwardDateFormat', () => {
    it('formatsAnIsoInstantInLocalTimeWithOriginalNumericPadding', 0, () => {
      const iso: string = new Date(2026, 2, 7, 4, 5, 6).toISOString();
      expect(formatMonthDayTime(iso)).assertEqual('3月7日 04:05');
      expect(formatYearMonthDayTime(iso)).assertEqual('2026年3月7日 04:05');
    });

    it('matchesTheExistingLocaleOptionsForRewardsAndMailbox', 0, () => {
      const iso: string = new Date(2026, 2, 7, 0, 5, 6).toISOString();
      const date: Date = new Date(iso);
      const rewardDate = new Intl.DateTimeFormat('zh-CN', {
        year: 'numeric', month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit'
      });
      const mailboxDate = new Intl.DateTimeFormat('zh-CN', {
        year: 'numeric', month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit', hour12: false
      });
      expect(formatShortDateTime(iso)).assertEqual(rewardDate.format(date));
      expect(formatShortDateTime(iso, true)).assertEqual(mailboxDate.format(date));
    });

    it('returnsInvalidValuesAndEmptyStringsUnchangedByDefault', 0, () => {
      const invalid: string = '2026-99-99T00:00:00Z';
      expect(formatMonthDayTime(invalid)).assertEqual(invalid);
      expect(formatYearMonthDayTime(invalid)).assertEqual(invalid);
      expect(formatShortDateTime(invalid)).assertEqual(invalid);
      expect(formatShortDateTime(invalid, true)).assertEqual(invalid);
      expect(formatMonthDayTime('')).assertEqual('');
      expect(formatYearMonthDayTime('')).assertEqual('');
      expect(formatShortDateTime('')).assertEqual('');
      expect(formatShortDateTime('', true)).assertEqual('');
    });

    it('keepsTheExistingPageFallbackForMissingAndInvalidDates', 0, () => {
      expect(formatShortDateTime('', true, '时间待确认')).assertEqual('时间待确认');
      expect(formatShortDateTime('日期未定', false, '时间待确认')).assertEqual('时间待确认');
    });
  });
}
