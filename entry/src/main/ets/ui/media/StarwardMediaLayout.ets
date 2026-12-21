import { STARWARD_RADIUS_PANEL } from '../core/StarwardRadii';

export const MEDIA_HEADER_TOP: number = 10;
export const MEDIA_CLOSE_SIZE: number = 44;
export const MEDIA_HEADER_SPACE: number = MEDIA_HEADER_TOP + MEDIA_CLOSE_SIZE + 12;
export const MEDIA_ISLAND_HEIGHT: number = 52;
export const IMAGE_SAVE_GAP: number = 10;

export function imageIslandWidth(multiple: boolean): number {
  return multiple ? 264 : 164;
}
export const MEDIA_ISLAND_GAP: number = 16;
export const MEDIA_HINT_GAP: number = 10;
export const MEDIA_HINT_HEIGHT: number = 18;
export const MEDIA_CONTROLS_HEIGHT: number = MEDIA_ISLAND_GAP + MEDIA_ISLAND_HEIGHT + MEDIA_HINT_GAP + MEDIA_HINT_HEIGHT;

export function mediaPanelWidth(safeWidth: number): number {
  return Math.max(1, Math.min(1100, safeWidth - 32));
}

export function mediaStageLimit(safeHeight: number, controlsHeight: number): number {
  return Math.max(1, safeHeight - MEDIA_HEADER_SPACE - controlsHeight - 12);
}

export function mediaPanelTop(safeHeight: number, panelHeight: number): number {
  return Math.max(MEDIA_HEADER_SPACE, (safeHeight - panelHeight) / 2);
}

export function imageStageHeight(safeHeight: number, width: number, aspect: number): number {
  const limit: number = mediaStageLimit(safeHeight, MEDIA_CONTROLS_HEIGHT);
  return Math.min(limit, 900, Math.max(120, width / aspect));
}

export function imageFrameRadius(width: number, height: number): number {
  return Math.min(STARWARD_RADIUS_PANEL, Math.min(width, height) / 4);
}

// 目标值会先于渲染动画落定。过期回调不能释放下一次缩放的裁切。
export function canReleaseImageClip(animationId: number, currentId: number, zoom: number, pinching: boolean): boolean {
  return animationId === currentId && zoom === 1 && !pinching;
}

export function imageShadowOpacity(zoom: number): number {
  return Math.max(0, Math.min(1, 2 - zoom));
}

// 分轴按图片实际溢出量限位，较短的一边未填满舞台时始终居中。
export function imagePanLimit(fitted: number, stage: number, zoom: number): number {
  return Math.max(0, (fitted * zoom - stage) / 2);
}
