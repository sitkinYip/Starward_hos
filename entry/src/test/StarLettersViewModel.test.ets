import { describe, expect, it } from '@ohos/hypium';
import { GameplayClue } from '../main/ets/business/GameplayModels';
import { GameFailure } from '../main/ets/business/Models';
import { NarrativeContent } from '../main/ets/business/NarrativeModels';
import { ReadCancellation } from '../main/ets/business/ReadCancellation';
import { MailboxArchiveCategory, MailboxArchivePage, MailboxClueDetail, SessionClueEntry, StarLetterEntry }
  from '../main/ets/business/StarLetters';
import { decodeMailboxArchive, decodeMailboxClue } from '../main/ets/data/MailboxDecoder';
import { HttpsGameRepository } from '../main/ets/data/HttpsGameRepository';
import { MockGameRepository } from '../main/ets/data/MockGameRepository';
import { decodeNarrative } from '../main/ets/data/NarrativeDecoder';
import { NarrativeRoute, NarrativeViewModel } from '../main/ets/features/NarrativeViewModel';
import { StarLettersViewModel } from '../main/ets/features/StarLettersViewModel';
import { HttpTransport, TransportRequest, TransportResponse } from '../main/ets/platform/network/HttpTransport';
import { PLAYER_JSON } from './Contract.test';

const UNLOCKED_AT: string = '2026-11-01T00:00:00Z';

function letter(assignment: string, id: string): StarLetterEntry {
  const result: StarLetterEntry = new StarLetterEntry();
  result.id = `${assignment}:${id}`;
  result.assignmentId = assignment;
  result.contentId = id;
  result.title = '给旅人的信';
  result.sessionTitle = '试炼';
  result.sentAt = UNLOCKED_AT;
  return result;
}

function clueDetail(assignment: string, id: string): MailboxClueDetail {
  const item: SessionClueEntry = new SessionClueEntry();
  item.id = `${assignment}:${id}`;
  item.assignmentId = assignment;
  item.clueId = id;
  item.title = '本场线索';
  item.sessionTitle = '试炼';
  item.unlockedAt = UNLOCKED_AT;
  const clue: GameplayClue = new GameplayClue();
  clue.id = id;
  clue.trigger = 'session_completed';
  clue.kind = 'text';
  clue.unlockedAt = item.unlockedAt;
  clue.content.title = item.title;
  clue.content.text = '已经获授权的线索正文。';
  return new MailboxClueDetail(item, clue);
}

class DeferredResult<T> {
  resolve: (value: T) => void = (_value: T) => {};
  readonly result: Promise<T> = new Promise<T>((resolve: (value: T) => void) => { this.resolve = resolve; });
}

class ArchiveRepository extends MockGameRepository {
  letters: MailboxArchivePage = new MailboxArchivePage('star_letters');
  clues: MailboxArchivePage = new MailboxArchivePage('session_clues');
  readonly pages: Map<string, MailboxArchivePage> = new Map<string, MailboxArchivePage>();
  readonly failures: Map<string, GameFailure> = new Map<string, GameFailure>();
  readonly archiveRequests: string[] = [];
  readonly detailRequests: string[] = [];
  detail: MailboxClueDetail | null = null;
  deferredPage: DeferredResult<MailboxArchivePage> | null = null;
  deferredDetail: DeferredResult<MailboxClueDetail> | null = null;
  pageCancellation?: ReadCancellation;
  detailCancellation?: ReadCancellation;

  async mailboxArchive(category: MailboxArchiveCategory, cursor: string | null,
    cancellation?: ReadCancellation): Promise<MailboxArchivePage> {
    const key: string = `${category}:${cursor ?? ''}`;
    this.archiveRequests.push(key);
    this.pageCancellation = cancellation;
    if (this.deferredPage !== null) { return this.deferredPage.result; }
    const failure: GameFailure | undefined = this.failures.get(key);
    if (failure !== undefined) { throw failure; }
    if (cursor !== null) {
      const page: MailboxArchivePage | undefined = this.pages.get(key);
      if (page === undefined) { throw new GameFailure('INVALID_CURSOR', '归档游标已失效。', 400); }
      return page;
    }
    return category === 'star_letters' ? this.letters : this.clues;
  }

  async mailboxClue(assignmentId: string, cancellation?: ReadCancellation): Promise<MailboxClueDetail> {
    this.detailRequests.push(assignmentId);
    this.detailCancellation = cancellation;
    if (this.deferredDetail !== null) { return this.deferredDetail.result; }
    if (this.detail !== null) { return this.detail; }
    throw new GameFailure('NOT_FOUND', '场次线索暂不可查看。', 404);
  }
}

class LiteraryArchiveRepository extends ArchiveRepository {
  readonly contents: Map<string, string> = new Map<string, string>();

  async narrative(assignmentId: string, contentId: string): Promise<NarrativeContent> {
    const key: string = `${assignmentId}:${contentId}`;
    this.detailRequests.push(key);
    return decodeNarrative(this.contents.get(key) ?? '');
  }
}

class ArchiveTransport implements HttpTransport {
  readonly requests: TransportRequest[] = [];
  private readonly replies: TransportResponse[] = [];

  reply(body: string, status: number = 200): void {
    const response: TransportResponse = new TransportResponse();
    response.status = status;
    response.body = body;
    this.replies.push(response);
  }

  async send(request: TransportRequest): Promise<TransportResponse> {
    this.requests.push(request);
    const response: TransportResponse | undefined = this.replies.shift();
    if (response === undefined) { throw new GameFailure('TEST_REPLY_MISSING', 'Missing mailbox reply.'); }
    return response;
  }
}

function assertContractFailure(work: () => void): void {
  let code: string = '';
  try { work(); } catch (error) { code = (error as GameFailure).code; }
  expect(code).assertEqual('CONTRACT_ERROR');
}

export default function starLettersViewModelTests(): void {
  describe('StarLettersViewModel', () => {
    it('opensLiteraryDetailsFromAuthorizedArchiveRowsWithoutPrefetchingOrGuessingTheirStyle', 0, async () => {
      const repository: LiteraryArchiveRepository = new LiteraryArchiveRepository();
      const variants: string[] = ['celadon', 'nocturne', 'postmark'];
      for (let index: number = 0; index < variants.length; index++) {
        const item: StarLetterEntry = letter('assignment' + index, 'story');
        repository.letters.letters.push(item);
        repository.contents.set(item.id, '{"id":"story","kind":"letter","title":"给旅人的信","payload":' +
          `{"variant":"${variants[index]}","paragraphs":[{"content":"见字如面。"}]}}`);
      }
      const archive: StarLettersViewModel = new StarLettersViewModel(repository, () => {});
      const reader: NarrativeViewModel = new NarrativeViewModel(repository, () => {});
      archive.bindOwner('owner');
      reader.bindOwner('owner');
      await archive.refresh('star_letters');
      expect(repository.detailRequests.length).assertEqual(0);
      expect(archive.canOpen('unknown', 'story')).assertFalse();
      for (let index: number = 0; index < variants.length; index++) {
        const item: StarLetterEntry = archive.letters.entries[index];
        expect(archive.canOpen(item.assignmentId, item.contentId)).assertTrue();
        expect(reader.open(new NarrativeRoute(item.assignmentId, item.contentId, 'star-letters'))).assertTrue();
        await Promise.resolve();
        expect(reader.content?.letter?.variant).assertEqual(variants[index]);
        expect(repository.detailRequests[index]).assertEqual(item.id);
        reader.close();
      }
      archive.bindOwner('other');
      expect(archive.canOpen('assignment0', 'story')).assertFalse();
    });

    it('loadsOnlyTheSelectedCategoryAndKeepsTheServerOrderAndLetterOrigin', 0, async () => {
      const repository: ArchiveRepository = new ArchiveRepository();
      const first: StarLetterEntry = letter('z-first', 'story');
      first.origin = 'finale';
      repository.letters.letters = [first, letter('a-second', 'story')];
      const model: StarLettersViewModel = new StarLettersViewModel(repository, () => {});
      await model.refresh('star_letters');
      expect(repository.archiveRequests.length).assertEqual(0);
      model.bindOwner('owner');
      await model.refresh('star_letters');
      expect(repository.archiveRequests.join(',')).assertEqual('star_letters:');
      expect(repository.calls.length).assertEqual(0);
      expect(repository.detailRequests.length).assertEqual(0);
      expect(model.letters.entries[0].origin).assertEqual('finale');
      expect(model.letters.entries.map((item: StarLetterEntry) => item.id).join(','))
        .assertEqual('z-first:story,a-second:story');
      expect(model.canOpen('a-second', 'story')).assertTrue();
      expect(model.clues.ready).assertFalse();
      await model.refresh('session_clues');
      expect(model.clues.ready).assertTrue();
      expect(model.clues.entries.length).assertEqual(0);
      expect(model.letters.entries.length).assertEqual(2);
    });

    it('retriesAFailedPageWithTheSameCursorAndAppendsWithoutDuplicateRows', 0, async () => {
      const repository: ArchiveRepository = new ArchiveRepository();
      repository.letters.letters = [letter('first', 'one')];
      repository.letters.nextCursor = 'opaque+/=';
      repository.failures.set('star_letters:opaque+/=', new GameFailure('TIMEOUT', '连接超时。'));
      const model: StarLettersViewModel = new StarLettersViewModel(repository, () => {});
      model.bindOwner('owner');
      await model.refresh('star_letters');
      await model.loadMore('star_letters');
      expect(model.letters.pageError).assertEqual('连接超时。');
      expect(model.letters.entries.length).assertEqual(1);
      expect(model.letters.nextCursor).assertEqual('opaque+/=');
      repository.failures.clear();
      const next: MailboxArchivePage = new MailboxArchivePage('star_letters');
      next.letters = [letter('first', 'one'), letter('next', 'two')];
      repository.pages.set('star_letters:opaque+/=', next);
      await model.loadMore('star_letters');
      await model.loadMore('star_letters');
      expect(repository.archiveRequests.join(',')).assertEqual('star_letters:,star_letters:opaque+/=,star_letters:opaque+/=');
      expect(model.letters.entries.map((item: StarLetterEntry) => item.id).join(',')).assertEqual('first:one,next:two');
      expect(model.letters.pageError).assertEqual('');
      expect(model.letters.nextCursor).assertNull();
      expect(model.letters.reachedEnd).assertTrue();
    });

    it('keepsOldRowsOnlyForTransientRefreshAndClearsATerminalCategoryIndependently', 0, async () => {
      const repository: ArchiveRepository = new ArchiveRepository();
      repository.letters.letters = [letter('first', 'one')];
      repository.clues.clues = [clueDetail('session', 'one').item];
      const model: StarLettersViewModel = new StarLettersViewModel(repository, () => {});
      model.bindOwner('owner');
      await model.refresh('star_letters');
      await model.refresh('session_clues');
      repository.failures.set('star_letters:', new GameFailure('UNAVAILABLE', '服务暂不可用。', 503));
      expect(await model.refresh('star_letters')).assertEqual('服务暂不可用。');
      expect(model.canOpen('first', 'one')).assertTrue();
      expect(model.letters.error).assertEqual('');
      repository.failures.set('star_letters:', new GameFailure('FORBIDDEN', '无法查看。', 403));
      expect(await model.refresh('star_letters')).assertEqual('');
      expect(model.letters.entries.length).assertEqual(0);
      expect(model.letters.ready).assertFalse();
      expect(model.letters.error).assertEqual('无法查看。');
      expect(model.clues.error).assertEqual('');
      expect(model.clues.entries.length).assertEqual(1);
    });

    it('reportsTheFirstFailureInlineAndPreservesAConfirmedEmptyListOnTransientRefresh', 0, async () => {
      const repository: ArchiveRepository = new ArchiveRepository();
      const timeout: GameFailure = new GameFailure('TIMEOUT', '连接超时，请重试。');
      const model: StarLettersViewModel = new StarLettersViewModel(repository, () => {});
      model.bindOwner('owner');
      repository.failures.set('session_clues:', timeout);
      expect(await model.refresh('session_clues')).assertEqual('');
      expect(model.clues.ready).assertFalse();
      expect(model.clues.error).assertEqual('连接超时，请重试。');
      repository.failures.clear();
      expect(await model.refresh('session_clues')).assertEqual('');
      expect(model.clues.ready).assertTrue();
      expect(model.clues.error).assertEqual('');
      repository.failures.set('session_clues:', timeout);
      expect(await model.refresh('session_clues')).assertEqual('连接超时，请重试。');
      expect(model.clues.ready).assertTrue();
      expect(model.clues.entries.length).assertEqual(0);
      expect(model.clues.error).assertEqual('');
    });

    it('opensAnExactClueAndRemovesEntriesWhenTheGrantChangesOrDisappears', 0, async () => {
      const repository: ArchiveRepository = new ArchiveRepository();
      const original: MailboxClueDetail = clueDetail('session', 'one');
      const removed: MailboxClueDetail = clueDetail('other', 'three');
      repository.clues.clues = [original.item, removed.item];
      repository.detail = original;
      const model: StarLettersViewModel = new StarLettersViewModel(repository, () => {});
      model.bindOwner('owner');
      await model.refresh('session_clues');
      expect((await model.openCombination(original.item))?.id).assertEqual('one');
      repository.detail = clueDetail('session', 'new');
      expect(await model.openCombination(original.item)).assertNull();
      expect(model.clues.entries.length).assertEqual(1);
      repository.detail = null;
      expect(await model.openCombination(removed.item)).assertNull();
      expect(model.clues.entries.length).assertEqual(0);
      expect(model.clues.ready).assertFalse();
      expect(model.combinationOpenError).assertEqual('场次线索暂不可查看。');
      expect(repository.detailRequests.join(',')).assertEqual('session,session,other');
      expect(repository.archiveRequests.join(',')).assertEqual('session_clues:');
      expect(repository.calls.length).assertEqual(0);
    });

    it('cancelsAndDiscardsLateArchiveAndClueReadsAfterOwnerChanges', 0, async () => {
      const repository: ArchiveRepository = new ArchiveRepository();
      const privateClue: MailboxClueDetail = clueDetail('private', 'one');
      repository.clues.clues = [privateClue.item];
      const model: StarLettersViewModel = new StarLettersViewModel(repository, () => {});
      model.bindOwner('old');
      await model.refresh('session_clues');
      const detail: DeferredResult<MailboxClueDetail> = new DeferredResult<MailboxClueDetail>();
      repository.deferredDetail = detail;
      const reading: Promise<GameplayClue | null> = model.openCombination(privateClue.item);
      const page: DeferredResult<MailboxArchivePage> = new DeferredResult<MailboxArchivePage>();
      repository.deferredPage = page;
      const loading: Promise<string> = model.refresh('star_letters');
      model.bindOwner('new');
      expect(repository.detailCancellation?.cancelled).assertTrue();
      expect(repository.pageCancellation?.cancelled).assertTrue();
      repository.letters.letters = [letter('old', 'hidden')];
      page.resolve(repository.letters);
      detail.resolve(privateClue);
      expect(await reading).assertNull();
      expect(await loading).assertEqual('');
      expect(model.clues.entries.length).assertEqual(0);
      expect(model.letters.entries.length).assertEqual(0);
      expect(model.letters.loading).assertFalse();
    });

    it('clearsBothCategoriesAndNotifiesSessionExpiry', 0, async () => {
      const repository: ArchiveRepository = new ArchiveRepository();
      repository.letters.letters = [letter('first', 'one')];
      repository.clues.clues = [clueDetail('session', 'one').item];
      let expired: string = '';
      const model: StarLettersViewModel = new StarLettersViewModel(repository,
        (message: string) => { expired = message; });
      model.bindOwner('owner');
      await model.refresh('star_letters');
      await model.refresh('session_clues');
      repository.failures.set('session_clues:', new GameFailure('UNAUTHORIZED', '请重新登录。', 401));
      await model.refresh('session_clues');
      expect(expired).assertEqual('请重新登录。');
      expect(model.letters.entries.length).assertEqual(0);
      expect(model.clues.entries.length).assertEqual(0);
    });

    it('usesOnlyAuthenticatedMailboxRoutesAndEncodesTheOpaqueCursor', 0, async () => {
      const transport: ArchiveTransport = new ArchiveTransport();
      const repository: HttpsGameRepository = new HttpsGameRepository('https://isolated.example', transport);
      transport.reply('{"token":"mailbox-test-token","record":{"id":"playeralice"}}');
      transport.reply(PLAYER_JSON.replace('"mustChangePassword":true', '"mustChangePassword":false'));
      await repository.login('alice', 'test-password');
      const detail: MailboxClueDetail = clueDetail('session', 'one');
      transport.reply(`{"category":"session_clues","items":[${JSON.stringify(detail.item)}],"nextCursor":"opaque+/="}`);
      transport.reply('{"category":"session_clues","items":[],"nextCursor":null}');
      transport.reply(JSON.stringify(detail));
      const archive: MailboxArchivePage = await repository.mailboxArchive('session_clues', null);
      await repository.mailboxArchive('session_clues', archive.nextCursor);
      expect((await repository.mailboxClue('session')).clue.id).assertEqual('one');
      expect(transport.requests.length).assertEqual(5);
      expect(transport.requests[2].url)
        .assertEqual('https://isolated.example/api/questions/v1/mailbox/archive?category=session_clues&limit=24');
      expect(transport.requests[3].url).assertContain('&cursor=opaque%2B%2F%3D');
      expect(transport.requests[4].url).assertEqual('https://isolated.example/api/questions/v1/mailbox/session-clues/session');
      for (const request of transport.requests.slice(2)) {
        expect(request.method).assertEqual('GET');
        expect(request.token).assertEqual('mailbox-test-token');
      }
    });

    it('rejectsMismatchedCategoriesCursorsAndClueIdentitiesAtTheDtoBoundary', 0, () => {
      assertContractFailure(() => { decodeMailboxArchive('{"category":"star_letters","items":[],"nextCursor":null}',
        'session_clues'); });
      assertContractFailure(() => { decodeMailboxArchive('{"category":"star_letters","items":[],"nextCursor":42}',
        'star_letters'); });
      const detail: MailboxClueDetail = clueDetail('session', 'one');
      assertContractFailure(() => { decodeMailboxClue(JSON.stringify(detail), 'other'); });
      detail.clue.id = 'another';
      assertContractFailure(() => { decodeMailboxClue(JSON.stringify(detail), 'session'); });
    });
  });
}
