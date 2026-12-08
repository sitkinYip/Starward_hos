import { window } from '@kit.ArkUI';
import { MinigameContext } from '../business/MinigameProtocol';
import { MinigameGameMessage } from '../jsapi/MinigameJsapiHandshake';
import { AppTheme, StarwardResolvedTheme } from '../platform/window/AppTheme';
import { ArkWebMinigameBridge } from '../platform/routing/ArkWebMinigameBridge';
import { VideoFullscreenOrientation } from '../platform/media/VideoFullscreenOrientation';
import { StarwardGlassBackdrop, StarwardModalBackdropState } from '../ui/primitives/StarwardGlassBackdrop';
import { STARWARD_GLASS_DIALOG_FADE, StarwardGlassDialog } from '../ui/primitives/StarwardGlassDialog';
import { StarwardMaterial } from '../ui/core/StarwardMaterial';
import { StarwardMinigameAction } from './gameplay/ui/StarwardMinigameDock';
import { STARWARD_RADIUS_PANEL } from '../ui/core/StarwardRadii';
import { StarwardStarRingEmblem } from '../ui/primitives/StarwardStarRingEmblem';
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
  @Env(ReadonlyEnvKey.WINDOW_SIZE) private windowSize: window.SizeInVP;
  @Env(ReadonlyEnvKey.WINDOW_AVOID_AREA) private avoidArea: window.UIEnvWindowAvoidAreaInfoVP;
  @Provider('starwardModalBackdrop') private confirmationBackdrop: StarwardModalBackdropState =
    new StarwardModalBackdropState();
  // 全屏退场期间保留挂载时的会话引用，销毁只清理该回合。
  @Require @Param @Once session: GameplayMinigameSession;
  @Param viewportWidth: number = 0;
  @Param reducedMotion: boolean = true;
  @Param muted: boolean = false;
  @Param playbackReady: () => Promise<boolean> = () => Promise.resolve(true);
  @Local private theme: StarwardResolvedTheme = AppTheme.resolved;
  private readonly orientationOwner: Object = new Object();
  private readonly allowsBlur: boolean = StarwardMaterial.backgroundBlurAllowed();

  aboutToAppear(): void {
    void VideoFullscreenOrientation.beginMinigame(this.orientationOwner, this.session.config.orientation, this.reducedMotion);
  }

  aboutToDisappear(): void {
    VideoFullscreenOrientation.end(this.orientationOwner);
    this.session.close();
  }

  @Computed
  get context(): MinigameContext {
    const statusBar = this.avoidArea.statusBar;
    const cutout = this.avoidArea.cutout;
    const navigation = this.avoidArea.navigationIndicator;
    return {
      theme: this.theme.mode, muted: this.muted, reducedMotion: this.reducedMotion,
      safeArea: {
        top: Math.max(statusBar.topRect.height, cutout.topRect.height, navigation.topRect.height),
        right: Math.max(statusBar.rightRect.width, cutout.rightRect.width, navigation.rightRect.width),
        bottom: Math.max(statusBar.bottomRect.height, cutout.bottomRect.height, navigation.bottomRect.height),
        left: Math.max(statusBar.leftRect.width, cutout.leftRect.width, navigation.leftRect.width)
      }
    };
  }

  private confirmationWidth(): number {
    const width = this.windowSize.width > 0 ? this.windowSize.width : this.viewportWidth;
    return Math.min(380, Math.max(0, width - this.context.safeArea.left - this.context.safeArea.right - 24));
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
          StarwardMinigameAction({ label: '重新加载', primary: true, reducedMotion: this.reducedMotion,
            action: () => this.session.retryLoad() })
          StarwardMinigameAction({ label: '退出', reducedMotion: this.reducedMotion, action: () => this.session.close() })
        }
      }
    }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor($r('app.color.canvas'))
      .padding({ left: this.context.safeArea.left + 16, right: this.context.safeArea.right + 16,
        top: this.context.safeArea.top, bottom: this.context.safeArea.bottom })
  }

  @Builder
  private confirmation() {
    Column({ space: 16 }) {
      Text('确认退出本次挑战？').fontSize(20).fontWeight(600).fontColor($r('app.color.strong'))
      Text('本轮挑战进度将不会保留。').fontSize(14).fontColor($r('app.color.muted'))
      Row({ space: 8 }) {
        StarwardMinigameAction({ label: '继续挑战', primary: true, compact: true, reducedMotion: this.reducedMotion,
          action: () => { this.session.requestExit(); } })
        StarwardMinigameAction({ label: '确认退出', compact: true, reducedMotion: this.reducedMotion,
          action: () => this.session.close() })
      }
    }.width('100%').padding(20).borderRadius(STARWARD_RADIUS_PANEL)
      .border({ width: 1, color: $r('app.color.border_strong'), radius: STARWARD_RADIUS_PANEL })
      .backgroundColor(this.allowsBlur ? $r('app.color.glass_floating') : $r('app.color.raised'))
      .backgroundBlurStyle(this.allowsBlur ? BlurStyle.COMPONENT_THIN : BlurStyle.NONE)
  }

  build() {
    Stack({ alignContent: Alignment.TopEnd }) {
      if (this.session.status !== 'failed') {
        MinigameWebSurface({ session: this.session, context: this.context, playbackReady: this.playbackReady })
      }
      if (this.session.status !== 'ready') { this.status() }
      if (!(this.session.status === 'ready' && this.session.customExit)) {
        Button('退出', { type: ButtonType.Capsule }).id('minigame-exit')
          .fontSize(14).fontColor($r('app.color.strong')).height(44).padding({ left: 16, right: 16 })
          .backgroundColor(this.allowsBlur ? $r('app.color.glass_floating') : $r('app.color.raised'))
          .backgroundBlurStyle(this.allowsBlur ? BlurStyle.COMPONENT_THIN : BlurStyle.NONE)
          .margin({ top: this.context.safeArea.top + 12, right: this.context.safeArea.right + 12 }).zIndex(2)
          .accessibilityText('退出小游戏').onClick(() => { this.session.requestExit(); })
      }
      if (this.confirmationBackdrop.visible) {
        StarwardGlassBackdrop({ nodeId: 'minigame-confirmation-backdrop' }).zIndex(3)
          .transition(TransitionEffect.OPACITY.animation({
            duration: this.reducedMotion ? 0 : STARWARD_GLASS_DIALOG_FADE, curve: Curve.Ease
          }))
      }
      StarwardGlassDialog({ visible: this.session.confirming, reducedMotion: this.reducedMotion,
        panelWidth: this.confirmationWidth(),
        content: (): void => { this.confirmation() },
        back: () => { if (this.session.confirming) { this.session.requestExit(); } },
        failed: () => { if (this.session.confirming) { this.session.requestExit(); } } })
    }.id('minigame-host').width('100%').height('100%').backgroundColor($r('app.color.canvas'))
      .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
        [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
  }
}
