import { MinigameContext, MinigameGameMessage } from '../business/MinigameProtocol';
import { AppTheme, StarwardResolvedTheme } from '../platform/AppTheme';
import { ArkWebMinigameBridge } from '../platform/ArkWebMinigameBridge';
import { VideoFullscreenOrientation } from '../platform/VideoFullscreenOrientation';
import { StarwardGlassDialog } from '../ui/StarwardGlassDialog';
import { StarwardMaterial } from '../ui/StarwardMaterial';
import { StarwardMinigameAction } from '../ui/StarwardMinigameDock';
import { STARWARD_RADIUS_PANEL } from '../ui/StarwardRadii';
import { StarwardStarRingEmblem } from '../ui/StarwardStarRingEmblem';
import { GameplayMinigameSession } from './GameplayMinigameSession';

@ComponentV2
struct MinigameWebSurface {
  @Require @Param session: GameplayMinigameSession;
  @Require @Param context: MinigameContext;
  @Param playbackReady: () => Promise<boolean> = () => Promise.resolve(true);
  @Local private bridge: ArkWebMinigameBridge | null = null;

  aboutToAppear(): void {
    try {
      ArkWebMinigameBridge.configureSecurity();
      const bridge = new ArkWebMinigameBridge(this.session.config.entryUrl,
        (id: string) => this.session.initialMessage(id, this.context),
        (message: MinigameGameMessage) => {
          this.session.receive(message);
          if (message.type === 'game:ready') { this.session.updateContext(this.context); }
        }, () => this.session.fail());
      this.bridge = bridge;
      this.session.attach((message: string) => bridge.send(message), () => bridge.close());
    } catch {
      this.session.fail();
    }
  }

  aboutToDisappear(): void { this.bridge?.close(); }

  @Monitor('context')
  private contextChanged(): void { this.session.updateContext(this.context); }

  private async load(bridge: ArkWebMinigameBridge): Promise<void> {
    const playbackReady: Promise<boolean> = this.playbackReady();
    const ready = await playbackReady;
    if (this.session.cancellation.cancelled || this.bridge !== bridge) { return; }
    if (ready) { bridge.load(); } else { bridge.fail(); }
  }

  private interceptResource(event: OnInterceptRequestEvent): WebResourceResponse {
    // 官方回调约定以 null 通知 ArkWeb 按原请求继续加载。
    return this.bridge?.resource(event.request) as WebResourceResponse;
  }

  build() {
    if (this.bridge !== null) {
      Web({ src: '', controller: this.bridge.controller, incognitoMode: true, renderMode: RenderMode.SYNC_RENDER })
        .width('100%').height('100%')
        .backgroundColor($r('app.color.canvas'))
        .javaScriptAccess(true).domStorageAccess(true)
        .fileAccess(false).geolocationAccess(false).zoomAccess(false).mediaPlayGestureAccess(false)
        .mixedMode(MixedMode.None).multiWindowAccess(false).allowWindowOpenMethod(false)
        .onPermissionRequest((event: OnPermissionRequestEvent) => event.request.deny())
        .onScreenCaptureRequest((event: OnScreenCaptureRequestEvent) => event.handler.deny())
        .onShowFileSelector((event: OnShowFileSelectorEvent) => {
          event.result.handleFileList([]);
          return true;
        })
        .onControllerAttached(() => { if (this.bridge !== null) { void this.load(this.bridge); } })
        .onLoadIntercept((event: OnLoadInterceptEvent) =>
          this.bridge?.intercept(event.data.getRequestUrl(), event.data.isMainFrame()) ?? true)
        .onOverrideUrlLoading((request: WebResourceRequest) =>
          this.bridge?.intercept(request.getRequestUrl(), request.isMainFrame()) ?? true)
        .onInterceptRequest((event: OnInterceptRequestEvent) => this.interceptResource(event))
        .onPageBegin((event: OnPageBeginEvent) => this.bridge?.pageBegin(event.url))
        .onNavigationEntryCommitted((event: LoadCommittedDetails) => this.bridge?.navigationCommitted(event))
        .onPageEnd((event: OnPageEndEvent) => this.bridge?.pageEnd(event.url))
        .onSslErrorEvent((event: SslErrorEvent) => {
          event.handler.handleCancel();
          if (event.isMainFrame) { this.bridge?.fail(); }
        })
        .onErrorReceive((event: OnErrorReceiveEvent) => {
          if (event.request.isMainFrame()) { this.bridge?.fail(); }
        })
        .onHttpErrorReceive((event: OnHttpErrorReceiveEvent) => {
          if (event.request.isMainFrame()) { this.bridge?.fail(); }
        })
        .onRenderExited(() => this.bridge?.fail())
        .enabled(this.session.status === 'ready' && !this.session.confirming)
        .accessibilityLevel(this.session.status === 'ready' && !this.session.confirming ? 'auto' : 'no-hide-descendants')
    }
  }
}

@ComponentV2
export struct MiniGameHostOverlay {
  @Require @Param session: GameplayMinigameSession;
  @Param topInset: number = 0;
  @Param bottomInset: number = 0;
  @Param leftInset: number = 0;
  @Param rightInset: number = 0;
  @Param viewportWidth: number = 0;
  @Param reducedMotion: boolean = true;
  @Param muted: boolean = false;
  @Param playbackReady: () => Promise<boolean> = () => Promise.resolve(true);
  @Local private theme: StarwardResolvedTheme = AppTheme.resolved;
  private readonly orientationOwner: Object = new Object();
  private readonly allowsBlur: boolean = StarwardMaterial.backgroundBlurAllowed();

  aboutToAppear(): void { VideoFullscreenOrientation.beginMinigame(this.orientationOwner, this.session.config.orientation); }

  aboutToDisappear(): void {
    this.session.close();
    VideoFullscreenOrientation.end(this.orientationOwner);
  }

  private context(): MinigameContext {
    return { theme: this.theme.mode, muted: this.muted, reducedMotion: this.reducedMotion,
      safeArea: { top: this.topInset, right: this.rightInset, bottom: this.bottomInset, left: this.leftInset } };
  }

  @Builder
  private status() {
    Column({ space: 16 }) {
      if (this.session.status === 'loading') {
        StarwardStarRingEmblem({ diameter: 96, motionEnabled: !this.reducedMotion, slowOrbit: true })
        Text('正在载入挑战…').fontSize(16).fontColor($r('app.color.strong'))
          .accessibilityDescription('小游戏加载中')
      } else {
        Text('挑战加载失败，请重新加载。').fontSize(16).fontColor($r('app.color.strong'))
        Row({ space: 12 }) {
          StarwardMinigameAction({ label: '重新加载', primary: true, action: () => this.session.retryLoad() })
          StarwardMinigameAction({ label: '退出', action: () => this.session.close() })
        }
      }
    }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor($r('app.color.canvas'))
      .padding({ left: this.leftInset + 16, right: this.rightInset + 16, top: this.topInset, bottom: this.bottomInset })
  }

  @Builder
  private confirmation() {
    Column({ space: 16 }) {
      Text('确认退出本次挑战？').fontSize(20).fontWeight(600).fontColor($r('app.color.strong'))
      Text('本轮挑战进度将不会保留。').fontSize(14).fontColor($r('app.color.muted'))
      Row({ space: 8 }) {
        StarwardMinigameAction({ label: '继续挑战', primary: true, compact: true,
          action: () => { this.session.requestExit(); } })
        StarwardMinigameAction({ label: '确认退出', compact: true, action: () => this.session.close() })
      }
    }.width('100%').padding(20).borderRadius(STARWARD_RADIUS_PANEL)
      .border({ width: 1, color: $r('app.color.border_strong'), radius: STARWARD_RADIUS_PANEL })
      .backgroundColor(this.allowsBlur ? $r('app.color.glass_floating') : $r('app.color.raised'))
      .backgroundBlurStyle(this.allowsBlur ? BlurStyle.COMPONENT_THIN : BlurStyle.NONE)
  }

  build() {
    Stack({ alignContent: Alignment.TopEnd }) {
      if (this.session.status !== 'failed') {
        MinigameWebSurface({ session: this.session, context: this.context(), playbackReady: this.playbackReady })
      }
      if (this.session.status !== 'ready') { this.status() }
      Button('退出', { type: ButtonType.Capsule }).id('minigame-exit')
        .fontSize(14).fontColor($r('app.color.strong')).height(44).padding({ left: 16, right: 16 })
        .backgroundColor(this.allowsBlur ? $r('app.color.glass_floating') : $r('app.color.raised'))
        .backgroundBlurStyle(this.allowsBlur ? BlurStyle.COMPONENT_THIN : BlurStyle.NONE)
        .margin({ top: this.topInset + 12, right: this.rightInset + 12 }).zIndex(2)
        .accessibilityText('退出小游戏').onClick(() => { this.session.requestExit(); })
      StarwardGlassDialog({ visible: this.session.confirming, reducedMotion: this.reducedMotion,
        panelWidth: Math.min(380, Math.max(0, this.viewportWidth - this.leftInset - this.rightInset - 24)),
        content: (): void => { this.confirmation() },
        back: () => { if (this.session.confirming) { this.session.requestExit(); } },
        failed: () => { if (this.session.confirming) { this.session.requestExit(); } } })
    }.id('minigame-host').width('100%').height('100%').backgroundColor($r('app.color.canvas'))
      .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
        [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
  }
}
