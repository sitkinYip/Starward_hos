import { hasEmptyJsapiParams, JSAPI_METHOD_UI_REQUEST_EXIT, JsapiRequest, JsapiResponse } from './JsapiProtocol';
import { createJsapiErrorResponse, jsapiAvailabilityError, JsapiHostActions, JsapiRegistry } from './JsapiRegistry';

function requestExit(request: JsapiRequest, actions: JsapiHostActions): JsapiResponse {
  if (!hasEmptyJsapiParams(request.params)) {
    return createJsapiErrorResponse(request.requestId, 'INVALID_PARAMS', '退出请求不接受参数。');
  }
  const availability = jsapiAvailabilityError(request.requestId, actions);
  if (availability !== null) { return availability; }
  const data: Record<string, Object> = { 'outcome': actions.requestConfirmedExit() };
  return { requestId: request.requestId, ok: true, data, error: null };
}

export function registerUiJsapiHandlers(registry: JsapiRegistry): void {
  registry.register(JSAPI_METHOD_UI_REQUEST_EXIT, requestExit);
}
