import { isValidJsapiMethodName, JSAPI_VERSION, JsapiManifest, JsapiRequest, JsapiResponse } from './JsapiProtocol';

export type JsapiOutcome = 'confirm_shown' | 'closed';

export interface JsapiHostActions {
  isReady: () => boolean;
  isClosing: () => boolean;
  requestConfirmedExit: () => JsapiOutcome;
}

export type JsapiHandler = (request: JsapiRequest, actions: JsapiHostActions) => JsapiResponse;

export function createJsapiErrorResponse(requestId: string, code: string, message: string): JsapiResponse {
  return { requestId, ok: false, data: null, error: { code, message } };
}

export function jsapiAvailabilityError(requestId: string, actions: JsapiHostActions): JsapiResponse | null {
  if (!actions.isReady()) {
    return createJsapiErrorResponse(requestId, 'NOT_READY', '小游戏尚未就绪。');
  }
  if (actions.isClosing()) {
    return createJsapiErrorResponse(requestId, 'DISALLOWED', '小游戏正在退出。');
  }
  return null;
}

export class JsapiRegistry {
  private readonly handlers: Map<string, JsapiHandler> = new Map();

  register(method: string, handler: JsapiHandler): void {
    if (!isValidJsapiMethodName(method) || this.handlers.has(method)) {
      throw new Error('JSAPI 方法名无效或已注册。');
    }
    this.handlers.set(method, handler);
  }

  listMethods(): string[] {
    return Array.from(this.handlers.keys());
  }

  manifest(): JsapiManifest {
    return { version: JSAPI_VERSION, methods: this.listMethods() };
  }

  dispatch(request: JsapiRequest, actions: JsapiHostActions): JsapiResponse {
    try {
      const availability = jsapiAvailabilityError(request.requestId, actions);
      if (availability !== null) { return availability; }
      const handler = this.handlers.get(request.method);
      if (handler === undefined) {
        return createJsapiErrorResponse(request.requestId, 'METHOD_NOT_FOUND', '宿主未提供此 JSAPI 方法。');
      }
      return handler(request, actions);
    } catch {
      return createJsapiErrorResponse(request.requestId, 'INTERNAL_ERROR', '宿主处理 JSAPI 请求失败。');
    }
  }
}
