import { describe, expect, it } from '@ohos/hypium';
import { InternalJourneyTarget, parseInternalJourneyLink } from '../main/ets/business/InternalLinks';

export default function internalLinksTests(): void {
  describe('InternalLinks', () => {
    it('resolvesTheFourExistingTabs', 0, () => {
      expect(parseInternalJourneyLink('/').kind).assertEqual('lobby');
      expect(parseInternalJourneyLink('/rewards?from=letter').kind).assertEqual('rewards');
      expect(parseInternalJourneyLink('/notifications#latest').kind).assertEqual('letters');
      expect(parseInternalJourneyLink('/profile').kind).assertEqual('passport');
    });

    it('resolvesAnAssignmentWithOptionalTrailingSlash', 0, () => {
      const target: InternalJourneyTarget = parseInternalJourneyLink('/play/Az_9-/?from=letter#next');
      expect(target.kind).assertEqual('assignment');
      expect(target.assignmentId).assertEqual('Az_9-');
      expect(target.contentId).assertEqual('');
    });

    it('resolvesNarrativeIdsBeforeQueryOrFragment', 0, () => {
      const target: InternalJourneyTarget = parseInternalJourneyLink('/play/quest-1/content/Letter_2/#page?offset=1');
      expect(target.kind).assertEqual('narrative');
      expect(target.assignmentId).assertEqual('quest-1');
      expect(target.contentId).assertEqual('Letter_2');
    });

    it('acceptsIdsOfOneToOneHundredCharacters', 0, () => {
      const longId: string = 'x'.repeat(100);
      expect(parseInternalJourneyLink('/play/a').assignmentId).assertEqual('a');
      expect(parseInternalJourneyLink('/play/' + longId).assignmentId).assertEqual(longId);
      expect(parseInternalJourneyLink('/play/' + longId + '/content/' + longId).contentId).assertEqual(longId);
      expect(parseInternalJourneyLink('/play/' + longId + 'x').kind).assertEqual('invalid');
      expect(parseInternalJourneyLink('/play/a/content/' + longId + 'x').kind).assertEqual('invalid');
    });

    it('rejectsUnsupportedPathsAndUnnormalizedIds', 0, () => {
      const invalid: string[] = ['', '?next=/play/a', 'play/a', 'https://example.test/play/a', '//example.test/play/a',
        '/play/', '/play//content/a', '/play/a/content/', '/play/a/content/b/more', '/play/a//', '/play/a%2Fb',
        '/play/中文', '/play/a b', '/play/..', '/rewards/', '/star-letters'];
      invalid.forEach((href: string) => expect(parseInternalJourneyLink(href).kind).assertEqual('invalid'));
    });
  });
}
