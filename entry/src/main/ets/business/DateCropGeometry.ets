import { DateCrop } from './MilestoneBook';

function fraction(value: number, fallback: number): number {
  if (!Number.isFinite(value)) { return fallback; }
  return Math.round(Math.max(0, Math.min(100, value)) * 1000) / 1000;
}

// Position is the percentage of excess image on each side. Negative excess is
// intentional in fit mode, where the smaller image can slide across the backdrop.
export class DateCropGeometry {
  readonly width: number;
  readonly height: number;
  readonly scaleX: number;
  readonly scaleY: number;
  private readonly settings: DateCrop;

  constructor(width: number, height: number, imageRatio: number, settings: DateCrop) {
    this.width = width;
    this.height = height;
    this.settings = new DateCrop(settings);
    const ratio = width > 0 && height > 0 && imageRatio > 0 ? imageRatio * height / width : 1;
    this.scaleX = (settings.fit ? Math.min(1, ratio) : Math.max(1, ratio)) * settings.zoom / 100;
    this.scaleY = (settings.fit ? Math.min(1, 1 / ratio) : Math.max(1, 1 / ratio)) * settings.zoom / 100;
  }

  private axis(position: number, side: number, before: number, change: number, start: number, end: number): number {
    const room = side * (1 - before * change);
    if (Math.abs(room) < 0.01) { return position; }
    const origin = side * (1 - before) * position / 100;
    return fraction((end - (start - origin) * change) * 100 / room, position);
  }

  // Coordinates are local to the crop rectangle, in vp. Keep the point between
  // the fingers stationary as the scale changes, then constrain it to the available image.
  transform(scale: number, startX: number, startY: number, endX: number, endY: number): DateCrop {
    const crop = new DateCrop(this.settings);
    if (!Number.isFinite(scale) || scale <= 0) { return crop; }
    crop.zoom = Math.round(Math.max(100, Math.min(400, crop.zoom * scale)));
    const change = crop.zoom / this.settings.zoom;
    crop.x = this.axis(crop.x, this.width, this.scaleX, change, startX, endX);
    crop.y = this.axis(crop.y, this.height, this.scaleY, change, startY, endY);
    return crop;
  }
}
