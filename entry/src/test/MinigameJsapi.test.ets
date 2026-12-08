import { describe, expect, it } from '@ohos/hypium';
import { GameplayLevel, GameplayMinigameConfig } from '../main/ets/business/GameplayModels';
import { MinigameContext } from '../main/ets/business/MinigameProtocol';
import { parseGameMessage } from '../main/ets/jsapi/MinigameJsapiHandshake';
import { GameplayMinigameSession, MinigameSettlement } from '../main/ets/features/GameplayMinigameSession';
import { createDefaultMinigameJsapiRegistry } from '../main/ets/jsapi/DefaultMinigameJsapi';
import { encodeHostJsapiResponseMessage, hasEmptyJsapiParams, isValidJsapiMethodName, JSAPI_METHOD_UI_REQUEST_EXIT,
  JsapiRequest, JsapiResponse, parseJsapiRequest } from '../main/ets/jsapi/JsapiProtocol';
import { JsapiHostActions, JsapiOutcome, JsapiRegistry } from '../main/ets/jsapi/JsapiRegistry';

class ExitActions implements JsapiHostActions {
  ready: boolean = true;
  closing: boolean = false;
  exits: number = 0;

  isReady(): boolean { return this.ready; }
  isClosing(): boolean { return this.closing; }
  requestConfirmedExit(): JsapiOutcome {
    this.exits++;
    return 'confirm_shown';
  }
}

function exitRequest(params: Record<string, Object> | null = null): JsapiRequest {
  return { requestId: 'exit-1', method: JSAPI_METHOD_UI_REQUEST_EXIT, params };
}

function emptySuccess(request: JsapiRequest): JsapiResponse {
  return { requestId: request.requestId, ok: true, data: null, error: null };
}

function receive(session: GameplayMinigameSession, raw: string): void {
  const message = parseGameMessage(raw);
  if (message === null) { throw new Error('测试协议载荷无效'); }
  session.receive(message);
}

export default function minigameJsapiTests(): void {
  describe('MinigameJsapi', () => {
    it('validatesNamesAndRequestIdsWithinProtocolLimits', 0, () => {
      const boundaryMethod = 'ui.' + 'a'.repeat(77);
      expect(isValidJsapiMethodName(boundaryMethod)).assertTrue();
      expect(isValidJsapiMethodName(boundaryMethod + 'a')).assertFalse();
      expect(isValidJsapiMethodName('audio2.effects.playTone12')).assertTrue();
      for (const invalid of ['UI.requestExit', 'ui.RequestExit', 'requestExit', 'ui..requestExit', 'ui.exit-now', 'ui.exit\n']) {
        expect(isValidJsapiMethodName(invalid)).assertFalse();
      }
      const payload: Record<string, Object> = { 'method': JSAPI_METHOD_UI_REQUEST_EXIT };
      const id = 'a'.repeat(100);
      expect(parseJsapiRequest(id, payload)?.requestId).assertEqual(id);
      expect(parseJsapiRequest(id + 'a', payload)).assertNull();
      expect(parseJsapiRequest(' \t', payload)).assertNull();
      expect(parseJsapiRequest(4, payload)).assertNull();
      expect(parseJsapiRequest(undefined, payload)).assertNull();
      expect(parseJsapiRequest('r', {})).assertNull();
      expect(parseJsapiRequest('r', { 'method': true })).assertNull();
    });

    it('parsesAbsentAndObjectParamsAndRejectsNullScalarsAndArrays', 0, () => {
      expect(parseJsapiRequest('r', { 'method': 'ui.requestExit' })?.params).assertNull();
      const empty: Record<string, Object> = {};
      expect(hasEmptyJsapiParams(null)).assertTrue();
      expect(hasEmptyJsapiParams(empty)).assertTrue();
      expect(parseJsapiRequest('r', { 'method': 'ui.requestExit', 'params': empty })?.params).assertEqual(empty);
      const prefix = '{"type":"game:jsapi","requestId":"r","payload":{"method":"ui.requestExit","params":';
      for (const value of ['null', '[]', '""', 'true', '1']) {
        expect(parseGameMessage(prefix + value + '}}')).assertNull();
      }
    });

    it('registersExplicitMethodsAndReturnsAnIndependentManifest', 0, () => {
      const registry = createDefaultMinigameJsapiRegistry();
      registry.register('test.echo', emptySuccess);
      const manifest = registry.manifest();
      expect(manifest.version).assertEqual(1);
      expect(manifest.methods.join(',')).assertEqual('ui.requestExit,test.echo');
      manifest.methods.pop();
      expect(registry.listMethods().join(',')).assertEqual('ui.requestExit,test.echo');
      for (const method of ['test.echo', 'invalid']) {
        let rejected = false;
        try { registry.register(method, emptySuccess); } catch { rejected = true; }
        expect(rejected).assertTrue();
      }
      expect(registry.dispatch({ requestId: 'r', method: 'test.echo', params: null }, new ExitActions()).ok).assertTrue();
    });

    it('gatesDispatchAndContainsHandlerFailures', 0, () => {
      const registry = createDefaultMinigameJsapiRegistry();
      registry.register('test.throwError', () => { throw new Error('内部异常详情'); });
      const actions = new ExitActions();
      actions.ready = false;
      expect(registry.dispatch(exitRequest(), actions).error?.code).assertEqual('NOT_READY');
      actions.ready = true;
      actions.closing = true;
      expect(registry.dispatch(exitRequest(), actions).error?.code).assertEqual('DISALLOWED');
      actions.closing = false;
      expect(registry.dispatch({ requestId: 'missing', method: 'test.missing', params: null }, actions).error?.code)
        .assertEqual('METHOD_NOT_FOUND');
      const failure = registry.dispatch({ requestId: 'failure', method: 'test.throwError', params: null }, actions);
      expect(failure.requestId).assertEqual('failure');
      expect(failure.error?.code).assertEqual('INTERNAL_ERROR');
      expect(encodeHostJsapiResponseMessage(failure).includes('内部异常详情')).assertFalse();
      expect(actions.exits).assertEqual(0);
    });

    it('acceptsOnlyEmptyExitParamsAndEncodesTheResponseBranch', 0, () => {
      const registry = createDefaultMinigameJsapiRegistry();
      const actions = new ExitActions();
      const skip: Record<string, Object> = { 'skipConfirm': true };
      expect(hasEmptyJsapiParams(skip)).assertFalse();
      const rejected = registry.dispatch(exitRequest(skip), actions);
      expect(rejected.error?.code).assertEqual('INVALID_PARAMS');
      expect(encodeHostJsapiResponseMessage(rejected)).assertEqual(
        '{"type":"host:jsapiResponse","requestId":"exit-1","ok":false,' +
        '"error":{"code":"INVALID_PARAMS","message":"退出请求不接受参数。"}}');
      expect(registry.dispatch(exitRequest({ 'skipConfirm': false }), actions).ok).assertFalse();
      expect(registry.dispatch(exitRequest({ 'other': 0 }), actions).ok).assertFalse();
      expect(actions.exits).assertEqual(0);
      const empty: Record<string, Object> = {};
      const response = registry.dispatch(exitRequest(empty), actions);
      expect(encodeHostJsapiResponseMessage(response)).assertEqual(
        '{"type":"host:jsapiResponse","requestId":"exit-1","ok":true,"data":{"outcome":"confirm_shown"}}');
      expect(registry.dispatch(exitRequest(), actions).ok).assertTrue();
      expect(actions.exits).assertEqual(2);
    });

    it('advertisesAndDispatchesAnInjectedRegistryOnlyWhileAttached', 0, () => {
      const registry: JsapiRegistry = createDefaultMinigameJsapiRegistry();
      registry.register('test.echo', emptySuccess);
      const replies: string[] = [];
      let releases = 0;
      const session = new GameplayMinigameSession('play', new GameplayLevel(), new GameplayMinigameConfig(), null,
        '2026-12-07T05:00:00Z', () => 'test', async (): Promise<MinigameSettlement> => {
          throw new Error('本测试不提交答题');
        }, () => false, () => {}, registry);
      const context: MinigameContext = { theme: 'light', muted: true, reducedMotion: true,
        safeArea: { top: 0, right: 0, bottom: 0, left: 0 } };
      const init = session.initialMessage('session', context);
      expect(init.includes('"jsapi":{"version":1,"methods":["ui.requestExit","test.echo"]}')).assertTrue();
      const echo = '{"type":"game:jsapi","requestId":"r","payload":{"method":"test.echo"}}';
      session.attach((message: string) => { replies.push(message); }, () => { releases++; });
      receive(session, echo);
      expect(replies[0].includes('"code":"NOT_READY"')).assertTrue();
      expect(session.status).assertEqual('loading');
      receive(session, '{"type":"game:ready","payload":{"capabilities":{"inGameCooldown":false,"inGameRetry":false}}}');
      receive(session, echo);
      expect(replies[1]).assertEqual('{"type":"host:jsapiResponse","requestId":"r","ok":true}');
      session.updateContext(context);
      expect(replies[2].includes('"jsapi"')).assertFalse();
      expect(session.requestConfirmedExit()).assertEqual('confirm_shown');
      session.close();
      receive(session, echo);
      expect(session.requestConfirmedExit()).assertEqual('closed');
      expect(releases).assertEqual(1);
      expect(replies.length).assertEqual(3);
      expect(session.confirming).assertFalse();
    });
  });
}
