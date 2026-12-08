import { describe, expect, it } from '@ohos/hypium';
import { GameplayMinigameConfig } from '../main/ets/business/GameplayModels';
import { computeRemainingCooldownMs, computeServerTimeOffsetMs, encodeConnectMessage,
  encodeHostContextUpdateMessage, encodeHostStateUpdateMessage, encodeHostSubmitErrorMessage,
  encodeHostSubmitSuccessMessage, isAllowedMinigameSubresourceOrNavigation, isAllowedMinigameUrl, MinigameContext,
  MinigameHostState, parseMinigameOrigin } from '../main/ets/business/MinigameProtocol';
import { encodeHostInitMessage, parseGameMessage } from '../main/ets/jsapi/MinigameJsapiHandshake';

const ORIGIN = 'https://games.sitkin.top';
const PATH = '/minigames/star-pulse/0123456789/index.html';
const NOW = '2026-12-04T05:00:00.000Z';

export default function minigameProtocolTests(): void {
  describe('MinigameProtocol', () => {
    it('acceptsCanonicalEntryAndOnlyExplicitIsolatedOrigins', 0, () => {
      const isolated = 'https://127.0.0.1:9443';
      expect(isAllowedMinigameUrl(ORIGIN + PATH)).assertTrue();
      expect(parseMinigameOrigin(ORIGIN + PATH)).assertEqual(ORIGIN);
      expect(isAllowedMinigameUrl(isolated + PATH)).assertFalse();
      expect(isAllowedMinigameUrl(isolated + PATH, [isolated])).assertTrue();
      expect(isAllowedMinigameUrl(isolated + PATH, [isolated + '/'])).assertFalse();
    });

    it('rejectsNonCanonicalAuthorityPathAndOtherSchemes', 0, () => {
      const invalid: string[] = [
        ORIGIN + PATH + '?a=1', ORIGIN + PATH + '?', ORIGIN + PATH + '#', ORIGIN + PATH + '#x',
        ORIGIN + PATH + ' ', ORIGIN + '/minigames/a/0123456789/index.html',
        ORIGIN + '/minigames/star/012345678X/index.html', ORIGIN + '/dir/../minigames/star/0123456789/index.html',
        ORIGIN + ':443' + PATH, ORIGIN + ':65536' + PATH, ORIGIN + '@other.example' + PATH,
        'https://name@games.sitkin.top' + PATH,
        'https://games.sitkin.top\\' + PATH, 'https://games.sitkin.top.' + PATH,
        'file://' + PATH, 'blob:' + ORIGIN + PATH, 'data:text/html,foo', 'javascript:void(0)',
        'http://games.sitkin.top' + PATH, 'https://2130706433' + PATH, 'https://0x7f00000a' + PATH,
        'https://127.000.0.1' + PATH
      ];
      invalid.forEach((url: string) => expect(isAllowedMinigameUrl(url, [parseMinigameOrigin(url)])).assertFalse());
      expect(isAllowedMinigameUrl('https://games.sitkin.top.evil.example' + PATH)).assertFalse();
    });

    it('restrictsMainFrameToTheExactEntryAndSubresourcesToItsOrigin', 0, () => {
      const entry = ORIGIN + PATH;
      expect(isAllowedMinigameSubresourceOrNavigation(entry, ORIGIN, true, entry)).assertTrue();
      expect(isAllowedMinigameSubresourceOrNavigation(entry.replace('star-pulse', 'other'), ORIGIN, true, entry)).assertFalse();
      expect(isAllowedMinigameSubresourceOrNavigation(entry + '#x', ORIGIN, true, entry)).assertFalse();
      expect(isAllowedMinigameSubresourceOrNavigation(ORIGIN + '/asset.js?v=1', ORIGIN, false, entry)).assertTrue();
      expect(isAllowedMinigameSubresourceOrNavigation('https://other.example/a', ORIGIN, false, entry)).assertFalse();
      expect(isAllowedMinigameSubresourceOrNavigation('blob:' + entry, ORIGIN, false, entry)).assertFalse();
      expect(isAllowedMinigameSubresourceOrNavigation('http://games.sitkin.top/a', ORIGIN, false, entry)).assertFalse();
    });

    it('parsesReadyExitEventsAndBoundedSubmissionFacts', 0, () => {
      const ready = parseGameMessage('{"type":"game:ready","payload":{"capabilities":{"inGameCooldown":true,"inGameRetry":false}}}');
      expect(ready?.capabilities?.inGameCooldown).assertTrue();
      expect(ready?.capabilities?.inGameRetry).assertFalse();
      expect(ready?.capabilities?.customExit).assertFalse();
      const submit = parseGameMessage('{"type":"game:submit","requestId":"session:1","payload":' +
        '{"outcome":"passed","score":3.5,"answer":"星","summary":"通关","durationMs":0,"stats":{"步数":5,"难度":"普通"}}}');
      expect(submit?.requestId).assertEqual('session:1');
      expect(submit?.submit?.score).assertEqual(3.5);
      expect(submit?.submit?.stats?.['难度']).assertEqual('普通');
      expect(parseGameMessage('{"type":"game:exit","payload":{"reason":"completed"}}')?.type).assertEqual('game:exit');
      expect(parseGameMessage('{"type":"game:event","payload":{"name":"exit_requested","payload":{}}}')?.eventName)
        .assertEqual('exit_requested');
    });

    it('acceptsOnlyBooleanCustomExitOnReady', 0, () => {
      const prefix = '{"type":"game:ready","payload":{"capabilities":{"inGameCooldown":false,"inGameRetry":true,' +
        '"customExit":';
      expect(parseGameMessage(prefix + 'true}}}')?.capabilities?.customExit).assertTrue();
      expect(parseGameMessage(prefix + 'false}}}')?.capabilities?.customExit).assertFalse();
      for (const value of ['null', '1', '"true"', '{}', '[]']) {
        expect(parseGameMessage(prefix + value + '}}}')).assertNull();
      }
      expect(parseGameMessage('{"type":"game:ready","payload":{"capabilities":{"customExit":true}}}')).assertNull();
    });

    it('parsesJsapiAsAnIndependentGameMessage', 0, () => {
      const prefix = '{"type":"game:jsapi","requestId":"r","payload":';
      const message = parseGameMessage(prefix + '{"method":"ui.requestExit","params":{}}}');
      expect(message?.type).assertEqual('game:jsapi');
      expect(message?.jsapi?.method).assertEqual('ui.requestExit');
      expect(message?.jsapi?.requestId).assertEqual('r');
      expect(message?.capabilities).assertNull();
      expect(message?.submit).assertNull();
      expect(parseGameMessage(prefix + '{"method":"ui.requestExit","params":[]}}')).assertNull();
      expect(parseGameMessage(prefix + '{"method":"requestExit"}}')).assertNull();
      expect(parseGameMessage('{"type":"game:jsapi","payload":{"method":"ui.requestExit"}}')).assertNull();
    });

    it('rejectsInvalidEnvelopeAndNonScalarStats', 0, () => {
      const prefix = '{"type":"game:submit","requestId":"r","payload":{"outcome":"passed",';
      const invalid: string[] = [
        '', 'null', '[]', '{"type":"game:ready","payload":{"capabilities":{"inGameCooldown":1,"inGameRetry":true}}}',
        '{"type":"game:submit","requestId":" ","payload":{"outcome":"passed"}}',
        '{"type":"game:submit","requestId":"r","payload":{"outcome":"correct"}}',
        '{"type":"game:exit","payload":{"reason":"other"}}',
        '{"type":"game:event","payload":{"name":"exit_requested","payload":[]}}',
        prefix + '"durationMs":-1}}', prefix + '"durationMs":1.5}}', prefix + '"durationMs":86400001}}',
        prefix + '"score":1e309}}', prefix + '"score":1000000001}}', prefix + '"answer":null}}',
        prefix + '"stats":{"flag":true}}}', prefix + '"stats":{"nested":[]}}}', prefix + '"stats":{"score":1e309}}}',
        prefix + '"summary":"' + '星'.repeat(121) + '"}}',
        '{"type":"game:event","payload":{"name":"' + 'a'.repeat(33000) + '"}}'
      ];
      invalid.forEach((raw: string) => expect(parseGameMessage(raw)).assertNull());
    });

    it('serializesV1PublicContextAndBothReceiptShapes', 0, () => {
      const config = new GameplayMinigameConfig();
      config.gameConfigJson = '{"test":{"stars":[1,2]}}';
      config.minScore = 42;
      config.judgeMode = 'score';
      const context: MinigameContext = { theme: 'light', muted: true, reducedMotion: true,
        safeArea: { top: 22, right: 0, bottom: 14, left: 0 } };
      const state: MinigameHostState = { wrongCount: 1, cooldownUntil: null, locked: false, serverTime: NOW };
      expect(encodeConnectMessage('session')).assertEqual('{"type":"starward:connect","protocolVersion":1,"sessionId":"session"}');
      const init = encodeHostInitMessage('session', 'play', config, true, context, state);
      expect(init.includes('"rules":{"hasPenalty":true,"judgeMode":"score","minScore":42}')).assertTrue();
      expect(init.includes('"config":{"test":{"stars":[1,2]}}')).assertTrue();
      expect(init.includes('"jsapi":{"version":1,"methods":["ui.requestExit"]}')).assertTrue();
      expect(init.includes('attemptToken')).assertFalse();
      const update = encodeHostContextUpdateMessage(context);
      expect(update.includes('"muted":true,"reducedMotion":true')).assertTrue();
      expect(update.includes('"jsapi"')).assertFalse();
      expect(encodeHostStateUpdateMessage(state).includes('"cooldownUntil":null')).assertTrue();
      expect(encodeHostSubmitSuccessMessage('r', state, 'rejected', false, 'LOCKED').includes('"reason":"LOCKED"')).assertTrue();
      expect(encodeHostSubmitErrorMessage('r', 'TIMEOUT', '请重试'))
        .assertEqual('{"type":"host:response","requestId":"r","ok":false,"error":{"code":"TIMEOUT","message":"请重试"}}');
    });

    it('usesServerOffsetAndClampsElapsedOrInvalidCooldown', 0, () => {
      const now = Date.parse(NOW);
      const offset = computeServerTimeOffsetMs(NOW, now - 1000);
      expect(offset).assertEqual(1000);
      expect(computeRemainingCooldownMs('2026-12-04T05:00:02.000Z', offset, now)).assertEqual(1000);
      expect(computeRemainingCooldownMs('2026-12-04T05:00:02.000Z', offset, now + 3000)).assertEqual(0);
      expect(computeRemainingCooldownMs(null, offset, now)).assertEqual(0);
      expect(computeServerTimeOffsetMs('2026-02-30T05:00:00.000Z', now)).assertEqual(0);
      expect(computeServerTimeOffsetMs('2026-12-04T24:00:00.000Z', now)).assertEqual(0);
      expect(computeServerTimeOffsetMs(NOW, Number.NaN)).assertEqual(0);
    });
  });
}
