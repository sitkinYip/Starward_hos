import { curves, UIContext, UIUtils } from '@kit.ArkUI';
import { STARWARD_PAGE_TRANSITION_MS } from '../../ui/core/StarwardMotion';

// A rejected synchronous flush can fall back to the normal V2 update.
// If the closure started, never replay it (a second back would pop another page).
export function applyDateUpdate(update: () => void): void {
  let started = false;
  try {
    UIUtils.applySync(() => {
      started = true;
      update();
    });
  } catch (error) {
    if (started) { throw error as Error; }
    update();
  }
}

// Only a live row and the full-screen artwork share this identity. The button,
// system back gesture and tap all update V2 state in the same animation transaction.
export function moveDateCard(context: UIContext, reduced: boolean, opening: boolean, update: () => void): void {
  if (reduced) { update(); return; }
  context.animateTo({ duration: opening ? 420 : 340, curve: curves.cubicBezierCurve(0.22, 0.78, 0.18, 1) },
    () => applyDateUpdate(update));
}

export function dateArtworkTransition(reduced: boolean, fromList: boolean): TransitionEffect {
  if (reduced) { return TransitionEffect.IDENTITY; }
  // Blend near the row, where both renderings occupy the same space.
  return TransitionEffect.asymmetric(
    TransitionEffect.opacity(0).animation({ duration: fromList ? 110 : STARWARD_PAGE_TRANSITION_MS, curve: Curve.EaseOut }),
    TransitionEffect.opacity(0).animation({ delay: 155, duration: 120, curve: Curve.EaseIn }));
}

export function dateEditorTransition(reduced: boolean, edge: TransitionEdge): TransitionEffect {
  if (reduced) { return TransitionEffect.IDENTITY; }
  return TransitionEffect.asymmetric(
    TransitionEffect.move(edge)
      .animation({ duration: 320, curve: curves.cubicBezierCurve(0.22, 0.78, 0.18, 1) }),
    TransitionEffect.move(edge).animation({ duration: 250, curve: Curve.EaseInOut }));
}

export function dateControls(reduced: boolean, fromList: boolean): TransitionEffect {
  if (reduced) { return TransitionEffect.IDENTITY; }
  return TransitionEffect.asymmetric(
    TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 8 }))
      .animation({ delay: fromList ? 165 : 90, duration: 180, curve: Curve.EaseOut }),
    TransitionEffect.opacity(0).animation({ duration: fromList ? 110 : STARWARD_PAGE_TRANSITION_MS, curve: Curve.EaseOut }));
}

// Wait for the viewport to uncover the title and digits. Fade before the
// reverse crop reaches them, including on a rapid reversal.
export function dateInk(reduced: boolean, fromList: boolean): TransitionEffect {
  if (reduced) { return TransitionEffect.IDENTITY; }
  return TransitionEffect.asymmetric(
    fromList ? TransitionEffect.opacity(0).animation({ delay: 125, duration: 155, curve: Curve.EaseOut }) :
      TransitionEffect.IDENTITY,
    TransitionEffect.opacity(0).animation({ duration: 75, curve: Curve.EaseOut }));
}

// Each crop has its own aspect ratio. Animate the new surface uniformly,
// never interpolate the JPEG's width and height independently.
export function datePreviewTransition(reduced: boolean): TransitionEffect {
  if (reduced) { return TransitionEffect.IDENTITY; }
  return TransitionEffect.asymmetric(
    TransitionEffect.opacity(0).combine(TransitionEffect.scale({ x: 0.97, y: 0.97 }))
      .animation({ duration: 200, curve: Curve.EaseOut }),
    TransitionEffect.opacity(0).animation({ duration: 80, curve: Curve.EaseOut }));
}
