import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppEnvironment } from '../../platform/AppEnvironment';
import { imageCoverCurve, IMAGE_CLOSE_MS } from './StarwardImageOrigins';
import { UIUtils } from '@kit.ArkUI';
import { StarwardMaterial } from '../core/StarwardMaterial';
import { StarwardModalBackdropState } from '../primitives/StarwardGlassBackdrop';
import { StarwardImageForeground } from './StarwardImageViewer';
import { StarwardImageViewerState } from './StarwardImageViewerState';
import { StarwardVideoViewer, StarwardVideoViewerState } from './StarwardVideoViewer';
import { STARWARD_PAGE_TRANSITION_MS } from '../core/StarwardMotion';

// 模态只承载透明窗口。共享图上下树时，背板已挂载且始终直接采样底页。
@ComponentV2
export struct StarwardMediaCover {
  @Consumer('starwardModalBackdrop') private backdrop: StarwardModalBackdropState = new StarwardModalBackdropState();
  @Param insideHomeLetter: boolean = false;
  private readonly mediaOwner: Object = new Object();
  @Require @Param model: StarwardImageViewerState | StarwardVideoViewerState;
  @Param acceptsPresentation: boolean = true;
  @Param active: boolean = true;
  @Param reducedMotion: boolean = true;
  @Param muted: boolean = false;
  @Local private presented: boolean = false;
  @Local private expanded: boolean = false;
  @Provider('mediaBlurAllowed') private blurAllowed: boolean = false;
  private closingAt: number = 0;
  private mounted: boolean = false;
  private revision: number = 0;

  aboutToAppear(): void {
    this.mounted = true;
    this.syncCover();
  }

  aboutToDisappear(): void {
    this.backdrop.setMedia(this.mediaOwner, false);
    this.mounted = false;
    this.revision++;
    if (this.presented && this.model instanceof StarwardImageViewerState) { this.model.endSharing(); }
  }

  private traceClose(phase: string): void {
    if (this.closingAt > 0 && AppEnvironment.probeTls && AppEnvironment.endpoint.length > 0) {
      hilog.info(0x0000, 'StarwardImageClose', '%{public}s %{public}d ms', phase, Date.now() - this.closingAt);
    }
  }

  private animate(show: boolean): void {
    const revision = this.revision;
    const session = this.model.sessionId;
    const image = this.model instanceof StarwardImageViewerState ? this.model : undefined;
    if (!show && image !== undefined) { this.closingAt = Date.now(); }
    let finish: (() => void) | undefined = undefined;
    if (image !== undefined) {
      try {
        UIUtils.applySync(() => { finish = image.beginTransition(); });
      } catch {
        image.endSharing();
      }
    }
    if (!show) { this.traceClose('start'); }
    this.getUIContext().animateTo({
      duration: image === undefined ? STARWARD_PAGE_TRANSITION_MS : (show ? 300 : IMAGE_CLOSE_MS),
      curve: image === undefined ? Curve.EaseOut : imageCoverCurve(show),
      onFinish: () => {
        if (!this.mounted || revision !== this.revision || session !== this.model.sessionId) { return; }
        if (show) {
          finish?.();
        } else {
          this.traceClose('finish');
          UIUtils.applySync(() => {
            image?.endSharing();
            this.presented = false;
          });
        }
      }
    }, () => UIUtils.applySync(() => {
      this.expanded = show;
      if (!show) { image?.land(); }
    }));
  }

  @Computed
  private get requested(): boolean { return this.acceptsPresentation && this.model.visible; }

  @Monitor('active')
  private refreshMaterial(): void {
    if (this.active && this.presented) { this.blurAllowed = StarwardMaterial.backgroundBlurAllowed(); }
  }

  @Monitor('requested')
  private syncCover(): void {
    this.revision++;
    if (this.requested) {
      if (!this.insideHomeLetter) { this.backdrop.setMedia(this.mediaOwner, true); }
      this.closingAt = 0;
      this.blurAllowed = StarwardMaterial.backgroundBlurAllowed();
      this.expanded = this.reducedMotion || !this.active;
      this.presented = true;
    } else if (this.expanded && this.active && this.acceptsPresentation && !this.reducedMotion &&
      this.model.closing && (!(this.model instanceof StarwardImageViewerState) || this.model.images.length > 0)) {
      this.animate(false);
    } else {
      this.expanded = false;
      this.presented = false;
    }
  }

  private options(): ContentCoverOptions {
    const session = this.model.sessionId;
    return {
      backgroundColor: Color.Transparent,
      enableSafeArea: false,
      modalTransition: ModalTransition.NONE,
      onWillDismiss: () => {
        if (this.model instanceof StarwardVideoViewerState && this.model.exitFullscreen(session)) { return; }
        this.model.close(session);
      },
      onDisappear: () => {
        if (!this.requested) { this.backdrop.setMedia(this.mediaOwner, false); }
        this.model.disappeared(session);
        this.traceClose('disappeared');
      }
    };
  }

  @Builder
  private viewer() {
    Stack() {
      // 先在独立层模糊图片，再淡出合成结果。直接淡出 blur 节点会让底页文字一直模糊到末段。
      if (this.blurAllowed && this.model instanceof StarwardImageViewerState &&
        this.model.images[this.model.index]?.value !== undefined) {
        Stack() {
          Image(this.model.images[this.model.index].value!.pixels)
            .width('100%').height('100%').objectFit(ImageFit.Cover).blur(130).draggable(false)
        }.width('100%').height('100%').renderGroup(true)
          .opacity(this.expanded ? 0.62 : 0)
          .transition(TransitionEffect.IDENTITY).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      }
      Column() {}.width('100%').height('100%')
        .backdropBlur(this.expanded && this.blurAllowed ? 22 : 0, undefined, { disableSystemAdaptation: false })
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      Column() {}.width('100%').height('100%')
        .backgroundColor(this.blurAllowed ? $r('app.color.media_backdrop') : $r('app.color.media_backdrop_fallback'))
        .opacity(this.expanded ? 1 : 0).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      if (this.model instanceof StarwardImageViewerState) {
        if (this.expanded || this.model.transitionId(this.model.index).length > 0) {
          StarwardImageForeground({ model: this.model, reducedMotion: this.reducedMotion, active: this.active,
            expanded: this.expanded })
        }
      } else if (this.expanded) {
        StarwardVideoViewer({ model: this.model, sessionId: this.model.sessionId, muted: this.muted,
          reducedMotion: this.reducedMotion, motionEnabled: this.active && !this.reducedMotion && this.model.visible })
      }
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
      .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
        [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
      .onAppear(() => {
        if (this.presented && !this.expanded && this.model.visible) { this.animate(true); }
      })
  }

  build() {
    Column() {}.width(0).height(0).bindContentCover(this.presented, this.viewer(), this.options())
  }
}
