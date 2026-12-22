import { describe, expect, it } from '@ohos/hypium';
import { HomeLetter, HomeLetterAckCommand, HomeLetterAckResult, HomeLetterHeroType, HomeLetterTemplate,
  homeLetterAccessibleTitle, homeLetterLinkKind,
  hasHomeLetterMessage, isPureHomeLetterLottie, showsHomeLetterAction, showsHomeLetterHero } from '../main/ets/business/HomeLetter';
import { LobbyFeed } from '../main/ets/business/LobbyFeed';
import { GameFailure } from '../main/ets/business/Models';
import { decodeLobbyFeed } from '../main/ets/data/DtoDecoder';
import { decodeHomeLetterAck } from '../main/ets/data/HomeLetterDecoder';
import { decodeHomeLetterLottie, HOME_LETTER_LOTTIE_MAX_BYTES } from '../main/ets/data/HomeLetterLottieDecoder';
import { HttpsGameRepository } from '../main/ets/data/HttpsGameRepository';
import { MockGameRepository } from '../main/ets/data/MockGameRepository';
import { AppSessionViewModel } from '../main/ets/features/AppSessionViewModel';
import { HomeLettersViewModel } from '../main/ets/features/HomeLettersViewModel';
import { HomeLetterLottieCache, HomeLetterTimer } from '../main/ets/platform/media/HomeLetterLottieCache';
import { hasSafeHomeLetterLottiePath, HomeLetterLottieAsset, HomeLetterLottieRequest,
  homeLetterLottieTarget } from '../main/ets/platform/media/HomeLetterLottieLoader';
import { RemoteMediaPolicy, RemoteMediaTarget } from '../main/ets/platform/network/RemoteMediaTarget';
import { homeLetterLottieSize } from '../main/ets/ui/media/HomeLetterStageSize';
import { PLAYER_JSON } from './Contract.test';
import { StubTransport } from './Repository.test';

const LEGACY_HOME: string = '{"assignments":{"items":[]},"rewards":{"items":[]},"notifications":{"items":[]}}';
const LOTTIE: string = '{"v":"5.9.0","w":200,"h":150,"fr":30,"ip":0,"op":60,"assets":[],' +
  '"layers":[{"ty":4,"ind":1,"ks":{"o":{"a":0,"k":100}},"shapes":[]}]}';
const ACK: string = '{"id":"receipt1","letterId":"welcome","viewCount":1,' +
  '"lastViewedAt":"2026-12-09T10:00:00Z","lastAction":"cta","lastRequestId":"act-1"}';

function letter(id: string, template: HomeLetterTemplate = 'welcome', hero: HomeLetterHeroType = 'none'): HomeLetter {
  const value: HomeLetter = new HomeLetter();
  value.id = id;
  value.template = template;
  value.heroType = hero;
  value.heroUrl = hero === 'none' ? '' : 'https://example.com/media';
  value.title = '首页信测试';
  value.badgeText = '旅途通知';
  value.subtitle = '仅于本周';
  value.content = '[[欢迎]] ((启程||/))';
  value.buttonText = '收下';
  value.actionUrl = '/play/session1';
  return value;
}

function homeWith(extension: string): string {
  return `${LEGACY_HOME.slice(0, -1)},"homeLetters":${extension}}`;
}

function failureCode(action: () => void): string {
  try { action(); } catch (error) { return (error as GameFailure).code; }
  return '';
}

async function nextTurn(): Promise<void> {
  await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 0); });
}

function replyLogin(transport: StubTransport, token: string, player: string = 'playeralice'): void {
  transport.reply(200, `{"token":${JSON.stringify(token)},"record":{"id":${JSON.stringify(player)}}}`);
  transport.reply(200, PLAYER_JSON.replace('playeralice', player).replace('"mustChangePassword":true', '"mustChangePassword":false'));
}

class HomeLetterFeedRepository extends MockGameRepository {
  async home(): Promise<LobbyFeed> {
    const feed: LobbyFeed = new LobbyFeed();
    feed.homeLetters = [letter('first')];
    return feed;
  }
}

class LetterClock implements HomeLetterTimer {
  private time: number = 0;
  private id: number = 0;
  private jobs: Map<number, () => void> = new Map();
  private due: Map<number, number> = new Map();

  schedule(callback: () => void, delay: number): number {
    this.jobs.set(++this.id, callback);
    this.due.set(this.id, this.time + delay);
    return this.id;
  }

  cancel(id: number): void { this.jobs.delete(id); this.due.delete(id); }

  tick(ms: number): void {
    this.time += ms;
    this.due.forEach((deadline: number, id: number) => {
      if (deadline > this.time) { return; }
      this.jobs.get(id)?.();
      this.cancel(id);
    });
  }
}

class LetterDownload implements HomeLetterLottieRequest {
  source: string = '';
  cancelled: boolean = false;
  private complete?: (asset: HomeLetterLottieAsset) => void;
  private reject?: (error: Error) => void;

  load(source: string): Promise<HomeLetterLottieAsset> {
    this.source = source;
    return new Promise<HomeLetterLottieAsset>((resolve, reject) => { this.complete = resolve; this.reject = reject; });
  }

  succeed(): void { this.complete?.(new HomeLetterLottieAsset(LOTTIE)); }
  fail(): void { this.reject?.(new Error('fixture')); }
  cancel(): void { this.cancelled = true; }
}

class MotionRepository extends MockGameRepository {
  readonly actions: string[] = [];

  async acknowledgeHomeLetter(id: string, command: HomeLetterAckCommand): Promise<HomeLetterAckResult> {
    this.actions.push(id + '-' + command.action);
    return new HomeLetterAckResult();
  }
}

class LetterScenario {
  readonly clock: LetterClock = new LetterClock();
  readonly requests: LetterDownload[] = [];
  readonly repository: MotionRepository = new MotionRepository(0);
  readonly cache: HomeLetterLottieCache = new HomeLetterLottieCache(() => {
    const request: LetterDownload = new LetterDownload();
    this.requests.push(request);
    return request;
  }, this.clock);
  readonly model: HomeLettersViewModel = new HomeLettersViewModel(this.repository, () => {}, () => 'receipt', this.cache);

  constructor(items: HomeLetter[]) {
    this.model.bindOwner('reader');
    this.model.acceptHomeEntries(items);
    expect(this.requests.length).assertEqual(0);
    this.model.setEligible(true);
  }
}

function pure(id: string, dismissible: boolean = true): HomeLetter {
  const item: HomeLetter = letter(id, 'immersive', 'lottie');
  item.heroUrl = '/motion/' + id + '.json';
  item.hideTitle = true;
  item.dismissible = dismissible;
  item.badgeText = item.subtitle = item.content = item.buttonText = item.actionUrl = '';
  return item;
}

export default function homeLetterTests(): void {
  describe('HomeLetter', () => {
    it('shortCodeNeverCarriesOrInvalidatesAPlayerSessionAndDirectReadsRequireIt', 0, async () => {
      const transport = new StubTransport();
      const repo = new HttpsGameRepository('https://api.example.com', transport);
      replyLogin(transport, 'fixture');
      await repo.login('alice', 'fixture');
      transport.reply(401, '{}');
      let status: number = 0;
      try { await repo.resolveInvitation('CLOUD01'); } catch (error) { status = (error as GameFailure).status; }
      expect(status).assertEqual(401);
      expect(transport.requests[2].token).assertEqual('');
      expect(transport.requests[2].headers['Cache-Control']).assertEqual('no-store');
      const direct = letter('private', 'immersive', 'video');
      direct.triggerMode = 'direct';
      direct.deliveryScope = 'global';
      direct.bgmUrl = 'https://example.com/theme.mp3';
      direct.heroMuted = false;
      transport.reply(200, JSON.stringify(direct));
      const item = await repo.getHomeLetter('private');
      expect(item.heroMuted && !item.bgmLoop).assertTrue();
      expect(transport.requests[3].token).assertEqual('fixture');
      expect(transport.requests[3].headers['X-Home-Letter-Capabilities']).assertEqual('global,audio,direct');
      const global = letter('broadcast');
      global.deliveryScope = 'global';
      transport.reply(200, '{"items":' + JSON.stringify([direct, global, letter('local')]) + '}');
      const items = await repo.globalHomeLetters();
      expect(items.length).assertEqual(1);
      expect(items[0].id).assertEqual('broadcast');
      transport.reply(200, JSON.stringify(global));
      let failure: string = '';
      try { await repo.getHomeLetter('private'); } catch (error) { failure = (error as GameFailure).code; }
      expect(failure).assertEqual('CONTRACT_ERROR');
    });

    it('onlyGlobalAutoOffLobbyDirectReopensAfterThreeAndSettlesOnceAfterExit', 0, () => {
      const model = new HomeLettersViewModel(new MotionRepository(0), () => {}, () => 'receipt');
      const opened: string[] = [];
      model.onPresentationSettled = (target: string) => { opened.push(target); };
      model.bindOwner('reader');
      model.setEligible(true, false);
      const broadcast = letter('broadcast');
      broadcast.deliveryScope = 'global';
      const direct = letter('hidden');
      direct.triggerMode = 'direct';
      model.acceptHomeEntries([letter('local'), direct, broadcast, letter('local2')]);
      expect(model.nextScope()).assertEqual('global');
      expect(model.current?.id).assertEqual('broadcast');
      model.closeButton(model.presentationId);
      model.finishPresentation(model.presentationId);
      expect(model.current === null).assertTrue();
      model.setEligible(true, true);
      for (const id of ['local', 'local2']) {
        expect(model.current?.id).assertEqual(id);
        model.closeButton(model.presentationId);
        model.finishPresentation(model.presentationId);
      }
      model.setEligible(false, false);
      broadcast.actionUrl = '';
      model.presentDirect(broadcast, 'assignment');
      expect(model.current === null).assertTrue();
      model.setEligible(true, false);
      expect(model.nextScope()).assertEqual('direct');
      model.presentDirect(broadcast, '');
      model.closeButton(model.presentationId);
      expect(opened.length).assertEqual(0);
      model.finishPresentation(model.presentationId);
      expect(model.current === null).assertTrue();
      model.presentDirect(direct, 'ignored');
      model.acknowledge(model.presentationId, 'cta');
      model.finishPresentation(model.presentationId);
      expect(opened.join(',')).assertEqual('assignment');
    });

    it('offLobbyEntriesCannotReserveTheLastSlotAheadOfAGlobalLetter', 0, () => {
      const model = new HomeLettersViewModel(new MotionRepository(0), () => {}, () => 'receipt');
      model.bindOwner('reader');
      model.setEligible(true, true);
      model.acceptHomeEntries([letter('first'), letter('second')]);
      for (const id of ['first', 'second']) {
        expect(model.current?.id).assertEqual(id);
        model.closeButton(model.presentationId);
        model.finishPresentation(model.presentationId);
      }
      model.setEligible(true, false);
      const global = letter('global');
      global.deliveryScope = 'global';
      model.acceptHomeEntries([letter('lobby'), global]);
      expect(model.current?.id).assertEqual('global');
      expect(model.queueTotal).assertEqual(3);
      model.closeButton(model.presentationId);
      model.finishPresentation(model.presentationId);
      model.setEligible(true, true);
      expect(model.current === null).assertTrue();
    });

    it('consumedLetterFallsThroughOnlyForInvitationAndNeverAcrossOwners', 0, async () => {
      const transport = new StubTransport();
      const repo = new HttpsGameRepository('https://api.example.com', transport);
      replyLogin(transport, 'fixture');
      await repo.login('alice', 'fixture');
      const model = new HomeLettersViewModel(repo, () => {});
      const opened: string[] = [];
      const hints: string[] = [];
      const feedback = (message: string): void => { hints.push(message); };
      model.onPresentationSettled = (target: string) => { opened.push(target); };
      model.bindOwner('reader');
      transport.reply(404, '{}');
      await model.requestDirect('consumed', 'session', feedback, 'invite');
      expect(opened.length).assertEqual(0);
      model.setEligible(true, false);
      expect(opened.join(',')).assertEqual('session');
      transport.reply(404, '{}');
      await model.requestDirect('consumed', '', feedback, 'push');
      expect(hints.length).assertEqual(0);
      transport.reply(404, '{}');
      await model.requestDirect('consumed', '', feedback, 'invite');
      expect(hints.length).assertEqual(1);
      const finishPoll = transport.deferTextReply();
      model.setGlobalPolling(true);
      model.setGlobalPolling(true);
      const finishRead = transport.deferTextReply();
      const read = model.requestDirect('old', 'private', feedback, 'invite');
      expect(transport.requests.length).assertEqual(7);
      model.bindOwner('other');
      model.setEligible(true, false);
      const old = letter('old');
      old.deliveryScope = 'global';
      finishPoll(200, '{"items":[' + JSON.stringify(old) + ']}');
      finishRead(404, '{}');
      await read;
      await nextTurn();
      expect(model.current === null).assertTrue();
      expect(opened.join(',')).assertEqual('session');
      expect(transport.requests[5].cancellation?.cancelled).assertTrue();
      expect(transport.requests[6].cancellation?.cancelled).assertTrue();
    });

    it('keepsQueuePositionInTheAccessibleNameOnlyAcrossAllTemplates', 0, () => {
      const templates: HomeLetterTemplate[] = ['welcome', 'invitation', 'announcement', 'immersive'];
      for (const template of templates) {
        const item: HomeLetter = letter('title', template);
        item.hideTitle = template === 'immersive';
        expect(homeLetterAccessibleTitle(item.title, 1, 1)).assertEqual('首页信测试');
        expect(homeLetterAccessibleTitle(item.title, 2, 3)).assertEqual('首页信测试，第 2 封，共 3 封');
        expect(item.title).assertEqual('首页信测试');
      }
    });

    it('revealsAReadyCompositionImmediatelyWithoutFlashingOrSharingMutableLayers', 0, async () => {
      const first: HomeLetter = pure('one');
      const second: HomeLetter = pure('two');
      second.heroUrl = first.heroUrl;
      const s = new LetterScenario([first, second]);
      const model = s.model;
      s.clock.tick(2499);
      expect(model.current).assertNull();
      expect(model.queueIndex).assertEqual(0);
      s.requests[0].succeed();
      await nextTurn();
      expect(model.current?.id).assertEqual('one');
      expect(model.motion.showsRing()).assertFalse();
      const data = model.motion.asset!.takeData();
      data['w'] = 50;
      model.motion.frameReady();
      s.clock.tick(5000);
      expect(model.motion.delayed).assertFalse();
      expect(model.closeButton(model.presentationId)).assertTrue();
      model.finishPresentation(model.presentationId);
      await nextTurn();
      expect(model.current?.id).assertEqual('two');
      expect(model.motion.asset!.takeData()['w']).assertEqual(200);
      expect(s.requests.length).assertEqual(1);
    });

    it('warmsOnlyTheNextMotionAndAdoptsItsInflightDownloadAcrossAPlainLetter', 0, async () => {
      const s = new LetterScenario([letter('first'), letter('second'), pure('third')]);
      const model = s.model;
      expect(s.requests.length).assertEqual(1);
      expect(s.requests[0].source).assertEqual('/motion/third.json');
      for (const id of ['first', 'second']) {
        expect(model.current?.id).assertEqual(id);
        model.closeButton(model.presentationId);
        model.finishPresentation(model.presentationId);
      }
      expect(model.current).assertNull();
      expect(s.requests[0].cancelled).assertFalse();
      s.requests[0].succeed();
      await nextTurn();
      expect(model.current?.id).assertEqual('third');
      expect(s.requests.length).assertEqual(1);
      expect(model.motion.showsRing()).assertFalse();
    });

    it('doesNotRefetchAFailedWarmupOnEachHomePollOrWhenPromoted', 0, async () => {
      const items: HomeLetter[] = [letter('first'), pure('broken', false)];
      const s = new LetterScenario(items);
      s.requests[0].fail();
      await nextTurn();
      s.model.acceptHomeEntries(items);
      s.model.acceptHomeEntries(items);
      s.model.closeButton(s.model.presentationId);
      s.model.finishPresentation(s.model.presentationId);
      await nextTurn();
      expect(s.requests.length).assertEqual(1);
      expect(s.model.current?.id).assertEqual('broken');
      expect(s.model.motion.state).assertEqual('failed');
      s.model.setEligible(false);
      s.model.setEligible(true);
      expect(s.requests.length).assertEqual(2);
      s.model.bindOwner('');
    });

    it('reopensValidatedDataWithoutShowingALoadingRingOrStartingASecondRequest', 0, async () => {
      const s = new LetterScenario([pure('ready')]);
      s.requests[0].succeed();
      await nextTurn();
      s.model.motion.frameReady();
      s.model.setEligible(false);
      s.model.setEligible(true);
      expect(s.model.motion.asset?.ratio).assertEqual(4 / 3);
      expect(s.model.motion.showsRing()).assertFalse();
      expect(s.requests.length).assertEqual(1);
      expect(s.model.queueIndex).assertEqual(1);
    });

    it('showsRingAt2500AndSkipsARequiredDownloadWithoutReceiptOrRetry', 0, async () => {
      const locked: HomeLetter = pure('locked', false);
      const s = new LetterScenario([locked, pure('next')]);
      const model = s.model;
      s.clock.tick(2499);
      model.acceptHomeEntries([locked, pure('next')]);
      expect(model.current).assertNull();
      s.clock.tick(1);
      const id: number = model.presentationId;
      expect(model.current?.id).assertEqual('locked');
      expect(model.motion.showsRing()).assertTrue();
      expect(model.motion.canSkip(locked)).assertTrue();
      expect(model.acknowledge(id, 'dismiss')).assertFalse();
      expect(model.closeButton(id)).assertTrue();
      expect(model.closeButton(id)).assertFalse();
      expect(s.requests[0].cancelled).assertTrue();
      expect(s.requests[1].cancelled).assertFalse();
      model.finishPresentation(id);
      s.requests[0].succeed();
      await nextTurn();
      expect(model.current).assertNull();
      s.requests[1].succeed();
      await nextTurn();
      model.acceptHomeEntries([locked]);
      expect(model.current?.id).assertEqual('next');
      expect(s.repository.actions.length).assertEqual(0);
    });

    it('cancelsOptionalLoadingWithOneDismissAndRestoresTheRequiredGateAtFrameZero', 0, async () => {
      const required = pure('required', false);
      const s = new LetterScenario([pure('optional'), required]);
      const model = s.model;
      s.clock.tick(2500);
      expect(model.closeButton(model.presentationId)).assertTrue();
      expect(s.requests[0].cancelled).assertTrue();
      model.finishPresentation(model.presentationId);
      s.clock.tick(2500);
      model.motion.hasPoster = true;
      expect(model.motion.showsRing()).assertFalse();
      expect(model.motion.canSkip(required)).assertTrue();
      s.requests[1].succeed();
      await nextTurn();
      expect(model.motion.canSkip(required)).assertTrue();
      model.motion.frameReady();
      expect(model.motion.canSkip(required)).assertFalse();
      expect(model.closeButton(model.presentationId)).assertFalse();
      expect(model.acknowledge(model.presentationId, 'dismiss')).assertFalse();
      expect(model.acknowledge(model.presentationId, 'cta')).assertTrue();
      expect(s.repository.actions.join(',')).assertEqual('optional-dismiss,required-cta');
    });

    it('dropsCancelledTimeoutsLateResultsAndAccountSpecificHits', 0, async () => {
      const same = pure('same');
      const s = new LetterScenario([same]);
      const model = s.model;
      model.setEligible(false);
      expect(s.requests[0].cancelled).assertTrue();
      s.requests[0].succeed();
      s.clock.tick(2500);
      await nextTurn();
      expect(model.current).assertNull();
      model.setEligible(true);
      model.bindOwner('other');
      expect(s.requests[1].cancelled).assertTrue();
      model.setEligible(true);
      model.acceptHomeEntries([same]);
      s.requests[1].succeed();
      await nextTurn();
      expect(model.current).assertNull();
      s.requests[2].succeed();
      await nextTurn();
      expect(model.current?.id).assertEqual('same');
      model.bindOwner('');
      model.bindOwner('reader');
      model.setEligible(true);
      model.acceptHomeEntries([same]);
      await nextTurn();
      expect(s.requests.length).assertEqual(4);
      expect(model.current).assertNull();
      model.bindOwner('');
      expect(s.requests[3].cancelled).assertTrue();
    });

    it('cancelsReplacedCandidatesAndSuspendsPrewarmingBehindAnotherViewer', 0, async () => {
      const s = new LetterScenario([pure('obsolete')]);
      const model = s.model;
      model.acceptHomeEntries([letter('plain'), pure('warm')]);
      expect(s.requests[0].cancelled).assertTrue();
      expect(model.current?.id).assertEqual('plain');
      model.setMediaCovered(model.presentationId, true);
      expect(s.requests[1].cancelled).assertTrue();
      model.setMediaCovered(model.presentationId, false);
      expect(s.requests.length).assertEqual(3);
      model.setEligible(false);
      expect(s.requests[2].cancelled).assertTrue();
      s.clock.tick(20000);
      await nextTurn();
      expect(model.current?.id).assertEqual('plain');
      expect(model.isCurrent(model.presentationId)).assertFalse();
    });

    it('timesOutEvenWhenDestroyNeverResolvesAndKeepsFailedPureMotionEscapable', 0, async () => {
      const required = pure('timeout', false);
      const s = new LetterScenario([required]);
      s.clock.tick(2500);
      s.clock.tick(17499);
      expect(s.model.motion.showsRing()).assertTrue();
      s.clock.tick(1);
      await nextTurn();
      expect(s.requests[0].cancelled).assertTrue();
      expect(s.model.motion.state).assertEqual('failed');
      s.model.motion.hasPoster = true;
      expect(s.model.motion.canSkip(required)).assertFalse();
      s.model.motion.hasPoster = false;
      expect(s.model.closeButton(s.model.presentationId)).assertTrue();
      expect(s.repository.actions.length).assertEqual(0);
    });

    it('revealsFailuresWithoutSleepingAndNeverPreloadsUnsafePaths', 0, async () => {
      const bad = pure('bad', false);
      const unsafe = pure('unsafe', false);
      unsafe.heroUrl = '//example.com/video.json';
      const s = new LetterScenario([bad, unsafe]);
      s.requests[0].fail();
      await nextTurn();
      expect(s.model.current?.id).assertEqual('bad');
      expect(s.model.motion.showsRing()).assertFalse();
      expect(s.model.closeButton(s.model.presentationId)).assertTrue();
      s.model.finishPresentation(s.model.presentationId);
      expect(s.model.current?.id).assertEqual('unsafe');
      expect(s.model.motion.state).assertEqual('failed');
      expect(s.requests.length).assertEqual(1);
    });

    it('boundsTheCacheAndDoesNotLetAnEvictedDownloadReplaceANewOne', 0, async () => {
      const s = new LetterScenario([]);
      const old = s.cache.prepare('/one');
      void s.cache.prepare('/two');
      void s.cache.prepare('/three');
      void s.cache.prepare('/four');
      expect(s.requests[0].cancelled).assertTrue();
      const latest = s.cache.prepare('/one');
      s.requests[0].succeed();
      expect(await old === undefined).assertTrue();
      expect(s.cache.prepare('/one') === latest).assertTrue();
      s.requests[4].succeed();
      expect((await latest)?.ratio).assertEqual(4 / 3);
      s.cache.clear();
    });

    it('keepsLegacyHomeAndIsolatesAnInvalidOptionalEnvelope', 0, () => {
      const legacy: LobbyFeed = decodeLobbyFeed(LEGACY_HOME, 'playeralice');
      expect(legacy.homeLetters.length).assertEqual(0);
      expect(decodeLobbyFeed(homeWith('null'), 'playeralice').homeLetters.length).assertEqual(0);
      expect(decodeLobbyFeed(homeWith('{"items":false}'), 'playeralice').homeLetters.length).assertEqual(0);
      expect(failureCode(() => decodeLobbyFeed('{}', 'playeralice'))).assertEqual('CONTRACT_ERROR');
    });

    it('decodesTheThreeTemplatesAndEveryHeroTypeWithoutCoercion', 0, () => {
      const welcome: HomeLetter = letter('first', 'welcome', 'lottie');
      welcome.heroPosterUrl = 'https://example.com/poster.png';
      const invitation: HomeLetter = letter('second', 'invitation', 'video');
      invitation.themeMode = 'dark';
      invitation.heroLoop = true;
      invitation.dismissible = false;
      const note: HomeLetter = letter('third', 'announcement', 'none');
      note.themeMode = 'light';
      const image: HomeLetter = letter('fourth', 'welcome', 'image');
      const items: HomeLetter[] = decodeLobbyFeed(homeWith(JSON.stringify({ items: [welcome, invitation, note, image] })),
        'playeralice').homeLetters;
      expect(items.map((item: HomeLetter) => item.template).join(',')).assertEqual('welcome,invitation,announcement');
      expect(items.map((item: HomeLetter) => item.themeMode).join(',')).assertEqual('auto,dark,light');
      expect(items.map((item: HomeLetter) => item.heroType).join(',')).assertEqual('lottie,video,none');
      expect(JSON.stringify(items[0])).assertEqual(JSON.stringify(welcome));
      expect(items[1].heroLoop).assertTrue();
      expect(items[1].dismissible).assertFalse();
      expect(decodeLobbyFeed(homeWith(JSON.stringify({ items: [image] })), 'playeralice').homeLetters[0].heroType)
        .assertEqual('image');
    });

    it('skipsBadItemsAndDuplicateIdsWithoutDroppingLaterGoodItems', 0, () => {
      const good: string = JSON.stringify(letter('valid'));
      const invalidFlag: string = good.replace('"heroLoop":false', '"heroLoop":0');
      const invalidTemplate: string = good.replace('"template":"welcome"', '"template":"other"');
      const later: string = JSON.stringify(letter('later'));
      const items: HomeLetter[] = decodeLobbyFeed(homeWith(`{"items":[null,${invalidFlag},${invalidTemplate},${good},${good},${later}]}`),
        'playeralice').homeLetters;
      expect(items.map((item: HomeLetter) => item.id).join(',')).assertEqual('valid,later');
    });

    it('negotiatesTheFourTemplatesOnlyForTheHomeRead', 0, async () => {
      const transport: StubTransport = new StubTransport();
      const repo: HttpsGameRepository = new HttpsGameRepository('https://api.example.com', transport);
      replyLogin(transport, 'fixture');
      await repo.login('alice', 'fixture');
      transport.reply(200, LEGACY_HOME);
      await repo.home();
      transport.reply(200, ACK);
      await repo.acknowledgeHomeLetter('welcome', { action: 'cta', requestId: 'act-1' });
      const key: string = 'X-Home-Letter-Templates';
      expect(transport.requests[2].method).assertEqual('GET');
      expect(transport.requests[2].headers[key]).assertEqual('welcome,invitation,announcement,immersive');
      for (const i of [0, 1, 3]) { expect(transport.requests[i].headers[key] === undefined).assertTrue(); }
    });

    it('limitsHideTitleToImmersiveAndIsolatesWrongFlagsAndEmptyHiddenLetters', 0, () => {
      const hidden: HomeLetter = letter('hidden', 'immersive', 'image');
      hidden.hideTitle = true;
      const legacy: HomeLetter = letter('legacy', 'invitation');
      legacy.hideTitle = true;
      const missing: string = JSON.stringify(letter('missing', 'immersive')).replace('"hideTitle":false,', '');
      const wrong: string = JSON.stringify(hidden).replace('"hideTitle":true', '"hideTitle":1');
      const empty: HomeLetter = letter('empty', 'immersive');
      empty.hideTitle = true;
      empty.badgeText = empty.subtitle = empty.content = ' ';
      const items: HomeLetter[] = decodeLobbyFeed(homeWith(`{"items":[${wrong},${JSON.stringify(empty)},` +
        `${JSON.stringify(legacy)},${missing},${missing},${JSON.stringify(hidden)}]}`), 'playeralice').homeLetters;
      expect(items.map((item: HomeLetter) => item.id).join(',')).assertEqual('legacy,missing,hidden');
      expect(items[0].hideTitle).assertFalse();
      expect(items[1].hideTitle).assertFalse();
      expect(items[2].hideTitle).assertTrue();
    });

    it('hidesOnlyOptionalEmptyImmersiveActions', 0, () => {
      const item: HomeLetter = letter('empty', 'immersive');
      item.buttonText = ' ';
      item.actionUrl = '';
      expect(showsHomeLetterAction(item)).assertFalse();
      item.actionUrl = '/rewards';
      expect(showsHomeLetterAction(item)).assertTrue();
      item.actionUrl = '';
      item.buttonText = '继续';
      expect(showsHomeLetterAction(item)).assertTrue();
      item.buttonText = '';
      item.dismissible = false;
      expect(showsHomeLetterAction(item)).assertTrue();
      const model = new HomeLettersViewModel(new MockGameRepository(0), () => {});
      model.bindOwner('reader');
      model.setEligible(true);
      model.acceptHomeEntries([item]);
      expect(model.acknowledge(model.presentationId, 'dismiss')).assertFalse();
      expect(model.acknowledge(model.presentationId, 'cta')).assertTrue();
      expect(model.acknowledge(model.presentationId, 'cta')).assertFalse();
      item.dismissible = true;
      item.template = 'announcement';
      expect(showsHomeLetterAction(item)).assertTrue();
    });

    it('classifiesPureMotionIndependentlyOfButtonsAndPosters', 0, () => {
      const item: HomeLetter = letter('motion', 'immersive', 'lottie');
      item.hideTitle = true;
      item.content = item.subtitle = item.badgeText = ' ';
      item.heroPosterUrl = '/still.png';
      expect(isPureHomeLetterLottie(item)).assertTrue();
      item.buttonText = item.actionUrl = '';
      expect(isPureHomeLetterLottie(item)).assertTrue();
      item.subtitle = '副说明';
      expect(hasHomeLetterMessage(item)).assertTrue();
      item.subtitle = '';
      item.badgeText = '角标';
      expect(isPureHomeLetterLottie(item)).assertFalse();
      item.badgeText = '';
      item.content = '正文';
      expect(isPureHomeLetterLottie(item)).assertFalse();
      item.content = '';
      item.hideTitle = false;
      expect(isPureHomeLetterLottie(item)).assertFalse();
      item.hideTitle = true;
      item.heroUrl = '';
      expect(isPureHomeLetterLottie(item)).assertFalse();
    });

    it('fitsTheOriginalAspectToPortraitLandscapeAndSymmetricSafeBounds', 0, () => {
      const square = homeLetterLottieSize(390, 844, 1, true, true, 0, 42, 24);
      expect(square.width).assertEqual(390);
      expect(square.height).assertEqual(390);
      const wide = homeLetterLottieSize(390, 844, 16 / 9, true, false, 3, 42, 24);
      expect(wide.width).assertEqual(384);
      expect(wide.height).assertEqual(216);
      const tall = homeLetterLottieSize(844, 390, 9 / 16, true, true, 32, 20, 15);
      expect(Math.round(tall.height * 10)).assertEqual(3198);
      expect(Math.round(tall.width * 10)).assertEqual(1799);
      expect(homeLetterLottieSize(844, 390, 1, true, false, 0, 0, 0).height).assertEqual(351);
      expect(homeLetterLottieSize(1440, 900, 1, true, true, 0, 0, 0).height).assertEqual(738);
      expect(homeLetterLottieSize(1440, 900, 1, false, false, 0, 0, 0).height).assertEqual(460);
    });

    it('doesNotReserveFloatingActionsTwiceInShortOrTallWindows', 0, () => {
      const portrait = homeLetterLottieSize(390, 844, 9 / 16, true, true, 0, 42, 28);
      expect(Math.round(portrait.width)).assertEqual(389);
      expect(Math.round(portrait.height)).assertEqual(692);
      const landscape = homeLetterLottieSize(837, 388, 16 / 9, true, true, 23, 0, 28);
      expect(Math.round(landscape.width)).assertEqual(566);
      expect(Math.round(landscape.height)).assertEqual(318);
      const short = homeLetterLottieSize(840, 320, 1, true, true, 18, 44, 20);
      expect(short.height).assertEqual(232);
    });

    it('startsOnlyWhenEligibleAndLimitsOneSessionToThreeDistinctLetters', 0, () => {
      const model: HomeLettersViewModel = new HomeLettersViewModel(new MockGameRepository(0), () => {});
      const first: HomeLetter = letter('one');
      const others: HomeLetter[] = [letter('two'), letter('three'), letter('four')];
      model.bindOwner('account-a');
      model.acceptHomeEntries([first, first, ...others]);
      expect(model.current).assertNull();
      model.setEligible(true);
      expect(model.queueIndex).assertEqual(1);
      expect(model.queueTotal).assertEqual(3);
      expect(model.current?.id).assertEqual('one');
      model.setEligible(false);
      expect(model.acknowledge(model.presentationId, 'cta')).assertFalse();
      model.setEligible(true);
      for (const id of ['one', 'two', 'three']) {
        const presentation: number = model.presentationId;
        expect(model.current?.id).assertEqual(id);
        expect(model.acknowledge(presentation, 'dismiss')).assertTrue();
        model.finishPresentation(presentation);
      }
      model.acceptHomeEntries([first, ...others]);
      expect(model.current).assertNull();
      expect(model.queueIndex).assertEqual(3);
    });

    it('blocksDismissalAndClearsCurrentAndQueuedLettersOnOwnerChange', 0, () => {
      const model: HomeLettersViewModel = new HomeLettersViewModel(new MockGameRepository(0), () => {});
      const locked: HomeLetter = letter('locked');
      locked.dismissible = false;
      model.bindOwner('account-a');
      model.setEligible(true);
      model.acceptHomeEntries([locked, letter('private-letter')]);
      const old: number = model.presentationId;
      expect(model.acknowledge(old, 'dismiss')).assertFalse();
      expect(model.closing).assertFalse();
      model.bindOwner('account-b');
      model.setEligible(true);
      expect(model.current).assertNull();
      expect(model.queueTotal).assertEqual(0);
      model.acceptHomeEntries([locked]);
      model.finishPresentation(old);
      expect(model.current?.id).assertEqual('locked');
      expect(model.acknowledge(model.presentationId, 'cta')).assertTrue();
      model.bindOwner('');
      expect(model.current).assertNull();
      expect(model.queueIndex).assertEqual(0);
    });

    it('deliversHomeSnapshotAfterPasswordGateAndClearsItOnSignOut', 0, async () => {
      const vm: AppSessionViewModel = new AppSessionViewModel(new HomeLetterFeedRepository(0));
      await vm.login('alice', 'Starward1234');
      expect(vm.gate).assertEqual('password');
      expect(vm.homeLetters.owner).assertEqual('');
      vm.setHomeFeedActive(true);
      await vm.changePassword('Starward1234', 'NewStarward1234', 'NewStarward1234');
      vm.homeLetters.setEligible(true);
      expect(vm.homeLetters.current?.id).assertEqual('first');
      vm.logout();
      expect(vm.homeLetters.current).assertNull();
      expect(vm.homeLetters.owner).assertEqual('');
    });

    it('retriesTheSameReceiptAfterNetworkFailureWithoutBlockingTheQueue', 0, async () => {
      const transport: StubTransport = new StubTransport();
      const repo: HttpsGameRepository = new HttpsGameRepository('https://api.example.com', transport);
      replyLogin(transport, 'synthetic-raw-token');
      await repo.login('alice', 'fixture-password');
      let sequence: number = 0;
      const model: HomeLettersViewModel = new HomeLettersViewModel(repo, () => {}, () => `act-${++sequence}`);
      const items: HomeLetter[] = [letter('welcome'), letter('next')];
      model.bindOwner('playeralice');
      model.setEligible(true);
      model.acceptHomeEntries(items);
      transport.failure = new GameFailure('TIMEOUT', '连接超时');
      const presentation: number = model.presentationId;
      expect(model.acknowledge(presentation, 'cta')).assertTrue();
      expect(model.acknowledge(presentation, 'dismiss')).assertFalse();
      model.finishPresentation(presentation);
      expect(model.current?.id).assertEqual('next');
      expect(model.queueIndex).assertEqual(2);
      expect(model.queueTotal).assertEqual(2);
      await nextTurn();
      transport.failure = null;
      transport.deferNext();
      model.acceptHomeEntries(items);
      model.acceptHomeEntries(items);
      expect(transport.requests.length).assertEqual(4);
      expect(transport.requests[2].body).assertEqual('{"action":"cta","requestId":"act-1"}');
      expect(transport.requests[3].body).assertEqual(transport.requests[2].body);
      expect(transport.requests[3].url).assertEqual('https://api.example.com/api/questions/v1/home-letters/welcome/ack');
      expect(transport.requests[3].method).assertEqual('POST');
      expect(transport.requests[3].token).assertEqual('synthetic-raw-token');
      transport.complete(200, ACK);
      await nextTurn();
      model.acceptHomeEntries(items);
      expect(transport.requests.length).assertEqual(4);
      expect(sequence).assertEqual(1);
    });

    it('validatesTheReceiptFieldsAndDiscardsAResponseAfterAccountRotation', 0, async () => {
      const command: HomeLetterAckCommand = { action: 'cta', requestId: 'act-1' };
      const receipt = decodeHomeLetterAck(ACK, 'welcome', command);
      expect(receipt.viewCount).assertEqual(1);
      expect(receipt.lastViewedAt).assertEqual('2026-12-09T10:00:00Z');
      expect(failureCode(() => decodeHomeLetterAck(ACK, 'other', command))).assertEqual('CONTRACT_ERROR');
      expect(failureCode(() => decodeHomeLetterAck(ACK.replace('act-1', 'other'), 'welcome', command)))
        .assertEqual('CONTRACT_ERROR');
      const transport: StubTransport = new StubTransport();
      const repo: HttpsGameRepository = new HttpsGameRepository('https://api.example.com', transport);
      replyLogin(transport, 'fixture-a');
      await repo.login('alice', 'fixture-password');
      transport.deferNext();
      const observed = repo.acknowledgeHomeLetter('welcome', command).then(() => '', (error: GameFailure) => error.code);
      await repo.logout();
      replyLogin(transport, 'fixture-b', 'playerbob');
      await repo.login('bob', 'fixture-password');
      transport.complete(401, '{}');
      expect(await observed).assertEqual('CANCELLED');
      transport.reply(200, LEGACY_HOME);
      expect((await repo.home()).homeLetters.length).assertEqual(0);
      expect(transport.requests[transport.requests.length - 1].token).assertEqual('fixture-b');
    });

    it('onlyDispatchesSupportedInternalPathsOrPlainHttpLinks', 0, () => {
      expect(homeLetterLinkKind('')).assertEqual('none');
      expect(homeLetterLinkKind('/play/q1/content/c1?from=home')).assertEqual('internal');
      expect(homeLetterLinkKind('https://example.com/guide')).assertEqual('external');
      for (const href of ['//example.com', '/%2Fexample.com', '/%5Cexample.com', '/unknown',
        'https://user@example.com/guide', 'https://example.com/ guide', 'javascript:void(0)']) {
        expect(homeLetterLinkKind(href)).assertEqual('invalid');
      }
    });

    it('validatesHttpsAnimationPathsAndBoundedStandaloneLottieData', 0, () => {
      // Local Unit Test 宿主预览器不执行原生 @kit.ArkTS url.URL.parseURL，此处通过注入解析器验证路径与策略边界，真实 TLS/URL 解析在真机验收。
      const policies: RemoteMediaPolicy[] = [];
      const resolveWithPolicy = (value: string, policy: RemoteMediaPolicy): RemoteMediaTarget => {
        policies.push(policy);
        return new RemoteMediaTarget(value);
      };
      expect(homeLetterLottieTarget('https://example.com/intro.json?signature=a%2Fb', resolveWithPolicy)?.href)
        .assertEqual('https://example.com/intro.json?signature=a%2Fb');
      expect(policies.length).assertEqual(1);
      expect(policies[0].allowPublicIp).assertFalse();
      expect(policies[0].fixedTimeoutMs).assertEqual(20000);
      expect(policies[0].allowsFixturePath('/__starward_test_media/welcome.json')).assertTrue();
      expect(policies[0].allowsFixturePath('/other/welcome.json')).assertFalse();
      expect(hasSafeHomeLetterLottiePath('/lottie/welcome.json')).assertTrue();
      for (const url of ['http://example.com/a.json', '//example.com/a.json',
        'https://example.com/%2e%2e/a.json', 'https://example.com/a%2fb.json', 'https://user@example.com/a.json']) {
        expect(hasSafeHomeLetterLottiePath(url)).assertFalse();
        expect(homeLetterLottieTarget(url, resolveWithPolicy) === undefined).assertTrue();
      }
      expect(homeLetterLottieTarget('https://127.0.0.1/a.json') === undefined).assertTrue();
      expect(decodeHomeLetterLottie(LOTTIE, LOTTIE.length)['w']).assertEqual(200);
      expect(failureCode(() => decodeHomeLetterLottie(LOTTIE, HOME_LETTER_LOTTIE_MAX_BYTES + 1))).assertEqual('CONTRACT_ERROR');
      for (const data of ['{}', '{', LOTTIE.replace('"fr":30', '"fr":0'), LOTTIE.replace('"layers":[', '"segments":[{}],"layers":['),
        LOTTIE.replace('"assets":[]', '"assets":[{"id":"pic","p":"picture.png"}]'),
        LOTTIE.replace('"k":100', '"k":100,"x":"expression"'), LOTTIE.replace('"ind":1', '"ind":1,"parent":1')]) {
        expect(failureCode(() => decodeHomeLetterLottie(data, data.length))).assertEqual('CONTRACT_ERROR');
      }
    });

    it('acceptsExactlyTenMiBAndRejectsOversizeNonVectorAndInvalidFrameRanges', 0, () => {
      expect(HOME_LETTER_LOTTIE_MAX_BYTES).assertEqual(10485760);
      const atLimit: string = LOTTIE.padEnd(10485760, ' ');
      expect(decodeHomeLetterLottie(atLimit, atLimit.length)['h']).assertEqual(150);
      expect(failureCode(() => decodeHomeLetterLottie(atLimit, atLimit.length + 1))).assertEqual('CONTRACT_ERROR');
      for (const data of [LOTTIE.replace('"ty":4', '"ty":2'), LOTTIE.replace('"op":60', '"op":0.9'),
        LOTTIE.replace('"assets":[]', '"assets":[{"id":"i","layers":[],"p":"data:image/png;base64,AA=="}]'),
        LOTTIE.replace('"w":200', '"w":4097'), LOTTIE.replace('"h":150', '"h":0')]) {
        expect(failureCode(() => decodeHomeLetterLottie(data, data.length))).assertEqual('CONTRACT_ERROR');
      }
    });

    it('keepsAnAnimationPosterOnFailureAndCollapsesAStageWithoutFallback', 0, () => {
      const welcome: HomeLetter = letter('welcome', 'welcome', 'lottie');
      expect(showsHomeLetterHero(welcome, false, false)).assertTrue();
      expect(showsHomeLetterHero(welcome, true, true)).assertTrue();
      expect(showsHomeLetterHero(welcome, true, false)).assertFalse();
      expect(showsHomeLetterHero(letter('news', 'announcement', 'video'), false, true)).assertFalse();
    });
  });
}
