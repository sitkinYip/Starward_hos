import { starwardShadow, StarwardTopEdgeHighlight } from '../core/StarwardLighting';
import { STARWARD_RADIUS_PANEL } from '../core/StarwardRadii';

export type StarwardGlassTone = 'default' | 'active' | 'reward' | 'locked' | 'danger';

export interface StarwardGlassEdge {
  border: ResourceColor;
  highlight: ResourceColor;
  glow: ResourceColor;
}

@ComponentV2
export struct StarwardGlassCard {
  @Param tone: StarwardGlassTone = 'default';
  @Param radius: number = STARWARD_RADIUS_PANEL;
  @Param strongBorder: boolean = false;
  @Param clipContent: boolean = true;
  @Param edge: StarwardGlassEdge | null = null;
  @BuilderParam content: () => void;

  private edgeColor(): ResourceColor {
    if (this.edge !== null) { return this.edge.border; }
    switch (this.tone) {
      case 'active': return $r('app.color.accent_border');
      case 'locked': return $r('app.color.glass_card_locked_edge');
      case 'reward': return $r('app.color.reward_border');
      case 'danger': return $r('app.color.danger_border');
      default: return this.strongBorder ? $r('app.color.border_strong') : $r('app.color.border');
    }
  }

  private topColor(): ResourceColor {
    switch (this.tone) {
      case 'active': return $r('app.color.glass_card_active_top');
      case 'locked': return $r('app.color.glass_card_locked_top');
      case 'danger': return $r('app.color.danger_surface');
      default: return $r('app.color.glass_card_top');
    }
  }

  private outerGlow(): ShadowOptions | undefined {
    if (this.edge !== null) {
      return starwardShadow(this.getUIContext(), { radiusVp: 16, color: this.edge.glow });
    }
    if (this.tone === 'active') {
      return starwardShadow(this.getUIContext(), { radiusVp: 18, color: $r('app.color.glow_accent_soft') });
    }
    if (this.tone === 'reward') {
      return starwardShadow(this.getUIContext(), { radiusVp: 18, color: $r('app.color.reward_glow') });
    }
    return undefined;
  }

  @Builder
  private glassEdge() {
    StarwardTopEdgeHighlight({ radius: this.radius,
      color: this.edge?.highlight ??
        (this.tone === 'reward' ? $r('app.color.reward_highlight') : $r('app.color.glass_highlight')) })
  }

  build() {
    Column() {
      // 只裁内容，两个阴影各自留在外侧。
      Column() {
        Column() {
          this.content()
        }.width('100%').border({ width: 1, radius: this.radius, color: this.edgeColor() })
          .linearGradient({ direction: GradientDirection.Bottom, colors: [
            [this.topColor(), 0],
            [this.tone === 'active' ? $r('app.color.glass_card_active_bottom') :
              this.tone === 'locked' ? $r('app.color.glass_card_locked_bottom') : $r('app.color.glass_card_bottom'), 1]
          ] })
          .overlay(this.glassEdge(), { align: Alignment.Top }).clip(this.clipContent)
      }.width('100%').borderRadius(this.radius)
        .shadow(this.tone === 'locked' ? undefined : starwardShadow(this.getUIContext(),
          { radiusVp: 14, offsetYVp: 6, color: $r('app.color.shadow') }))
    }.width('100%').borderRadius(this.radius).shadow(this.outerGlow())
  }
}
