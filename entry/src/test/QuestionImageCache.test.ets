import { describe, expect, it } from '@ohos/hypium';
import { image } from '@kit.ImageKit';
import { QuestionImageCache } from '../main/ets/platform/media/QuestionImageCache';
import { QuestionImageMetadata, QuestionImagePixelsHandle } from '../main/ets/platform/media/QuestionImageIO';
import { QuestionImageResult } from '../main/ets/platform/media/QuestionImageLoader';
import { StarwardImageOrigins } from '../main/ets/ui/media/StarwardImageOrigins';
import { StarwardImageViewerState } from '../main/ets/ui/media/StarwardImageViewerState';

const SOURCE_A: string = 'https://image.example.com/a.png?v=1';
const SOURCE_B: string = 'https://image.example.com/a.png?v=2';
const SOURCE_C: string = 'https://image.example.com/c.png';

class CacheTestImage implements QuestionImagePixelsHandle {
  readonly result: QuestionImageResult;
  releaseCalls: number = 0;

  constructor() {
    this.result = new QuestionImageResult(this, 32, 4, 32, 4, 'image/png');
  }

  async metadata(): Promise<QuestionImageMetadata> { return { widthPx: 32, heightPx: 4, mimeType: 'image/png' }; }
  bytesPerRow(): number { return 256; }
  async flip(_horizontal: boolean, _vertical: boolean): Promise<void> {}
  async rotate(_degrees: number): Promise<void> {}
  async release(): Promise<void> { this.releaseCalls++; }

  nativeValue(): image.PixelMap {
    throw new Error('The cache tests verify ownership without rendering a PixelMap');
  }
}

async function remember(cache: QuestionImageCache, source: string, image: CacheTestImage): Promise<void> {
  cache.remember(source, image.result, cache.version());
  await image.result.release();
}

export default function questionImageCacheTests(): void {
  describe('QuestionImageCacheTests', () => {
    it('unmountsSaveWithImmersiveControlsAndRestoresThemOnResetAndPaging', 0, async () => {
      const cache = new QuestionImageCache(() => 'owner');
      await remember(cache, SOURCE_A, new CacheTestImage());
      await remember(cache, SOURCE_B, new CacheTestImage());
      const viewer = new StarwardImageViewerState(cache);
      expect(viewer.canShowSaveButton()).assertFalse();
      viewer.open([SOURCE_A, SOURCE_B], 0, () => true);
      const session = viewer.sessionId;
      expect(viewer.canShowSaveButton()).assertTrue();
      viewer.zoom = 2;
      viewer.tapCanvas(session);
      expect(viewer.controlsVisible).assertFalse();
      expect(viewer.canShowSaveButton()).assertFalse();
      expect(viewer.active()).assertTrue();
      viewer.tapCanvas(session - 1);
      expect(viewer.controlsVisible).assertFalse();
      viewer.tapCanvas(session);
      expect(viewer.canShowSaveButton()).assertTrue();
      viewer.tapCanvas(session);
      viewer.reset();
      expect(viewer.canShowSaveButton()).assertTrue();
      viewer.zoom = 5;
      viewer.tapCanvas(session);
      viewer.select(1, session);
      expect(viewer.zoom).assertEqual(1);
      expect(viewer.canShowSaveButton()).assertTrue();
      viewer.tapCanvas(session);
      expect(viewer.closing).assertTrue();
      viewer.disappeared(session);
      expect(viewer.canShowSaveButton()).assertFalse();
      cache.clear();
    });

    it('serializesGalleryWritesAndAllowsRetryAfterFailure', 0, async () => {
      const cache = new QuestionImageCache(() => 'owner');
      const image = new CacheTestImage();
      await remember(cache, SOURCE_A, image);
      const viewer = new StarwardImageViewerState(cache);
      viewer.open([SOURCE_A], 0, () => true);
      const session = viewer.sessionId;
      let writes = 0;
      const write = async (value: QuestionImageResult): Promise<void> => {
        expect(value === image.result).assertTrue();
        writes++;
      };
      expect(await viewer.saveCurrent(session, () => true, async () => { throw new Error('write'); })).assertFalse();
      const first = viewer.saveCurrent(session, () => true, write);
      expect(await viewer.saveCurrent(session, () => true, write)).assertUndefined();
      expect(await first).assertTrue();
      expect(await viewer.saveCurrent(session, () => true, write)).assertUndefined();
      expect(writes).assertEqual(1);
      viewer.disappeared(session);
      cache.clear();
      expect(image.releaseCalls).assertEqual(1);
    });

    it('retainsPixelsUntilEncodingEndsAndSuppressesStaleGalleryResults', 0, async () => {
      const cache = new QuestionImageCache(() => 'owner');
      const image = new CacheTestImage();
      await remember(cache, SOURCE_A, image);
      const viewer = new StarwardImageViewerState(cache);
      let owner = true;
      viewer.open([SOURCE_A], 0, () => owner);
      const session = viewer.sessionId;
      let writes = 0;
      const write = async (_value: QuestionImageResult, current: () => boolean): Promise<void> => {
        writes++;
        owner = false;
        expect(current()).assertFalse();
        viewer.validateOwner();
        cache.clear();
        expect(image.releaseCalls).assertEqual(0);
      };
      expect(await viewer.saveCurrent(session - 1, () => true, write)).assertUndefined();
      expect(await viewer.saveCurrent(session, () => false, write)).assertUndefined();
      expect(writes).assertEqual(0);
      expect(await viewer.saveCurrent(session, () => true, write)).assertUndefined();
      expect(writes).assertEqual(1);
      expect(image.releaseCalls).assertEqual(1);
    });

    it('savesOnlyTheSelectedPageAndDropsFeedbackAfterPaging', 0, async () => {
      const cache = new QuestionImageCache(() => 'owner');
      const first = new CacheTestImage();
      const second = new CacheTestImage();
      await remember(cache, SOURCE_A, first);
      await remember(cache, SOURCE_B, second);
      const viewer = new StarwardImageViewerState(cache);
      viewer.open([SOURCE_A, SOURCE_B], 1, () => true);
      const session = viewer.sessionId;
      let selected: QuestionImageResult | undefined = undefined;
      const saved = await viewer.saveCurrent(session, () => true, async (value: QuestionImageResult) => {
        selected = value;
        viewer.select(0, session);
      });
      expect(selected === second.result).assertTrue();
      expect(saved).assertUndefined();
      viewer.disappeared(session);
      cache.clear();
      expect(second.releaseCalls).assertEqual(1);
    });

    it('retainsTheSharedFrameUntilDismissalAndIgnoresStaleCompletion', 0, async () => {
      const cache = new QuestionImageCache(() => 'owner');
      const image = new CacheTestImage();
      await remember(cache, SOURCE_A, image);
      const viewer = new StarwardImageViewerState(cache);
      const origins = new StarwardImageOrigins();
      origins.measure(0, { width: 120, height: 80, position: { x: 0, y: 0 }, globalPosition: { x: 12, y: 100 } });
      origins.update(0, 1);
      let closed = 0;
      expect(viewer.open([SOURCE_A], 0, () => true, () => { closed++; }, origins)).assertTrue();
      const session = viewer.sessionId;
      const opened = viewer.beginTransition();
      viewer.close(session);
      const returned = viewer.beginTransition();
      opened?.();
      expect(viewer.active()).assertFalse();
      expect(viewer.transitionId(0)).assertEqual(origins.id(0));
      expect(viewer.images[0].value === image.result).assertTrue();
      expect(closed).assertEqual(0);
      viewer.disappeared(session);
      expect(closed).assertEqual(1);
      expect(origins.opacity(0, false)).assertEqual(1);
      expect(viewer.open([SOURCE_A], 0, () => true, undefined, origins)).assertTrue();
      const reopened = viewer.beginTransition();
      returned?.();
      viewer.disappeared(session);
      expect(viewer.active()).assertTrue();
      expect(viewer.transitionId(0)).assertEqual(origins.id(0));
      reopened?.();
      expect(origins.transitionId(0)).assertEqual('');
      viewer.disappeared(viewer.sessionId);
      cache.clear();
      expect(image.releaseCalls).assertEqual(1);
    });

    it('returnsToTheVisibleOrdinalEvenWhenTwoPagesSharePixels', 0, async () => {
      const cache = new QuestionImageCache(() => 'owner');
      const image = new CacheTestImage();
      await remember(cache, SOURCE_A, image);
      const viewer = new StarwardImageViewerState(cache);
      const origins = new StarwardImageOrigins();
      origins.measure(0, { width: 120, height: 80, position: { x: 0, y: 0 }, globalPosition: { x: 12, y: 100 } });
      origins.update(0, 1);
      origins.measure(1, { width: 120, height: 80, position: { x: 0, y: 0 }, globalPosition: { x: 12, y: 200 } });
      origins.update(1, 1);
      let current = true;
      expect(viewer.open([SOURCE_A, SOURCE_A], 0, () => current, undefined, origins)).assertTrue();
      const session = viewer.sessionId;
      const finishOpen = viewer.beginTransition();
      expect(viewer.transitionId(0)).assertEqual(origins.id(0));
      expect(origins.opacity(0, false)).assertEqual(0);
      viewer.select(1, session);
      expect(origins.opacity(0, false)).assertEqual(1);
      expect(origins.opacity(1, false)).assertEqual(0);
      expect(viewer.transitionId(0)).assertEqual('');
      viewer.zoom = 2;
      expect(viewer.beginTransition()).assertUndefined();
      viewer.reset();
      const finishReturn = viewer.beginTransition();
      finishOpen?.();
      expect(viewer.transitionId(1)).assertEqual(origins.id(1));
      expect(viewer.sharedFrame?.top).assertEqual(200);
      current = false;
      viewer.validateOwner();
      expect(origins.opacity(1, false)).assertEqual(1);
      expect(viewer.sharedFrame).assertUndefined();
      finishReturn?.();
      expect(viewer.transitionId(1)).assertEqual('');
      expect(viewer.images.length).assertEqual(0);
      viewer.disappeared(session);
      viewer.disappeared(session);
      cache.clear();
      expect(image.releaseCalls).assertEqual(1);
    });

    it('reusesTheSameDecodedResultAndKeepsRecentlyViewedEntries', 0, async () => {
      const cache: QuestionImageCache = new QuestionImageCache(() => 'assignment-a', 4096, 2);
      const first: CacheTestImage = new CacheTestImage();
      const second: CacheTestImage = new CacheTestImage();
      const third: CacheTestImage = new CacheTestImage();
      await remember(cache, SOURCE_A, first);
      await remember(cache, SOURCE_B, second);
      const updated: QuestionImageResult | undefined = cache.acquire(SOURCE_B);
      expect(updated === second.result).assertTrue();
      await updated?.release();
      const revisited: QuestionImageResult | undefined = cache.acquire(SOURCE_A);
      expect(revisited === first.result).assertTrue();
      await revisited?.release();

      await remember(cache, SOURCE_C, third);
      expect(cache.acquire(SOURCE_B)).assertUndefined();
      expect(second.releaseCalls).assertEqual(1);
      const retained: QuestionImageResult | undefined = cache.acquire(SOURCE_A);
      expect(retained === first.result).assertTrue();
      await retained?.release();
      expect(first.releaseCalls).assertEqual(0);
      cache.clear();
      expect(first.releaseCalls).assertEqual(1);
      expect(third.releaseCalls).assertEqual(1);
    });

    it('appliesTheDecodedByteLimitUsingTheActualRowSize', 0, async () => {
      const cache: QuestionImageCache = new QuestionImageCache(() => 'assignment-a', 1536, 8);
      const first: CacheTestImage = new CacheTestImage();
      const second: CacheTestImage = new CacheTestImage();
      await remember(cache, SOURCE_A, first);
      await remember(cache, SOURCE_B, second);
      expect(cache.acquire(SOURCE_A)).assertUndefined();
      expect(first.releaseCalls).assertEqual(1);
      const retained: QuestionImageResult | undefined = cache.acquire(SOURCE_B);
      expect(retained === second.result).assertTrue();
      await retained?.release();
      cache.clear();
      expect(second.releaseCalls).assertEqual(1);
    });

    it('holdsPixelsUntilTheLastDisplayReleasesAfterEviction', 0, async () => {
      const cache: QuestionImageCache = new QuestionImageCache(() => 'assignment-a', 4096, 1);
      const first: CacheTestImage = new CacheTestImage();
      const second: CacheTestImage = new CacheTestImage();
      await remember(cache, SOURCE_A, first);
      const inline: QuestionImageResult | undefined = cache.acquire(SOURCE_A);
      const viewer: QuestionImageResult | undefined = cache.acquire(SOURCE_A);
      expect(inline === first.result && viewer === first.result).assertTrue();

      await remember(cache, SOURCE_B, second);
      expect(cache.acquire(SOURCE_A)).assertUndefined();
      expect(first.releaseCalls).assertEqual(0);
      await inline?.release();
      expect(first.releaseCalls).assertEqual(0);
      await viewer?.release();
      expect(first.releaseCalls).assertEqual(1);
      cache.clear();
      expect(second.releaseCalls).assertEqual(1);
    });

    it('discardsLateResultsAfterAnOwnerChangeOrExplicitClear', 0, async () => {
      let owner: string = 'assignment-a';
      const cache: QuestionImageCache = new QuestionImageCache(() => owner);
      const previous: CacheTestImage = new CacheTestImage();
      const late: CacheTestImage = new CacheTestImage();
      const oldVersion: number = cache.version();
      await remember(cache, SOURCE_A, previous);

      owner = 'assignment-b';
      cache.validateOwner();
      expect(cache.acquire(SOURCE_A)).assertUndefined();
      expect(previous.releaseCalls).assertEqual(1);
      cache.remember(SOURCE_A, late.result, oldVersion);
      expect(cache.acquire(SOURCE_A)).assertUndefined();
      await late.result.release();
      expect(late.releaseCalls).assertEqual(1);

      const current: CacheTestImage = new CacheTestImage();
      await remember(cache, SOURCE_A, current);
      const beforeClear: number = cache.version();
      cache.clear();
      cache.clear();
      expect(current.releaseCalls).assertEqual(1);
      const cleared: CacheTestImage = new CacheTestImage();
      cache.remember(SOURCE_A, cleared.result, beforeClear);
      expect(cache.acquire(SOURCE_A)).assertUndefined();
      await cleared.result.release();
      expect(cleared.releaseCalls).assertEqual(1);
    });
  });
}
