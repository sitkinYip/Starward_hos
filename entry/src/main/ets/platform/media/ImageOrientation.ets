import { image } from '@kit.ImageKit';

export interface ExifOrientationPixels {
  flip(horizontal: boolean, vertical: boolean): Promise<void>;
  rotate(degrees: number): Promise<void>;
}

export async function applyExifOrientation(pixels: ExifOrientationPixels | image.PixelMap, orientation: string,
  checkpoint: () => void = () => {}): Promise<void> {
  switch (orientation) {
    case 'Top-right':
    case '2':
      await pixels.flip(true, false);
      break;
    case 'Bottom-right':
    case '3':
      await pixels.rotate(180);
      break;
    case 'Bottom-left':
    case '4':
      await pixels.flip(false, true);
      break;
    case 'Left-top':
    case '5':
      await pixels.flip(true, false);
      checkpoint();
      await pixels.rotate(270);
      break;
    case 'Right-top':
    case '6':
      await pixels.rotate(90);
      break;
    case 'Right-bottom':
    case '7':
      await pixels.flip(true, false);
      checkpoint();
      await pixels.rotate(90);
      break;
    case 'Left-bottom':
    case '8':
      await pixels.rotate(270);
      break;
  }
  checkpoint();
}
