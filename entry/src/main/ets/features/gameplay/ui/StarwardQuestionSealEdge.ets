import { StarwardGlassEdge } from '../../../ui/primitives/StarwardGlassCard';
import { GameplayQuestionEdge, GameplayQuestionSeal } from '../GameplayQuestionProjection';

const FROST_EDGE: StarwardGlassEdge = {
  border: $r('app.color.frost_border'), highlight: $r('app.color.frost_sheen'), glow: $r('app.color.glow_frost')
};
const SEAL_EDGE: StarwardGlassEdge = {
  border: $r('app.color.seal_border'), highlight: $r('app.color.seal_aurora'), glow: $r('app.color.glow_seal')
};
const MINIGAME_EDGE: StarwardGlassEdge = {
  border: $r('app.color.minigame_card_edge'), highlight: $r('app.color.reward_highlight'),
  glow: $r('app.color.minigame_card_outer_glow')
};
const EDGE_HEIGHT: number = 18;
const SEAL_STAR: string = 'M4.5 0 L5.65 3.35 L9 4.5 L5.65 5.65 L4.5 9 L3.35 5.65 L0 4.5 L3.35 3.35 Z';

export function questionGlassEdge(kind: GameplayQuestionEdge | null): StarwardGlassEdge | null {
  if (kind === null) { return null; }
  if (kind === 'minigame-completed') { return MINIGAME_EDGE; }
  return kind === 'cooldown' ? FROST_EDGE : SEAL_EDGE;
}

@ComponentV2
export struct StarwardMinigameCompletionGlow {
  @Local private cardWidth: number = 0;

  build() {
    Stack() {
      if (this.cardWidth > 0) {
        Column().width(44).height(44).position({ x: this.cardWidth * 0.24 - 22, y: -22 })
          .radialGradient({ center: ['50%', '50%'], radius: 22,
            colors: [[$r('app.color.minigame_card_top_glow'), 0], [Color.Transparent, 1]] })
          .scale({ x: this.cardWidth * 0.6 / 22 })
      }
    }.width('100%').height(22).position({ left: 0, top: 0 }).clip(true)
      .onSizeChange((_previous: SizeOptions, size: SizeOptions) => { this.cardWidth = Number(size.width); })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

/** 固定高度的两段边缘装饰，卡片内距给文字和图片留出完整阅读区。 */
@ComponentV2
export struct StarwardQuestionSealEdge {
  @Require @Param kind: GameplayQuestionSeal;
  @Param topEdge: boolean = true;

  @Builder
  private frost() {
    if (this.topEdge) {
      Column().width('100%').height(EDGE_HEIGHT).linearGradient({ direction: GradientDirection.Bottom,
        colors: [[$r('app.color.frost_veil'), 0], [$r('app.color.frost_clear'), 1]] })
      Column().width(63).height(2).borderRadius(1).rotate({ angle: -26 })
        .linearGradient({ direction: GradientDirection.Right, colors: [
          [$r('app.color.frost_sheen_clear'), 0], [$r('app.color.frost_sheen'), 0.56],
          [$r('app.color.frost_sheen_clear'), 1]
        ] }).position({ right: 20, top: 6 })
    } else {
      Column().width(110).height(EDGE_HEIGHT)
        .radialGradient({ center: ['80%', '100%'], radius: 32,
          colors: [[$r('app.color.frost_veil'), 0], [$r('app.color.frost_clear'), 1]] })
        .position({ right: 8, bottom: 0 })
    }
  }

  @Builder
  private ribbon(tint: ResourceColor, clear: ResourceColor, angle: number) {
    Column().width(154).height(5).borderRadius(3).rotate({ angle: angle })
      .linearGradient({ direction: GradientDirection.Right,
        colors: [[clear, 0], [tint, 0.38], [tint, 0.64], [clear, 1]] })
      .position({ x: 0, y: 7 })
  }

  @Builder
  private seal() {
    Stack() {
      this.ribbon($r('app.color.seal_aurora'), $r('app.color.seal_aurora_clear'), -9)
      this.ribbon($r('app.color.seal_rose'), $r('app.color.seal_rose_clear'), 7)
      Path().width(9).height(9).commands(SEAL_STAR).fill($r('app.color.seal_border')).strokeWidth(0)
        .position({ right: 19, top: 3 })
    }.width(154).height(EDGE_HEIGHT).position(this.topEdge ? { right: 12, top: 0 } : { left: 12, bottom: 0 })
  }

  build() {
    Stack() {
      if (this.kind === 'cooldown') {
        this.frost()
      } else {
        this.seal()
      }
    }.width('100%').height(EDGE_HEIGHT).clip(true)
      .position(this.topEdge ? { left: 0, top: 0 } : { left: 0, bottom: 0 })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}
