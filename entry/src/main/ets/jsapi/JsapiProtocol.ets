export const JSAPI_VERSION: number = 1;
export const JSAPI_METHOD_UI_REQUEST_EXIT: string = 'ui.requestExit';

const METHOD_NAME: RegExp = /^[a-z][a-z0-9]*(?:\.[a-z][a-zA-Z0-9]*)+$/;

export interface JsapiManifest {
  version: number;
  methods: string[];
}

export interface JsapiRequest {
  requestId: string;
  method: string;
  params: Record<string, Object> | null;
}

export interface JsapiError {
  code: string;
  message: string;
}

export interface JsapiResponse {
  requestId: string;
  ok: boolean;
  data: Record<string, Object> | null;
  error: JsapiError | null;
}

export function isValidJsapiMethodName(method: string): boolean {
  return method.length <= 80 && METHOD_NAME.test(method);
}

export function parseJsapiRequest(requestId: Object | undefined, payload: Record<string, Object>): JsapiRequest | null {
  if (typeof requestId !== 'string' || requestId.trim().length === 0 || requestId.length > 100) { return null; }
  const method = payload['method'];
  if (typeof method !== 'string' || !isValidJsapiMethodName(method)) { return null; }
  const params = payload['params'];
  if (params === undefined) { return { requestId, method, params: null }; }
  if (params === null || typeof params !== 'object' || Array.isArray(params)) { return null; }
  return { requestId, method, params: params as Record<string, Object> };
}

export function hasEmptyJsapiParams(params: Record<string, Object> | null): boolean {
  return params === null || Object.keys(params).length === 0;
}

export function encodeHostJsapiResponseMessage(response: JsapiResponse): string {
  return JSON.stringify({
    type: 'host:jsapiResponse', requestId: response.requestId, ok: response.ok,
    data: response.ok ? response.data ?? undefined : undefined,
    error: response.ok ? undefined : response.error ?? undefined
  });
}
