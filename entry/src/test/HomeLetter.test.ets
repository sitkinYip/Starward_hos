import { describe, expect, it } from '@ohos/hypium';
import { HomeLetter, HomeLetterAckCommand, HomeLetterHeroType, HomeLetterTemplate, homeLetterLinkKind,
  showsHomeLetterHero } from '../main/ets/business/HomeLetter';
import { LobbyFeed } from '../main/ets/business/LobbyFeed';
import { GameFailure } from '../main/ets/business/Models';
import { decodeLobbyFeed } from '../main/ets/data/DtoDecoder';
import { decodeHomeLetterAck } from '../main/ets/data/HomeLetterDecoder';
import { decodeHomeLetterLottie, HOME_LETTER_LOTTIE_MAX_BYTES } from '../main/ets/data/HomeLetterLottieDecoder';
import { HttpsGameRepository } from '../main/ets/data/HttpsGameRepository';
import { MockGameRepository } from '../main/ets/data/MockGameRepository';
import { AppSessionViewModel } from '../main/ets/features/AppSessionViewModel';
import { HomeLettersViewModel } from '../main/ets/features/HomeLettersViewModel';
import { hasSafeHomeLetterLottiePath, homeLetterLottieTarget } from '../main/ets/platform/media/HomeLetterLottieLoader';
import { RemoteMediaPolicy, RemoteMediaTarget } from '../main/ets/platform/network/RemoteMediaTarget';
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

export default function homeLetterTests(): void {
  describe('HomeLetter', () => {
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

    it('keepsAnAnimationPosterOnFailureAndCollapsesAStageWithoutFallback', 0, () => {
      const welcome: HomeLetter = letter('welcome', 'welcome', 'lottie');
      expect(showsHomeLetterHero(welcome, false, false)).assertTrue();
      expect(showsHomeLetterHero(welcome, true, true)).assertTrue();
      expect(showsHomeLetterHero(welcome, true, false)).assertFalse();
      expect(showsHomeLetterHero(letter('news', 'announcement', 'video'), false, true)).assertFalse();
    });
  });
}
