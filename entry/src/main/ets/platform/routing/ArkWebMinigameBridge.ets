import { webview } from '@kit.ArkWeb';
import { encodeConnectMessage, isAllowedMinigameSubresourceOrNavigation, isAllowedMinigameUrl, MINIGAME_REFERER_ORIGIN,
  parseMinigameOrigin } from '../../business/MinigameProtocol';
import { MinigameGameMessage, parseGameMessage } from '../../jsapi/MinigameJsapiHandshake';
import { createRequestIdentity } from '../network/RequestIdentity';

interface ArkWebTrustedOrigin {
  scheme: string;
  host: string;
  port: number;
}

/** 每个 ArkWeb 实例只绑定一个验证过的主文档和一组端口。 */
export class ArkWebMinigameBridge {
  private static securityConfigured: boolean = false;
  readonly controller: webview.WebviewController = new webview.WebviewController();
  private readonly entryUrl: string;
  private readonly origin: string;
  private readonly allowedOrigins: string[];
  private readonly init: (sessionId: string) => string;
  private readonly receive: (message: MinigameGameMessage) => void;
  private readonly failed: () => void;
  private active: boolean = true;
  private attached: boolean = false;
  private pageStarted: boolean = false;
  private ready: boolean = false;
  private handshake: number = -1;
  private generation: number = 0;
  private port: webview.WebMessagePort | null = null;

  static configureSecurity(): void {
    if (ArkWebMinigameBridge.securityConfigured) { return; }
    ArkWebMinigameBridge.securityConfigured = true;
    // 小游戏是应用内唯一的 ArkWeb 宿主，关闭跨页面驻留和本地文件查看能力；若内核已初始化则保留其余运行时拦截。
    try {
      webview.WebviewController.enableAdvancedSecurityMode({
        disableServiceWorker: true, disablePDFViewer: true, disableNonProxyUDP: true
      });
    } catch {}
  }

  constructor(entryUrl: string, init: (sessionId: string) => string, receive: (message: MinigameGameMessage) => void,
    failed: () => void, allowedOrigins: string[] = []) {
    this.entryUrl = entryUrl;
    this.origin = parseMinigameOrigin(entryUrl);
    this.allowedOrigins = allowedOrigins.slice();
    this.init = init;
    this.receive = receive;
    this.failed = failed;
  }

  load(): void {
    if (!this.active || this.attached) { return; }
    this.attached = true;
    if (!isAllowedMinigameUrl(this.entryUrl, this.allowedOrigins)) { this.fail(); return; }
    try {
      const authority = this.origin.slice('https://'.length).split(':');
      const rule: ArkWebTrustedOrigin = { scheme: 'https', host: authority[0], port: Number(authority[1] ?? '443') };
      this.controller.setUrlTrustList(JSON.stringify({ UrlPermissionList: [rule] }), false, false);
      this.handshake = setTimeout(() => this.fail(), 12000);
      this.controller.loadUrl(this.entryUrl, [{ headerKey: 'Referer', headerValue: MINIGAME_REFERER_ORIGIN }]);
    } catch {
      this.fail();
    }
  }

  intercept(url: string, mainFrame: boolean): boolean {
    if (!this.active) { return true; }
    if (mainFrame && this.initialBlank(url)) { return true; }
    const allowed = isAllowedMinigameSubresourceOrNavigation(url, this.origin, mainFrame, this.entryUrl);
    if (mainFrame && (!allowed || this.port !== null)) {
      this.fail();
      return true;
    }
    return !allowed;
  }

  resource(request: WebResourceRequest): WebResourceResponse | null {
    if (!this.intercept(request.getRequestUrl(), request.isMainFrame())) { return null; }
    const response = new WebResourceResponse();
    response.setResponseCode(403);
    response.setReasonMessage('Forbidden');
    response.setResponseMimeType('text/plain');
    response.setResponseData('');
    response.setResponseIsReady(true);
    return response;
  }

  pageBegin(url: string): void {
    if (!this.active || this.initialBlank(url)) { return; }
    if (url !== this.entryUrl || this.pageStarted) { this.fail(); return; }
    this.pageStarted = true;
  }

  navigationCommitted(event: LoadCommittedDetails): void {
    if (event.isMainFrame && !this.initialBlank(event.url) &&
      (event.url !== this.entryUrl || (this.port !== null && !event.isSameDocument))) { this.fail(); }
  }

  pageEnd(url: string): void {
    if (!this.active || this.initialBlank(url)) { return; }
    if (url !== this.entryUrl || this.port !== null) { this.fail(); return; }
    const sessionId = createRequestIdentity();
    const generation = this.generation;
    let remote: webview.WebMessagePort | null = null;
    try {
      if (this.controller.getUrl() !== this.entryUrl) { this.fail(); return; }
      const ports: webview.WebMessagePort[] = this.controller.createWebMessagePorts();
      this.port = ports[0];
      remote = ports[1];
      this.port.onMessageEvent((message: webview.WebMessage) => {
        if (generation !== this.generation || typeof message !== 'string') { return; }
        const parsed = parseGameMessage(message);
        if (parsed === null || (!this.ready && parsed.capabilities === null && parsed.jsapi === null)) { return; }
        if (!this.ready && parsed.capabilities !== null) {
          this.ready = true;
          clearTimeout(this.handshake);
        }
        this.receive(parsed);
      });
      this.controller.postMessage(encodeConnectMessage(sessionId), [remote], this.origin);
      remote = null;
      this.send(this.init(sessionId));
    } catch {
      if (remote !== null) { this.closePort(remote); }
      this.fail();
    }
  }

  send(message: string): void {
    try { this.port?.postMessageEvent(message); } catch { this.fail(); }
  }

  fail(): void {
    if (!this.active) { return; }
    this.close();
    this.failed();
  }

  close(): void {
    if (!this.active) { return; }
    this.active = false;
    this.generation++;
    clearTimeout(this.handshake);
    if (this.port !== null) { this.closePort(this.port); this.port = null; }
    if (this.attached) {
      // 渲染进程退出后控制器可能已经解绑。
      try { this.controller.stop(); } catch {}
    }
  }

  private initialBlank(url: string): boolean { return !this.pageStarted && (url === '' || url === 'about:blank'); }

  private closePort(port: webview.WebMessagePort): void {
    // 远端已经销毁时，继续释放本地会话。
    try { port.close(); } catch {}
  }
}
