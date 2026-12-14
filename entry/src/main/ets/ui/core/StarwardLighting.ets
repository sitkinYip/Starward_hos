import { STARWARD_RADIUS_PANEL } from './StarwardRadii';

export const STARWARD_BURST_CORE_PATH =
  'M60 6 C64 42 78 56 114 60 C78 64 64 78 60 114 C56 78 42 64 6 60 C42 56 56 42 60 6 Z';
export const STARWARD_BURST_RAY_ANGLES: number[] = [0, 36, 72, 108, 144, 180, 216, 252, 288, 324];

export interface StarwardTextShadowOptions {
  radiusVp: number;
  offsetXVp?: number;
  offsetYVp?: number;
  color?: Color | string | Resource;
}

export interface StarwardShadowOptions extends StarwardTextShadowOptions {
  fill?: boolean;
}

function finiteVp(value: number | undefined): number {
  return value !== undefined && Number.isFinite(value) ? value : 0;
}

// 文本和组件阴影的半径、偏移均以 px 表示，文本阴影没有填充选项。
export function starwardTextShadowPixels(options: StarwardTextShadowOptions,
  vp2px: (vp: number) => number): ShadowOptions {
  return {
    radius: vp2px(Math.max(0, finiteVp(options.radiusVp))),
    offsetX: vp2px(finiteVp(options.offsetXVp)),
    offsetY: vp2px(finiteVp(options.offsetYVp)),
    color: options.color
  };
}

export function starwardTextShadow(uiContext: UIContext, options: StarwardTextShadowOptions): ShadowOptions {
  return starwardTextShadowPixels(options, (vp: number) => uiContext.vp2px(vp));
}

export function starwardShadowPixels(options: StarwardShadowOptions, vp2px: (vp: number) => number): ShadowOptions {
  const shadow: ShadowOptions = starwardTextShadowPixels(options, vp2px);
  shadow.fill = options.fill ?? false;
  return shadow;
}

export function starwardShadow(uiContext: UIContext, options: StarwardShadowOptions): ShadowOptions {
  return starwardShadowPixels(options, (vp: number) => uiContext.vp2px(vp));
}

export function starwardPress(reducedMotion: boolean, enabled: boolean = true): ClickEffect | null {
  return !reducedMotion && enabled ? { level: ClickEffectLevel.LIGHT, scale: 0.965 } : null;
}

export function starwardAccentGradient(): LinearGradientOptions {
  return { direction: GradientDirection.Bottom,
    colors: [[$r('app.color.accent_strong'), 0], [$r('app.color.accent'), 1]] };
}

@ComponentV2
export struct StarwardTopEdgeHighlight {
  @Param radius: number = STARWARD_RADIUS_PANEL;
  @Param color: ResourceColor = $r('app.color.glass_highlight');
  @Param lineWidth: Length = '100%';

  private inset(): number {
    // 取圆角弧在距顶边 1vp 处的水平内缩。
    return this.radius < 1 ? 0 : this.radius - Math.sqrt(2 * this.radius - 1);
  }

  build() {
    Row() {
      Row().width('100%').height(1).linearGradient({ direction: GradientDirection.Right,
        colors: [[Color.Transparent, 0], [this.color, 0.48], [Color.Transparent, 1]] })
    }.width(this.lineWidth).height(2).padding({ top: 1, left: this.inset(), right: this.inset() })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}
