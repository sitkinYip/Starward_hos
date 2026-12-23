import { hilog } from '@kit.PerformanceAnalysisKit';
import { ReadCancellation } from '../business/ReadCancellation';
import { GameFailure, isPlayerSessionFailure } from '../business/Models';
import { HttpTransport, TransportRequest, TransportResponse } from '../platform/network/HttpTransport';
import { decodeApiFailure } from './DtoDecoder';
import { HOME_LETTER_TEMPLATES } from './HomeLetterDecoder';
import { PushBindingClient } from './PushBindingClient';
import { SessionCredentialManager } from './SessionCredentialManager';

export class AuthenticatedHttpClient {
  private readonly baseUrl: string;
  private readonly transport: HttpTransport;
  private readonly probeBoundary: boolean;
  private readonly session: SessionCredentialManager;
  private readonly logout: () => Promise<void>;
  private sessionLoss: (failure: GameFailure) => void = () => {};

  constructor(baseUrl: string, transport: HttpTransport, probeBoundary: boolean, session: SessionCredentialManager,
    logout: () => Promise<void>) {
    const normalized: string = baseUrl.replace(/\/+$/, '');
    if (!/^https:\/\/[^\s/?#@]+(?::\d+)?$/.test(normalized)) {
      throw new GameFailure('CONFIG_ERROR', '请配置隔离环境的 HTTPS 服务地址。');
    }
    this.baseUrl = normalized;
    this.transport = transport;
    this.probeBoundary = probeBoundary;
    this.session = session;
    this.logout = logout;
  }

  createRequest(path: string, method: string, token: string = this.session.token): TransportRequest {
    const request: TransportRequest = new TransportRequest();
    request.url = this.baseUrl + path;
    request.method = method;
    if (method === 'GET' && (path === '/api/questions/v1/home' || path.startsWith('/api/questions/v1/home-letters/'))) {
      request.headers['X-Home-Letter-Templates'] = HOME_LETTER_TEMPLATES;
      request.headers['X-Home-Letter-Capabilities'] = 'global,audio,direct';
    }
    if (path.startsWith('/api/questions/v1/invitations/')) { request.headers['Cache-Control'] = 'no-store'; }
    // 原始 token 交给传输层写入 Authorization。
    request.token = token;
    return request;
  }

  async send(request: TransportRequest, generation: number): Promise<TransportResponse> {
    this.session.assertCurrent(generation);
    const response: TransportResponse = await this.transport.send(request);
    if (this.probeBoundary && request.method === 'POST' && request.url.endsWith('/start')) {
      hilog.info(0x0000, 'StarwardGameBoundary', 'operation=start received=%{public}d sessionCurrent=%{public}s',
        response.status, (generation === this.session.generation).toString());
    } else if (this.probeBoundary && request.method === 'POST' && request.url.endsWith('/answers')) {
      hilog.info(0x0000, 'StarwardGameBoundary', 'operation=answer received=%{public}d sessionCurrent=%{public}s',
        response.status, (generation === this.session.generation).toString());
    }
    this.session.assertCurrent(generation);
    return response;
  }

  observeSessionLoss(listener: (failure: GameFailure) => void): void { this.sessionLoss = listener; }

  checkResponse(response: TransportResponse, clearUnauthorized: boolean = true): void {
    const failed: boolean = response.status < 200 || response.status >= 300;
    if (!failed) { return; }
    const failure: GameFailure = decodeApiFailure(response.body, response.status);
    if (clearUnauthorized && this.session.playerId.length > 0 && isPlayerSessionFailure(failure)) {
      this.sessionLoss(failure);
    }
    if (response.status === 401 && clearUnauthorized) {
      // 先使内存会话失效；显式退出仍等待凭据删除。
      void this.logout().catch(() => {});
    }
    throw failure;
  }

  async request(path: string, method: string, body: string, generation: number, cancellation?: ReadCancellation,
    token: string = this.session.token, clearUnauthorized: boolean = true): Promise<string> {
    const request: TransportRequest = this.createRequest(path, method, token);
    request.body = body;
    request.cancellation = cancellation;
    // 保留注入的传输层配置与原生请求的超时、取消语义。
    const response: TransportResponse = await this.send(request, generation);
    this.session.assertCurrent(generation);
    if (cancellation?.cancelled) { throw new GameFailure('CANCELLED', '场次读取已取消。'); }
    this.checkResponse(response, clearUnauthorized);
    return response.body;
  }

  pushBinding(): PushBindingClient { return new PushBindingClient(this.baseUrl, this.transport, this.session.token); }
}
