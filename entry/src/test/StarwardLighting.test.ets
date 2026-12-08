import { describe, expect, it } from '@ohos/hypium';
import { starwardShadowPixels, starwardTextShadowPixels } from '../main/ets/ui/core/StarwardLighting';

export default function starwardLightingTests(): void {
  describe('StarwardLighting', () => {
    it('convertsRadiusAndSignedOffsetsAtDeviceDensity', 0, () => {
      const shadow: ShadowOptions = starwardShadowPixels(
        { radiusVp: 20, offsetXVp: -2, offsetYVp: 6, color: '#708DB4FF', fill: true },
        (vp: number) => vp * 3.5);
      expect(shadow.radius).assertEqual(70);
      expect(shadow.offsetX).assertEqual(-7);
      expect(shadow.offsetY).assertEqual(21);
      expect(shadow.color).assertEqual('#708DB4FF');
      expect(shadow.fill).assertTrue();
    });

    it('defaultsOmittedAndNonfiniteLengthsToZero', 0, () => {
      const shadow: ShadowOptions = starwardShadowPixels(
        { radiusVp: Number.NaN, offsetYVp: Number.POSITIVE_INFINITY }, (vp: number) => vp * 3);
      expect(shadow.radius).assertEqual(0);
      expect(shadow.offsetX).assertEqual(0);
      expect(shadow.offsetY).assertEqual(0);
      expect(shadow.fill).assertFalse();
    });

    it('clampsNegativeRadiusWithoutChangingOffsets', 0, () => {
      const shadow: ShadowOptions = starwardShadowPixels(
        { radiusVp: -5, offsetXVp: 0, offsetYVp: -1.5 }, (vp: number) => vp * 4);
      expect(shadow.radius).assertEqual(0);
      expect(shadow.offsetX).assertEqual(0);
      expect(shadow.offsetY).assertEqual(-6);
    });

    it('convertsTextShadowWithoutEmittingFill', 0, () => {
      const shadow: ShadowOptions = starwardTextShadowPixels(
        { radiusVp: 2.4, offsetXVp: -2, offsetYVp: 1, color: '#66FFFFFF' }, (vp: number) => vp * 3.5);
      expect(shadow.radius).assertEqual(8.4);
      expect(shadow.offsetX).assertEqual(-7);
      expect(shadow.offsetY).assertEqual(3.5);
      expect(shadow.color).assertEqual('#66FFFFFF');
      expect(Object.keys(shadow).includes('fill')).assertFalse();
    });

    it('normalizesInvalidTextShadowLengthsButPreservesExplicitZero', 0, () => {
      const shadow: ShadowOptions = starwardTextShadowPixels(
        { radiusVp: -1, offsetXVp: 0, offsetYVp: Number.NaN }, (vp: number) => vp * 3.5);
      expect(shadow.radius).assertEqual(0);
      expect(shadow.offsetX).assertEqual(0);
      expect(shadow.offsetY).assertEqual(0);
      expect(Object.keys(shadow).includes('fill')).assertFalse();
    });
  });
}
