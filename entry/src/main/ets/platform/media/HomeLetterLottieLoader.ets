import { taskpool, util } from '@kit.ArkTS';
import { http } from '@kit.NetworkKit';
import { decodeHomeLetterLottie, HOME_LETTER_LOTTIE_MAX_BYTES } from '../../data/HomeLetterLottieDecoder';
import { REMOTE_MEDIA_WEB_ORIGIN, RemoteMediaPolicy, RemoteMediaTarget, remoteMediaTimeoutMs,
  resolveRemoteMediaTarget } from '../network/RemoteMediaTarget';

export const HOME_LETTER_LOTTIE_TIMEOUT_MS: number = 20000;

const LOTTIE_POLICY: RemoteMediaPolicy = {
  allowPublicIp: false, requireFixtureProbe: false, fixedTimeoutMs: HOME_LETTER_LOTTIE_TIMEOUT_MS,
  allowsFixturePath: (path: string) => /^\/__starward_test_media\/[a-z0-9-]+\.json$/.test(path)
};

export function hasSafeHomeLetterLottiePath(source: string): boolean {
  if (source.length === 0 || source.length > 8192 || /[\s\\\u0000-\u001f\u007f]/.test(source)) { return false; }
  if (!/^https:\/\/[^/?#@]+(?:[/?#]|$)/i.test(source) && !(source.startsWith('/') && !source.startsWith('//'))) {
    return false;
  }
  const path: string = source.replace(/^https:\/\/[^/?#]+/i, '').split(/[?#]/)[0];
  return path.length >= 2 && !/%(?:2f|5c)|(?:^|\/)(?:\.|%2e){1,2}(?:\/|$)/i.test(path);
}

export function homeLetterLottieTarget(source: string,
  resolve: (value: string, policy: RemoteMediaPolicy) => RemoteMediaTarget | undefined = resolveRemoteMediaTarget
): RemoteMediaTarget | undefined {
  if (!hasSafeHomeLetterLottiePath(source)) { return undefined; }
  return resolve(source, LOTTIE_POLICY);
}

@Concurrent
function validateVector(buffer: ArrayBuffer): ArrayBuffer {
  const bytes: Uint8Array = new Uint8Array(buffer);
  const text: string = util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(bytes);
  decodeHomeLetterLottie(text, bytes.byteLength);
  return buffer;
}

/** 播放器会就地改写图层。第一次直接交出已解析的对象，再次播放才从可信原文创建独立副本。 */
export class HomeLetterLottieAsset {
  readonly ratio: number;
  private readonly text: string;
  private prepared: Record<string, Object> | undefined;

  constructor(text: string) {
    this.text = text;
    this.prepared = JSON.parse(text) as Record<string, Object>;
    this.ratio = (this.prepared['w'] as number) / (this.prepared['h'] as number);
  }

  takeData(): Record<string, Object> {
    const data: Record<string, Object> = this.prepared ?? JSON.parse(this.text) as Record<string, Object>;
    this.prepared = undefined;
    return data;
  }
}

export interface HomeLetterLottieRequest {
  load(source: string): Promise<HomeLetterLottieAsset>;
  cancel(): void;
}

export class HomeLetterLottieLoader implements HomeLetterLottieRequest {
  private request: http.HttpRequest | undefined;

  cancel(): void {
    const request: http.HttpRequest | undefined = this.request;
    this.request = undefined;
    try { request?.destroy(); } catch { /* 取消后不用处理底层请求异常。 */ }
  }

  async load(source: string): Promise<HomeLetterLottieAsset> {
    this.cancel();
    const target: RemoteMediaTarget | undefined = homeLetterLottieTarget(source);
    if (target === undefined) { throw new Error('首页信动画地址无效。'); }
    const task: http.HttpRequest = http.createHttp();
    this.request = task;
    try {
      task.enableAutoCookie(false);
      const response: http.HttpResponse = await task.request(target.href, {
        method: http.RequestMethod.GET,
        header: { 'Accept': 'application/json', 'Referer': REMOTE_MEDIA_WEB_ORIGIN },
        expectDataType: http.HttpDataType.ARRAY_BUFFER, usingCache: false, usingProxy: false,
        maxRedirects: 0, maxLimit: HOME_LETTER_LOTTIE_MAX_BYTES,
        connectTimeout: remoteMediaTimeoutMs(LOTTIE_POLICY), readTimeout: remoteMediaTimeoutMs(LOTTIE_POLICY),
        caData: target.caData, remoteValidation: 'system', enablePartialChain: false, reuseConnections: false
      });
      if (this.request !== task || response.responseCode !== 200 || !(response.result instanceof ArrayBuffer) ||
        response.result.byteLength > HOME_LETTER_LOTTIE_MAX_BYTES) { throw new Error('首页信动画下载失败。'); }
      // 关键帧对象树序列化可能超过 TaskPool 的 16 MiB 限制。只传回校验过的原始缓冲区。
      const checked = await taskpool.execute(validateVector, response.result) as ArrayBuffer;
      if (this.request !== task) { throw new Error('首页信动画已取消。'); }
      const text: string = util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(new Uint8Array(checked));
      return new HomeLetterLottieAsset(text);
    } catch {
      throw new Error('首页信动画无法加载。');
    } finally {
      if (this.request === task) { this.cancel(); }
    }
  }
}
