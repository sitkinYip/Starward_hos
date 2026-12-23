import { DATE_FORMATS, DateFrame, DateLook, validDatePhoto } from './MilestoneBook';

const MP = 1024 * 1024;
export const MASTER_PIXELS = 12 * MP;

// Limit the decoded working image even for a very wide panorama. Keep enough
// detail to reframe a typical 12 MP phone capture without keeping the original.
export class PhotoSize {
  readonly width: number;
  readonly height: number;

  constructor(width: number, height: number, pixels: number = MASTER_PIXELS, scale: number = 1) {
    const factor = Math.min(1, scale, 6144 / Math.max(width, height), Math.sqrt(pixels / (width * height)));
    this.width = Math.max(1, Math.floor(width * factor));
    this.height = Math.max(1, Math.floor(height * factor));
  }
}

// A prepared cover already contains the selected zoom. Retaining the relative
// anchor gives the same crop when the actual host is slightly wider or taller.
export function preparedPhoto(frame: DateFrame): boolean {
  return frame.slot !== 'full' && frame.photo.startsWith('day2_');
}

export function photoVariant(frame: DateFrame): string {
  if (!preparedPhoto(frame)) { return frame.photo; }
  const position = frame.fit ? 'fit' : Math.round(frame.x * 1000) + '_' + Math.round(frame.y * 1000);
  // List and 2×4 share the same safe region until the user reframes either.
  const shape = frame.slot === 'list' ? 'wide' : frame.slot;
  return frame.photo + '_' + shape + '_' + Math.round(frame.zoom * 1000) + '_' + position;
}

export function preparedFrames(look?: DateLook): DateFrame[] {
  if (!look || (!look.photo && !look.frames?.length)) { return []; }
  const frames = new Map<string, DateFrame>();
  for (const slot of DATE_FORMATS) {
    const frame = new DateFrame(slot, look);
    if (preparedPhoto(frame) && validDatePhoto(frame.photo)) { frames.set(photoVariant(frame), frame); }
  }
  return Array.from(frames.values());
}

export class PhotoRegion {
  readonly x: number;
  readonly y: number;
  readonly width: number;
  readonly height: number;
  readonly output: PhotoSize;

  constructor(width: number, height: number, frame: DateFrame, screenWidthPx: number) {
    const wide = frame.slot === 'wide' || frame.slot === 'list';
    const tall = frame.slot === 'portrait';
    const screen = Number.isFinite(screenWidthPx) ? Math.min(1920, Math.max(1080, Math.ceil(screenWidthPx))) : 1440;
    const targetWidth = frame.slot === 'square' ? Math.ceil(screen * 0.56) : screen;
    const targetHeight = Math.ceil(targetWidth * (wide ? 0.54 : tall ? 1.75 : 1.1));
    const zoom = frame.zoom / 100;
    // Keep a margin for the host's real aspect ratio. Only trim pixels
    // guaranteed to be outside a cover viewport, never a contained image.
    const minRatio = wide ? 1.6 : tall ? 0.48 : 0.75;
    const maxRatio = wide ? 4 : tall ? 0.82 : 1.32;
    this.width = frame.fit ? width : Math.max(1, Math.round(Math.min(width, height * maxRatio) / zoom));
    this.height = frame.fit ? height : Math.max(1, Math.round(Math.min(height, width / minRatio) / zoom));
    this.x = Math.round((width - this.width) * frame.x / 100);
    this.y = Math.round((height - this.height) * frame.y / 100);
    const sx = targetWidth / this.width;
    const sy = targetHeight / this.height;
    const scale = frame.fit ? Math.min(sx, sy) * zoom : Math.max(sx, sy);
    this.output = new PhotoSize(this.width, this.height, wide ? 2 * MP : 5 * MP, scale);
  }
}
