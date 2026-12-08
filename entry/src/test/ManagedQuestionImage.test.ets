import { describe, expect, it } from '@ohos/hypium';
import { QuestionImageCache } from '../main/ets/platform/media/QuestionImageCache';
import { QuestionImageFailure, QuestionImageResult } from '../main/ets/platform/media/QuestionImageLoader';
import { ManagedImageLoader, ManagedQuestionImage } from '../main/ets/ui/media/ManagedQuestionImage';
import { FakeQuestionImage } from './fixtures/FakeQuestionImage';

const FIRST: string = 'https://image.example.com/first.png';
const SECOND: string = 'https://image.example.com/second.png';
const THIRD: string = 'https://image.example.com/third.png';

class PendingImage {
  readonly result: Promise<QuestionImageResult>;
  private resolve: (value: QuestionImageResult) => void = () => {};
  private reject: (error: Object) => void = () => {};

  constructor() {
    this.result = new Promise<QuestionImageResult>((resolve, reject) => {
      this.resolve = resolve;
      this.reject = reject;
    });
  }

  finish(image: FakeQuestionImage): void { this.resolve(image.result); }
  fail(error: Object): void { this.reject(error); }
}

class ControlledImageLoader implements ManagedImageLoader {
  readonly sources: string[] = [];
  readonly pending: PendingImage[] = [];
  cancelCalls: number = 0;

  load(source: string): Promise<QuestionImageResult> {
    const request: PendingImage = new PendingImage();
    this.sources.push(source);
    this.pending.push(request);
    return request.result;
  }

  cancel(): void { this.cancelCalls++; }
}

class ImageFixture {
  active: boolean = true;
  current: boolean = true;
  readonly cache: QuestionImageCache = new QuestionImageCache(() => 'image-test-owner');
  readonly loader: ControlledImageLoader = new ControlledImageLoader();
  readonly events: string[] = [];
  readonly image: ManagedQuestionImage = new ManagedQuestionImage(this.loader, (state, status, _value, hit) => {
    this.events.push(`${state}:${status}:${hit}`);
  });

  constructor() { this.image.mount(); }

  load(source: string): Promise<void> {
    return this.image.load({ source, cache: this.cache, isCurrent: () => this.current,
      requireActive: true, isActive: () => this.active });
  }
}

export default function managedQuestionImageTests(): void {
  describe('ManagedQuestionImage', () => {
    it('acquiresCachedPixelsSynchronouslyAndKeepsOneDisplayReference', 0, async () => {
      const f: ImageFixture = new ImageFixture();
      const cached: FakeQuestionImage = new FakeQuestionImage();
      f.cache.remember(FIRST, cached.result, f.cache.version());
      await cached.result.release();
      f.active = false;

      const loaded: Promise<void> = f.load(FIRST);
      expect(f.image.value === cached.result).assertTrue();
      expect(f.image.state).assertEqual('ready');
      expect(f.image.loadedFromNetwork).assertFalse();
      expect(f.loader.sources.length).assertEqual(0);
      expect(f.events.join(',')).assertEqual('ready:0:true');
      await loaded;
      f.cache.clear();
      expect(cached.releaseCalls).assertEqual(0);
      f.image.unmount();
      f.image.unmount();
      expect(f.image.value).assertUndefined();
      expect(f.image.state).assertEqual('idle');
      expect(cached.releaseCalls).assertEqual(1);
    });

    it('remembersNetworkPixelsAndReleasesTheOldDisplayBeforeChangingSource', 0, async () => {
      const f: ImageFixture = new ImageFixture();
      const first: FakeQuestionImage = new FakeQuestionImage();
      const attempt: Promise<void> = f.load(FIRST);
      expect(f.image.state).assertEqual('loading');
      f.loader.pending[0].finish(first);
      await attempt;
      expect(f.image.state).assertEqual('ready');
      expect(f.image.value === first.result).assertTrue();
      expect(f.image.loadedFromNetwork).assertTrue();
      expect(f.events.join(',')).assertEqual('loading:0:false,ready:200:false');
      const cached: QuestionImageResult | undefined = f.cache.acquire(FIRST);
      expect(cached === first.result).assertTrue();
      await cached?.release();
      f.cache.clear();
      expect(first.releaseCalls).assertEqual(0);

      f.active = false;
      await f.load(SECOND);
      expect(first.releaseCalls).assertEqual(1);
      expect(f.image.value).assertUndefined();
      expect(f.image.loadedFromNetwork).assertFalse();
    });

    it('cancelsRepeatedSourceChangesAndReleasesOldResultsWithoutAffectingTheLatestLoad', 0, async () => {
      const f: ImageFixture = new ImageFixture();
      const first: Promise<void> = f.load(FIRST);
      const cancellations: number = f.loader.cancelCalls;
      const second: Promise<void> = f.load(SECOND);
      const third: Promise<void> = f.load(THIRD);
      expect(f.loader.cancelCalls).assertEqual(cancellations + 2);
      expect(f.loader.sources.join(',')).assertEqual([FIRST, SECOND, THIRD].join(','));

      const lateFirst: FakeQuestionImage = new FakeQuestionImage();
      const lateSecond: FakeQuestionImage = new FakeQuestionImage();
      const latest: FakeQuestionImage = new FakeQuestionImage();
      f.loader.pending[1].finish(lateSecond);
      await second;
      expect(f.image.state).assertEqual('loading');
      expect(lateSecond.releaseCalls).assertEqual(1);
      f.loader.pending[2].finish(latest);
      await third;
      f.loader.pending[0].finish(lateFirst);
      await first;
      expect(f.image.value === latest.result).assertTrue();
      expect(lateFirst.releaseCalls).assertEqual(1);
      expect(f.cache.acquire(FIRST)).assertUndefined();
      expect(f.cache.acquire(SECOND)).assertUndefined();
      f.image.clear();
      f.cache.clear();
      expect(latest.releaseCalls).assertEqual(1);
    });

    it('skipsAnInactiveCacheMissAndDiscardsPixelsAfterDeactivation', 0, async () => {
      const f: ImageFixture = new ImageFixture();
      f.active = false;
      await f.load(FIRST);
      expect(f.loader.sources.length).assertEqual(0);
      expect(f.image.state).assertEqual('idle');

      f.active = true;
      const attempt: Promise<void> = f.load(FIRST);
      const late: FakeQuestionImage = new FakeQuestionImage();
      f.active = false;
      f.loader.pending[0].finish(late);
      await attempt;
      expect(late.releaseCalls).assertEqual(1);
      expect(f.image.value).assertUndefined();
      expect(f.cache.acquire(FIRST)).assertUndefined();
    });

    it('rejectsResultsAfterOwnerInvalidationAndAfterTheCacheGenerationChanges', 0, async () => {
      const f: ImageFixture = new ImageFixture();
      const oldOwner: FakeQuestionImage = new FakeQuestionImage();
      const first: Promise<void> = f.load(FIRST);
      f.current = false;
      f.loader.pending[0].finish(oldOwner);
      await first;
      expect(oldOwner.releaseCalls).assertEqual(1);
      expect(f.cache.acquire(FIRST)).assertUndefined();

      f.current = true;
      const staleCache: FakeQuestionImage = new FakeQuestionImage();
      const second: Promise<void> = f.load(SECOND);
      f.cache.clear();
      f.loader.pending[1].finish(staleCache);
      await second;
      expect(staleCache.releaseCalls).assertEqual(1);
      expect(f.image.value).assertUndefined();
      expect(f.cache.acquire(SECOND)).assertUndefined();
    });

    it('releasesAResultThatArrivesAfterUnmount', 0, async () => {
      const f: ImageFixture = new ImageFixture();
      const late: FakeQuestionImage = new FakeQuestionImage();
      const attempt: Promise<void> = f.load(FIRST);
      f.image.unmount();
      f.loader.pending[0].finish(late);
      await attempt;
      await f.load(SECOND);
      expect(f.loader.sources.length).assertEqual(1);
      expect(late.releaseCalls).assertEqual(1);
      expect(f.image.value).assertUndefined();
      expect(f.image.state).assertEqual('idle');
    });

    it('recordsFailureAndIgnoresCancelledRequests', 0, async () => {
      const f: ImageFixture = new ImageFixture();
      const failed: Promise<void> = f.load(FIRST);
      f.loader.pending[0].fail(new QuestionImageFailure(false, 503));
      await failed;
      expect(f.image.state).assertEqual('failed');
      expect(f.image.value).assertUndefined();
      expect(f.events.join(',')).assertEqual('loading:0:false,failed:503:false');

      const cancelled: Promise<void> = f.load(FIRST);
      f.loader.pending[1].fail(new QuestionImageFailure(true));
      await cancelled;
      expect(f.image.state).assertEqual('idle');

      const pending: Promise<void> = f.load(SECOND);
      f.image.cancel();
      f.loader.pending[2].fail(new Error('测试取消后的迟到错误'));
      await pending;
      expect(f.image.state).assertEqual('idle');
      expect(f.events.join(',')).assertEqual('loading:0:false,failed:503:false,loading:0:false,loading:0:false');
    });
  });
}
