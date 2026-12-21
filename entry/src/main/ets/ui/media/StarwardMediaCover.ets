import { curves, UIUtils } from '@kit.ArkUI';
import { StarwardMaterial } from '../core/StarwardMaterial';
import { StarwardImageForeground } from './StarwardImageViewer';
import { StarwardImageViewerState } from './StarwardImageViewerState';
import { StarwardVideoViewer, StarwardVideoViewerState } from './StarwardVideoViewer';
import { STARWARD_PAGE_TRANSITION_MS } from '../core/StarwardMotion';

// 模态只承载透明窗口。共享图上下树时，背板已挂载且始终直接采样底页。
@ComponentV2
export struct StarwardMediaCover {
  @Require @Param model: StarwardImageViewerState | StarwardVideoViewerState;
  @Param acceptsPresentation: boolean = true;
  @Param active: boolean = true;
  @Param reducedMotion: boolean = true;
  @Param muted: boolean = false;
  @Local private presented: boolean = false;
  @Local private expanded: boolean = false;
  @Local private blurAllowed: boolean = false;
  private mounted: boolean = false;
  private revision: number = 0;

  aboutToAppear(): void {
    this.mounted = true;
    this.syncCover();
  }

  aboutToDisappear(): void { this.mounted = false; this.revision++; }

  private animate(show: boolean): void {
    const revision = this.revision;
    const session = this.model.sessionId;
    const image = this.model instanceof StarwardImageViewerState ? this.model : undefined;
    const finish = image?.beginTransition();
    // 提交两端的配对标识后，再在同一动画内改变背板属性和前景节点。
    Promise.resolve().then(() => {
      if (!this.mounted || revision !== this.revision || session !== this.model.sessionId) {
        finish?.();
        return;
      }
      this.getUIContext().animateTo({
        duration: STARWARD_PAGE_TRANSITION_MS,
        curve: image !== undefined ? curves.springMotion(0.4, 0.92) : Curve.EaseOut,
        onFinish: () => {
          finish?.();
          if (!show && this.mounted && revision === this.revision && session === this.model.sessionId) {
            this.presented = false;
          }
        }
      }, () => UIUtils.applySync(() => { this.expanded = show; }));
    });
  }

  @Computed
  private get requested(): boolean { return this.acceptsPresentation && this.model.visible; }

  @Monitor('requested')
  private syncCover(): void {
    this.revision++;
    if (this.requested) {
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
      onDisappear: () => this.model.disappeared(session)
    };
  }

  @Builder
  private viewer() {
    Stack() {
      // 两个属性直接读本层状态，避免子组件参数延迟提交而错过 animateTo。
      Column() {}.width('100%').height('100%')
        .backdropBlur(this.expanded && this.blurAllowed ? 22 : 0, undefined, { disableSystemAdaptation: false })
        .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      Column() {}.width('100%').height('100%')
        .backgroundColor(this.blurAllowed ? $r('app.color.media_backdrop') : $r('app.color.media_backdrop_fallback'))
        .opacity(this.expanded ? 1 : 0).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      if (this.expanded) {
        if (this.model instanceof StarwardImageViewerState) {
          StarwardImageForeground({ model: this.model, reducedMotion: this.reducedMotion, active: this.active })
        } else {
          StarwardVideoViewer({ model: this.model, sessionId: this.model.sessionId, muted: this.muted,
            reducedMotion: this.reducedMotion, motionEnabled: this.active && !this.reducedMotion && this.model.visible })
        }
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
