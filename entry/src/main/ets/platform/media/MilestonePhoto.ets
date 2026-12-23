import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { applyExifOrientation } from './ImageOrientation';
import { MASTER_PIXELS, PhotoRegion, PhotoSize } from '../../business/DatePhotoPlan';
import { DateFrame } from '../../business/MilestoneBook';
import { GameFailure } from '../../business/Models';

const MAX_SOURCE_BYTES = 128 * 1024 * 1024;
export const FORM_PHOTO_BYTES = 4 * 1024 * 1024;
const MASTER_BYTES = 9 * 1024 * 1024;

/** @throws {Error} The draft maps picker failures to a local message. */
export async function pickMilestonePhoto(): Promise<string> {
  const options = new photoAccessHelper.PhotoSelectOptions();
  options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
  options.maxSelectNumber = 1;
  options.isPhotoTakingSupported = false;
  options.assetCompatibleCapability = { supportedHighResolution: true, supportedMimeType: ['image/heic'] };
  options.preferredCompatibleMode = photoAccessHelper.PreferredCompatibleMode.CURRENT;
  const selected = await new photoAccessHelper.PhotoViewPicker().select(options);
  return selected.photoUris[0] ?? '';
}

/** @throws {Error} A failed write cancels all outputs for this photo. */
async function saveJpeg(map: image.PixelMap, target: string, limit: number): Promise<void> {
  const packer = image.createImagePacker();
  try {
    for (const quality of [95, 90]) {
      const bytes = await packer.packToData(map, { format: 'image/jpeg', quality, needsPackProperties: false });
      if (bytes.byteLength === 0 || bytes.byteLength > limit) { continue; }
      const file = await fileIo.open(target, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      try {
        if (await fileIo.write(file.fd, bytes) !== bytes.byteLength) { throw new Error('Incomplete image'); }
      } finally {
        await fileIo.close(file);
      }
      return;
    }
    throw new GameFailure('IMAGE_ENCODE', '保留清晰度后图片仍过大，请先在相册裁剪或换一张照片。');
  } finally {
    await packer.release();
  }
}

// The picker URI lives only for this transaction. Never materialize the original in an ArkTS buffer.
/** @throws {Error} The caller removes partial images and keeps the previously saved background. */
export async function prepareMilestonePhoto(uri: string, base: string, current: () => boolean): Promise<void> {
  let file: fileIo.File | undefined;
  let source: image.ImageSource | undefined;
  let map: image.PixelMap | undefined;
  const check = (): void => { if (!current()) { throw new Error('Selection cancelled'); } };
  try {
    file = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
    const stat = await fileIo.stat(file.fd);
    if (stat.size <= 0 || stat.size > MAX_SOURCE_BYTES) {
      throw new GameFailure('IMAGE_SIZE', '请选择不超过 128 MB 的照片。');
    }
    check();
    source = image.createImageSource(file.fd);
    const info = await source.getImageInfo();
    const width = info.size.width;
    const height = info.size.height;
    const sampled = ['image/jpeg', 'image/png', 'image/heif', 'image/heic'].includes(info.mimeType);
    if (!sampled && info.mimeType !== 'image/webp') {
      throw new GameFailure('IMAGE_TYPE', '请选择 JPG、HEIF、PNG 或 WebP 照片。');
    }
    if (!(width > 0 && height > 0 && Math.max(width, height) <= 24000 &&
      width * height <= (sampled ? 120000000 : 16000000) && Math.max(width, height) <= 24 * Math.min(width, height))) {
      throw new GameFailure('IMAGE_PIXELS', '照片分辨率过高或长宽比例过大，请裁剪后重试。');
    }
    const target = new PhotoSize(width, height);
    let orientation = '';
    try { orientation = await source.getImageProperty(image.PropertyKey.ORIENTATION); } catch { /* Optional EXIF. */ }
    check();
    map = await source.createPixelMap({ desiredSize: target,
      desiredPixelFormat: image.PixelMapFormat.RGBA_8888, desiredDynamicRange: image.DecodingDynamicRange.SDR, editable: true });
    check();
    if (map.getPixelBytesNumber() > 4 * MASTER_PIXELS) { throw new Error('Decoder exceeded budget'); }
    await applyExifOrientation(map, orientation, check);
    await saveJpeg(map, base + '_full.jpg', MASTER_BYTES);
    check();
  } finally {
    if (map) { await map.release().catch(() => {}); }
    if (source) { await source.release().catch(() => {}); }
    if (file) { await fileIo.close(file).catch(() => {}); }
  }
}

// Reframe from the normalized master, never from a thumbnail or a previous crop.
// Decode windows serially to keep the working set independent of the number of forms.
/** @throws {Error} The caller rolls back the uncommitted outputs. */
export async function renderMilestoneFrame(master: string, target: string, frame: DateFrame,
  screenWidthPx: number, current: () => boolean): Promise<void> {
  const file = await fileIo.open(master, fileIo.OpenMode.READ_ONLY | fileIo.OpenMode.NOFOLLOW);
  let source: image.ImageSource | undefined;
  let map: image.PixelMap | undefined;
  try {
    source = image.createImageSource(file.fd);
    const size = (await source.getImageInfo()).size;
    if (!current() || size.width < 1 || size.height < 1 || size.width * size.height > MASTER_PIXELS) {
      throw new Error('Unavailable photo');
    }
    const region = new PhotoRegion(size.width, size.height, frame, screenWidthPx);
    map = await source.createPixelMap({
      desiredRegion: { x: region.x, y: region.y, size: { width: region.width, height: region.height } },
      desiredSize: region.output, cropAndScaleStrategy: image.CropAndScaleStrategy.CROP_FIRST,
      desiredPixelFormat: image.PixelMapFormat.RGBA_8888, desiredDynamicRange: image.DecodingDynamicRange.SDR
    });
    if (!current()) { throw new Error('Selection cancelled'); }
    await saveJpeg(map, target, FORM_PHOTO_BYTES);
  } finally {
    if (map) { await map.release().catch(() => {}); }
    if (source) { await source.release().catch(() => {}); }
    await fileIo.close(file).catch(() => {});
  }
}
