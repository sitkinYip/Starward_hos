export interface HomeLetterStageSize {
  width: number;
  height: number;
}

/** 安全边取对称值，避免异形屏和底部操作把纯动效推离窗口中心。 */
export function homeLetterLottieSize(width: number, height: number, ratio: number, pure: boolean, action: boolean,
  sideInset: number, topInset: number, bottomInset: number): HomeLetterStageSize {
  const maxWidth: number = Math.max(1, width - 2 * sideInset);
  // Web 的 82% 上限已经为悬浮按钮让位，不能再从画布高度扣除按钮。
  const safeHeight: number = height - 2 * Math.max(topInset, bottomInset);
  const maxHeight: number = pure ? Math.min(height * (action ? 0.82 : 0.90), safeHeight) : Math.min(height * 0.52, 460);
  const fitted: number = Math.min(maxWidth, Math.max(1, maxHeight) * ratio);
  return { width: fitted, height: fitted / ratio };
}
