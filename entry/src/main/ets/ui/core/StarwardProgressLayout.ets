export const STARWARD_PROGRESS_STEP: number = 40;
export const STARWARD_PROGRESS_CURRENT_SLOT: number = 46;
export const STARWARD_PROGRESS_SIDE: number = 9;

export function progressRailOffset(count: number, index: number, viewport: number): number {
  if (count <= 0 || viewport <= 0) { return 0; }
  const width: number = 2 * STARWARD_PROGRESS_SIDE + (count - 1) * STARWARD_PROGRESS_STEP + STARWARD_PROGRESS_CURRENT_SLOT;
  const center: number = STARWARD_PROGRESS_SIDE + index * STARWARD_PROGRESS_STEP + STARWARD_PROGRESS_CURRENT_SLOT / 2;
  return Math.max(0, Math.min(width - viewport, center - viewport / 2));
}

export function ringTextWidth(diameter: number, stroke: number): number {
  return Math.max(0, diameter - 2 * (stroke + 3));
}

// 分子和分母分别缩放，斜线按约半个数字预留。
export function ringValueWidth(width: number, value: number, total: number): number {
  const digits: number = value.toString().length;
  return width * digits / (digits + total.toString().length + 0.6);
}
