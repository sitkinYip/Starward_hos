import { StarwardMaterial } from '../core/StarwardMaterial';

const BLUR_RADIUS: number = 9;

@ObservedV2
export class StarwardModalBackdropState {
  @Trace visible: boolean = false;
  @Trace priorityVisible: boolean = false;
  @Trace mediaVisible: boolean = false;
  private readonly media: Set<Object> = new Set();
  private readonly owners: Map<Object, boolean> = new Map();

  setMedia(owner: Object, visible: boolean): void {
    if (visible) { this.media.add(owner); } else { this.media.delete(owner); }
    this.mediaVisible = this.media.size > 0;
  }

  show(owner: Object, lowerPriority: boolean = false): void {
    this.owners.set(owner, lowerPriority);
    this.syncVisibility();
  }

  hide(owner: Object): void {
    this.owners.delete(owner);
    this.syncVisibility();
  }

  private syncVisibility(): void {
    this.visible = this.owners.size > 0;
    this.priorityVisible = Array.from(this.owners.values()).includes(false);
  }
}

/** Shades and blurs the live page across the system and cutout safe areas. */
@ComponentV2
export struct StarwardGlassBackdrop {
  @Param nodeId: string = '';
  @Param dismissible: boolean = false;
  @Param tint: ResourceColor = $r('app.color.modal_mask');
  @Param blurStrength: number = BLUR_RADIUS;
  @Param opaqueFallback: ResourceColor | undefined = undefined;
  @Event dismiss: () => void = () => {};
  private blurRadius: number = 0;

  aboutToAppear(): void {
    this.blurRadius = StarwardMaterial.backgroundBlurAllowed() ? this.blurStrength : 0;
  }

  build() {
    Column() {}.id(this.nodeId).width('100%').height('100%')
      .backdropBlur(this.blurRadius, undefined, { disableSystemAdaptation: false })
      .backgroundColor(this.blurRadius > 0 ? this.tint : (this.opaqueFallback ?? this.tint))
      .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
        [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
      .hitTestBehavior(this.dismissible ? HitTestMode.Default : HitTestMode.None)
      .accessibilityLevel('no')
      .onClick(() => { if (this.dismissible) { this.dismiss(); } })
  }
}
