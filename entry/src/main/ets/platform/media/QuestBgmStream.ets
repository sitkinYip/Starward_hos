import { media } from '@kit.MediaKit';
import { http } from '@kit.NetworkKit';
import { REMOTE_MEDIA_WEB_ORIGIN, RemoteMediaTarget } from '../network/RemoteMediaTarget';

const MAX_TRACK_BYTES: number = 16 * 1024 * 1024;

export class QuestBgmDownloadResult {
  readonly status: number;
  readonly bytes?: ArrayBuffer;

  constructor(status: number, bytes?: ArrayBuffer) { this.status = status; this.bytes = bytes; }
}

export interface QuestBgmDownload {
  read(target: RemoteMediaTarget, timeoutMs: number): Promise<QuestBgmDownloadResult>;
  cancel(): void;
}

export class NativeQuestBgmDownload implements QuestBgmDownload {
  private request: http.HttpRequest | undefined;

  /** @throws {Error} 下载失败由播放器处理。 */
  async read(target: RemoteMediaTarget, timeoutMs: number): Promise<QuestBgmDownloadResult> {
    const request: http.HttpRequest = http.createHttp();
    this.request = request;
    request.enableAutoCookie(false);
    const response: http.HttpResponse = await request.request(target.href, {
      method: http.RequestMethod.GET,
      header: { 'Accept': 'audio/*,application/octet-stream;q=0.5', 'Referer': REMOTE_MEDIA_WEB_ORIGIN },
      expectDataType: http.HttpDataType.ARRAY_BUFFER,
      usingCache: false,
      usingProxy: false,
      maxRedirects: 0,
      maxLimit: MAX_TRACK_BYTES,
      connectTimeout: timeoutMs,
      readTimeout: timeoutMs,
      caData: target.caData,
      remoteValidation: 'system',
      enablePartialChain: false,
      reuseConnections: false
    });
    return new QuestBgmDownloadResult(response.responseCode,
      response.result instanceof ArrayBuffer ? response.result : undefined);
  }

  /** @throws {Error} 由流处理原生请求取消异常。 */
  cancel(): void {
    const request: http.HttpRequest | undefined = this.request;
    this.request = undefined;
    request?.destroy();
  }
}

export class QuestBgmStream {
  private readonly createDownload: () => QuestBgmDownload;
  private request?: QuestBgmDownload;
  private bytes?: Uint8Array;

  constructor(createDownload: () => QuestBgmDownload) { this.createDownload = createDownload; }

  async download(target: RemoteMediaTarget, timeoutMs: number): Promise<QuestBgmDownloadResult> {
    const request: QuestBgmDownload = this.createDownload();
    this.request = request;
    try {
      const response: QuestBgmDownloadResult = await request.read(target, timeoutMs);
      const bytes: ArrayBuffer | undefined = response.bytes;
      if (response.status !== 200 || !(bytes instanceof ArrayBuffer) ||
        bytes.byteLength === 0 || bytes.byteLength > MAX_TRACK_BYTES) {
        return new QuestBgmDownloadResult(response.status);
      }
      return response;
    } finally {
      this.cancelDownload();
    }
  }

  cancelDownload(): void {
    const request: QuestBgmDownload | undefined = this.request;
    this.request = undefined;
    try { request?.cancel(); } catch { /* 原生错误可能含请求地址。 */ }
  }

  attachBytes(bytes: ArrayBuffer): void { this.bytes = new Uint8Array(bytes); }

  releaseBytes(): void { this.bytes = undefined; }

  dataSource(): media.AVDataSrcDescriptor {
    return {
      fileSize: this.bytes?.byteLength ?? 0,
      callback: (buffer: ArrayBuffer, length: number, position?: number) => this.read(buffer, length, position)
    };
  }

  private read(buffer: ArrayBuffer, length: number, position?: number): number {
    const input: Uint8Array | undefined = this.bytes;
    const offset: number = position ?? 0;
    if (input === undefined || !Number.isSafeInteger(offset) || offset < 0 ||
      !Number.isSafeInteger(length) || length < 0) {
      return -2;
    }
    if (offset >= input.byteLength) { return -1; }
    const count: number = Math.min(length, buffer.byteLength, input.byteLength - offset);
    new Uint8Array(buffer).set(input.subarray(offset, offset + count));
    return count;
  }
}
