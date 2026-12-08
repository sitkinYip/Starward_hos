import { image } from '@kit.ImageKit';
import { QuestionImageMetadata, QuestionImagePixelsHandle } from '../../main/ets/platform/media/QuestionImageIO';
import { QuestionImageResult } from '../../main/ets/platform/media/QuestionImageLoader';

export class FakeQuestionImage implements QuestionImagePixelsHandle {
  readonly result: QuestionImageResult = new QuestionImageResult(this, 32, 4, 32, 4, 'image/png');
  releaseCalls: number = 0;

  async metadata(): Promise<QuestionImageMetadata> { return { widthPx: 32, heightPx: 4, mimeType: 'image/png' }; }
  bytesPerRow(): number { return 128; }
  async flip(_horizontal: boolean, _vertical: boolean): Promise<void> {}
  async rotate(_degrees: number): Promise<void> {}
  async release(): Promise<void> { this.releaseCalls++; }

  nativeValue(): image.PixelMap { throw new Error('引用计数测试无需原生像素'); }
}
