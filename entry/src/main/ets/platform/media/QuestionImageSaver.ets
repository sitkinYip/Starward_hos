import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppEnvironment } from '../AppEnvironment';
import { QuestionImageResult } from './QuestionImageLoader';

/** @throws {Error} 先完成编码，失败交给查看器处理，不创建空白相册项。 */
async function encode(value: QuestionImageResult, png: boolean): Promise<ArrayBuffer> {
  const packer = image.createImagePacker();
  try {
    return await packer.packToData(value.pixels, { format: png ? 'image/png' : 'image/jpeg', quality: 95 });
  } finally {
    await packer.release();
  }
}

/**
 * 只消费本次 SaveButton 授权。返回前校验实际文件长度并关闭文件。
 * @throws {Error} 由查看器统一处理授权、编码及文件异常。
 */
export async function saveQuestionImage(context: common.Context, value: QuestionImageResult,
  current: () => boolean): Promise<void> {
  const png = value.detectedMime !== 'image/jpeg';
  const bytes = await encode(value, png);
  if (!current()) { return; }
  if (bytes.byteLength === 0) { throw new Error('图片编码失败'); }
  const helper = photoAccessHelper.getPhotoAccessHelper(context);
  try {
    // API 26 的声明同时标记常驻权限与安全控件例外。仅此调用使用 SaveButton 一次性授权。
    // @SuppressWarnings permission
    const uri = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, png ? 'png' : 'jpg');
    const file = await fileIo.open(uri, fileIo.OpenMode.READ_WRITE);
    try {
      if (!current() || await fileIo.write(file.fd, bytes) !== bytes.byteLength ||
        (await fileIo.stat(file.fd)).size !== bytes.byteLength) {
        throw new Error('图片未完整写入');
      }
    } finally {
      fileIo.closeSync(file);
    }
    if (AppEnvironment.probeTls && AppEnvironment.endpoint.length > 0) {
      hilog.info(0x0000, 'StarwardImageSave', 'gallery closed, verified bytes=%{public}d', bytes.byteLength);
    }
  } finally {
    await helper.release();
  }
}
