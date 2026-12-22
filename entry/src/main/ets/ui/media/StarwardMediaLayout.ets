import { STARWARD_RADIUS_PANEL } from '../core/StarwardRadii';

export const MEDIA_HEADER_TOP: number = 10;
export const MEDIA_CLOSE_SIZE: number = 44;
export const MEDIA_HEADER_SPACE: number = MEDIA_HEADER_TOP + MEDIA_CLOSE_SIZE + 12;
export const MEDIA_ISLAND_HEIGHT: number = 52;
export const IMAGE_SAVE_GAP: number = 10;

export function imageIslandWidth(multiple: boolean): number {
  return multiple ? 264 : 164;
}

export function imageControlsWidth(multiple: boolean, save: boolean): number {
  return imageIslandWidth(multiple) + (save ? IMAGE_SAVE_GAP + MEDIA_ISLAND_HEIGHT : 0);
}

export const MEDIA_ISLAND_GAP: number = 16;
export const MEDIA_HINT_GAP: number = 10;
export const MEDIA_HINT_HEIGHT: number = 18;
export const MEDIA_CONTROLS_HEIGHT: number = MEDIA_ISLAND_GAP + MEDIA_ISLAND_HEIGHT + MEDIA_HINT_GAP + MEDIA_HINT_HEIGHT;
const IMAGE_CONTROLS_BOTTOM: number = 16;
const IMAGE_MAX_ZOOM: number = 5;

export function mediaPanelWidth(safeWidth: number): number {
  return Math.max(1, Math.min(1100, safeWidth - 32));
}

export function mediaStageLimit(safeHeight: number, controlsHeight: number): number {
  return Math.max(1, safeHeight - MEDIA_HEADER_SPACE - controlsHeight - 12);
}

export function mediaPanelTop(safeHeight: number, panelHeight: number): number {
  return Math.max(MEDIA_HEADER_SPACE, (safeHeight - panelHeight) / 2);
}

// 控件和原位图共用窗口坐标。收起提示或整个控制层都不改变适配区。
export class ImageViewport {
  readonly width: number;
  readonly height: number;
  readonly restX: number;
  readonly restY: number;
  readonly panelWidth: number;
  readonly panelLeft: number;
  readonly controlsTop: number;
  private readonly fitHeight: number;

  constructor(width: number, height: number, top: number, bottom: number, left: number, right: number) {
    this.width = width;
    this.height = height;
    this.panelWidth = mediaPanelWidth(width - left - right);
    this.restX = (width + left - right) / 2;
    this.panelLeft = this.restX - this.panelWidth / 2;
    const fitTop = top + MEDIA_HEADER_SPACE;
    this.controlsTop = height - bottom - IMAGE_CONTROLS_BOTTOM - MEDIA_CONTROLS_HEIGHT + MEDIA_ISLAND_GAP;
    this.fitHeight = Math.max(1, this.controlsTop - MEDIA_ISLAND_GAP - fitTop);
    this.restY = fitTop + this.fitHeight / 2;
  }

  fit(width: number, height: number): number {
    return Math.min(1, this.panelWidth / width, this.fitHeight / height);
  }
}

export function imageFrameRadius(width: number, height: number): number {
  return Math.min(STARWARD_RADIUS_PANEL, Math.min(width, height) / 4);
}

export function imageZoom(zoom: number): number {
  return Math.max(1, Math.min(IMAGE_MAX_ZOOM, zoom));
}

export function imageAtRest(zoom: number, pinching: boolean, animating: boolean): boolean {
  return zoom === 1 && !pinching && !animating;
}

export function imageShadowOpacity(zoom: number): number {
  return Math.max(0, Math.min(1, 2 - zoom));
}

// 在首次触边前收掉圆角和描边，抵消外层缩放对装饰尺寸的影响。
export function imageFrameFactor(width: number, height: number, viewport: ImageViewport, zoom: number): number {
  if (zoom <= 1) { return 1; }
  const edge = Math.min(viewport.width / width, viewport.height / height, 2);
  return edge <= 1 ? 0 : Math.max(0, (edge - zoom) / (edge - 1)) / zoom;
}

export function imagePanLimit(fitted: number, viewport: number, zoom: number): number {
  return Math.max(0, (fitted * zoom - viewport) / 2);
}

// 位移相对原位中心。短轴最迟在 2 倍或刚好铺满时归中，长轴按窗口两端限位。
export function imagePanOffset(fitted: number, viewport: number, rest: number, zoom: number, offset: number): number {
  if (zoom <= 1) { return 0; }
  const center = viewport / 2 - rest;
  if (fitted * zoom < viewport) {
    return center * Math.min(1, (zoom - 1) / Math.min(1, viewport / fitted - 1));
  }
  const limit = imagePanLimit(fitted, viewport, zoom);
  return Math.max(center - limit, Math.min(center + limit, offset));
}

// 两次触点均相对原位中心。双击时触点不动，捏合时同时跟随两指中点。
export function imageZoomOffset(offset: number, from: number, to: number, ratio: number): number {
  return to + (offset - from) * ratio;
}
