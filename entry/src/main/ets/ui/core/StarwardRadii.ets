/** Aurora Glass v2 corner radii in vp. */
export const STARWARD_RADIUS_BADGE: number = 10;
export const STARWARD_RADIUS_CONTROL: number = 16;
export const STARWARD_RADIUS_PANEL: number = 24;
export const STARWARD_RADIUS_ROUND: number = 999;

export const STARWARD_DIALOG_BORDER: number = 1;
export const STARWARD_DIALOG_FRAME_INSET: number = 7;
export const STARWARD_DIALOG_FRAME_OFFSET: number = STARWARD_DIALOG_BORDER + STARWARD_DIALOG_FRAME_INSET;
export const STARWARD_DIALOG_INNER_RADIUS: number = Math.max(0, STARWARD_RADIUS_PANEL - STARWARD_DIALOG_FRAME_OFFSET);
export const STARWARD_DIALOG_ACTION_GAP: number = 14;

export function dialogInnerSize(outerSize: number): number {
  return Math.max(0, outerSize - 2 * STARWARD_DIALOG_FRAME_OFFSET);
}

export function dialogInnerPadding(panelWidth: number, minimum: number, maximum: number): number {
  return Math.max(minimum, Math.min(maximum, (panelWidth + 40) * 0.05)) - STARWARD_DIALOG_FRAME_OFFSET;
}
