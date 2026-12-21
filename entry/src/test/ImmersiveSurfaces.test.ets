import { describe, expect, it } from '@ohos/hypium';
import { ImmersiveSurfaces, ImmersiveSurfaceTone } from '../main/ets/platform/window/ImmersiveSurfaces';

export default function immersiveSurfacesTests(): void {
  describe('ImmersiveSurfacesTests', () => {
    it('overlappingDarkSurfacesRequireTheLastLeaseAndIgnoreRepeatedRelease', 0, () => {
      ImmersiveSurfaces.reset();
      const states: boolean[] = [];
      const unsubscribe: () => void = ImmersiveSurfaces.subscribe((tone: ImmersiveSurfaceTone | undefined): void => {
        states.push(tone === 'dark');
      });
      let first: number = 0;
      let second: number = 0;
      try {
        expect(states.length).assertEqual(1);
        expect(states[0]).assertFalse();
        first = ImmersiveSurfaces.acquire('dark');
        second = ImmersiveSurfaces.acquire('dark');
        expect(second > first).assertTrue();
        expect(states.length).assertEqual(2);
        expect(states[1]).assertTrue();
        ImmersiveSurfaces.release(first);
        ImmersiveSurfaces.release(first);
        expect(states.length).assertEqual(2);
        ImmersiveSurfaces.release(second);
        ImmersiveSurfaces.release(second);
        expect(states.length).assertEqual(3);
        expect(states[2]).assertFalse();
      } finally {
        unsubscribe();
        ImmersiveSurfaces.release(first);
        ImmersiveSurfaces.release(second);
        ImmersiveSurfaces.reset();
      }
    });

    it('windowResetInvalidatesOldIdsWithoutReusingThemOrReleasingTheNewSurface', 0, () => {
      ImmersiveSurfaces.reset();
      const old: number = ImmersiveSurfaces.acquire('dark');
      ImmersiveSurfaces.reset();
      const states: boolean[] = [];
      const unsubscribe: () => void = ImmersiveSurfaces.subscribe((tone: ImmersiveSurfaceTone | undefined): void => {
        states.push(tone === 'dark');
      });
      let current: number = 0;
      try {
        expect(states.length).assertEqual(1);
        expect(states[0]).assertFalse();
        current = ImmersiveSurfaces.acquire('dark');
        expect(current > old).assertTrue();
        expect(states.length).assertEqual(2);
        expect(states[1]).assertTrue();
        ImmersiveSurfaces.release(old);
        ImmersiveSurfaces.release(old);
        expect(states.length).assertEqual(2);
        ImmersiveSurfaces.release(current);
        expect(states.length).assertEqual(3);
        expect(states[2]).assertFalse();
      } finally {
        unsubscribe();
        ImmersiveSurfaces.release(old);
        ImmersiveSurfaces.release(current);
        ImmersiveSurfaces.reset();
      }
    });

    it('newSubscriberImmediatelyObservesTheActiveSurfaceAndUnsubscribeIsIdempotent', 0, () => {
      ImmersiveSurfaces.reset();
      const active: number = ImmersiveSurfaces.acquire('dark');
      const states: boolean[] = [];
      const unsubscribe: () => void = ImmersiveSurfaces.subscribe((tone: ImmersiveSurfaceTone | undefined): void => {
        states.push(tone === 'dark');
      });
      try {
        expect(states.length).assertEqual(1);
        expect(states[0]).assertTrue();
        unsubscribe();
        unsubscribe();
        ImmersiveSurfaces.release(active);
        expect(states.length).assertEqual(1);
      } finally {
        unsubscribe();
        ImmersiveSurfaces.release(active);
        ImmersiveSurfaces.reset();
      }
    });

    it('restoresLightReadingSurfaceAfterDarkOverlayThenReturnsToTheTheme', 0, () => {
      ImmersiveSurfaces.reset();
      const states: string[] = [];
      const unsubscribe: () => void = ImmersiveSurfaces.subscribe((tone: ImmersiveSurfaceTone | undefined): void => {
        states.push(tone ?? 'theme');
      });
      try {
        const reading: number = ImmersiveSurfaces.acquire('light');
        const overlay: number = ImmersiveSurfaces.acquire('dark');
        ImmersiveSurfaces.release(overlay);
        ImmersiveSurfaces.release(reading);
        expect(states.join(',')).assertEqual('theme,light,dark,light,theme');
      } finally {
        unsubscribe();
        ImmersiveSurfaces.reset();
      }
    });
  });
}
