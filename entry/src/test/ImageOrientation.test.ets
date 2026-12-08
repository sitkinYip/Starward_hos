import { describe, expect, it } from '@ohos/hypium';
import { applyExifOrientation, ExifOrientationPixels } from '../main/ets/platform/media/ImageOrientation';

class RecordingPixels implements ExifOrientationPixels {
  readonly operations: string[] = [];

  async flip(horizontal: boolean, vertical: boolean): Promise<void> {
    this.operations.push('flip:' + horizontal + ':' + vertical);
  }

  async rotate(degrees: number): Promise<void> { this.operations.push('rotate:' + degrees); }
}

export default function imageOrientationTests(): void {
  describe('ImageOrientation', () => {
    it('appliesAllEightNumericDirectionsInTheOriginalOrder', 0, async () => {
      const expected: string[] = ['', 'flip:true:false', 'rotate:180', 'flip:false:true', 'flip:true:false,rotate:270',
        'rotate:90', 'flip:true:false,rotate:90', 'rotate:270'];
      for (let i: number = 0; i < expected.length; i++) {
        const pixels: RecordingPixels = new RecordingPixels();
        await applyExifOrientation(pixels, (i + 1).toString());
        expect(pixels.operations.join(',')).assertEqual(expected[i]);
      }
    });

    it('recognizesThePlatformNamesAndKeepsUnknownValuesUnchanged', 0, async () => {
      const names: string[] = ['Top-left', 'Top-right', 'Bottom-right', 'Bottom-left', 'Left-top', 'Right-top',
        'Right-bottom', 'Left-bottom'];
      for (let i: number = 0; i < names.length; i++) {
        const named: RecordingPixels = new RecordingPixels();
        const numbered: RecordingPixels = new RecordingPixels();
        await applyExifOrientation(named, names[i]);
        await applyExifOrientation(numbered, (i + 1).toString());
        expect(named.operations.join(',')).assertEqual(numbered.operations.join(','));
      }
      const unknown: RecordingPixels = new RecordingPixels();
      await applyExifOrientation(unknown, '9');
      await applyExifOrientation(unknown, '');
      expect(unknown.operations.length).assertEqual(0);
    });

    it('checksCancellationBetweenFlipAndRotate', 0, async () => {
      const pixels: RecordingPixels = new RecordingPixels();
      let failure: string = '';
      try {
        await applyExifOrientation(pixels, '7', () => { throw new Error('已取消'); });
      } catch (error) {
        failure = (error as Error).message;
      }
      expect(failure).assertEqual('已取消');
      expect(pixels.operations.join(',')).assertEqual('flip:true:false');
    });
  });
}
