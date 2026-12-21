import { describe, expect, it } from '@ohos/hypium';
import { dialogInnerPadding, dialogInnerSize, STARWARD_DIALOG_BORDER, STARWARD_DIALOG_FRAME_INSET,
  STARWARD_DIALOG_FRAME_OFFSET, STARWARD_DIALOG_INNER_RADIUS, STARWARD_RADIUS_PANEL } from '../main/ets/ui/core/StarwardRadii';
import { popupSurface, videoPosterFit } from '../main/ets/ui/core/StarwardSurfacePolicy';
import { StarwardImageOrigins } from '../main/ets/ui/media/StarwardImageOrigins';
import { canReleaseImageClip, imageFrameRadius, imagePanLimit, imageShadowOpacity, imageStageHeight,
  mediaPanelTop, mediaPanelWidth, mediaStageLimit,
  imageIslandWidth, IMAGE_SAVE_GAP, MEDIA_ISLAND_HEIGHT, MEDIA_CONTROLS_HEIGHT, MEDIA_HEADER_SPACE } from '../main/ets/ui/media/StarwardMediaLayout';
import { progressRailOffset, ringTextWidth, ringValueWidth, STARWARD_PROGRESS_STEP,
  STARWARD_PROGRESS_CURRENT_SLOT } from '../main/ets/ui/core/StarwardProgressLayout';

export default function starwardVisualsTests(): void {
  describe('StarwardVisualsTests', () => {
    it('releasesOnlyTheCurrentSettledZoomOutsideAPinch', 0, () => {
      expect(canReleaseImageClip(1, 2, 1, false)).assertFalse();
      expect(canReleaseImageClip(2, 2, 1, true)).assertFalse();
      expect(canReleaseImageClip(2, 2, 1.001, false)).assertFalse();
      expect(canReleaseImageClip(2, 2, 3, false)).assertFalse();
      expect(canReleaseImageClip(2, 2, 1, false)).assertTrue();
    });

    it('keepsFullShadowAtHandoffAndFadesItAsTheImageGrows', 0, () => {
      expect(imageShadowOpacity(1)).assertEqual(1);
      expect(imageShadowOpacity(1.25)).assertEqual(0.75);
      expect(imageShadowOpacity(1.75)).assertEqual(0.25);
      expect(imageShadowOpacity(2)).assertEqual(0);
      expect(imageShadowOpacity(4)).assertEqual(0);
    });

    it('limitsPanningToOverflowOfEachFittedAxis', 0, () => {
      expect(imagePanLimit(360, 360, 1)).assertEqual(0);
      expect(imagePanLimit(270, 360, 1.2)).assertEqual(0);
      expect(imagePanLimit(270, 360, 2)).assertEqual(90);
      expect(imagePanLimit(360, 360, 2)).assertEqual(180);
      expect(imagePanLimit(202.5, 360, 4)).assertEqual(225);
      expect(imagePanLimit(40, 360, 4)).assertEqual(0);
    });

    it('fitsTheCornerToTheShorterEdge', 0, () => {
      expect(imageFrameRadius(360, 270)).assertEqual(24);
      expect(imageFrameRadius(64, 360)).assertEqual(16);
      expect(imageFrameRadius(360, 32)).assertEqual(8);
    });

    it('pairsOnlyVisibleOriginsByGroupAndOrdinal', 0, () => {
      const group = new StarwardImageOrigins();
      const other = new StarwardImageOrigins();
      expect(group.transitionId(1)).assertEqual('');
      group.update(1, 0.6);
      group.measure(1, { width: 120, height: 80, position: { x: 0, y: 0 }, globalPosition: { x: 12, y: 200 } });
      const finishOpen = group.begin(1);
      const finishClose = group.begin(1);
      finishOpen();
      expect(group.transitionId(1)).assertEqual(group.id(1));
      expect(group.id(1) === group.id(0)).assertFalse();
      expect(group.id(1) === other.id(1)).assertFalse();
      finishClose();
      expect(group.transitionId(1)).assertEqual('');
      group.update(1, 0);
      group.begin(1);
      expect(group.transitionId(1)).assertEqual('');
    });

    it('requiresMeasuredVisiblePixelsAndRestoresTheSlotWithoutChangingItsBounds', 0, () => {
      const group = new StarwardImageOrigins();
      group.update(0, 1);
      group.begin(0);
      expect(group.opacity(0, false)).assertEqual(1);
      group.measure(0, { width: 120, height: 80, position: { x: 0, y: 0 }, globalPosition: { x: 12, y: 100 } });
      const frame = group.frame(0);
      expect(frame?.radius).assertEqual(16);
      const finish = group.begin(0);
      expect(group.opacity(0, true)).assertEqual(1);
      expect(group.opacity(0, false)).assertEqual(0);
      expect(group.opacity(1, false)).assertEqual(1);
      finish();
      expect(group.opacity(0, false)).assertEqual(0);
      group.release();
      expect(group.frame(0) === frame).assertTrue();
      expect(group.opacity(0, false)).assertEqual(1);
      group.update(0, 0);
      group.begin(0);
      expect(group.opacity(0, false)).assertEqual(1);
    });

    it('handsOffOnlyTheCurrentThumbnailDuringTheLastPartOfTheReturn', 0, () => {
      const group = new StarwardImageOrigins();
      group.measure(0, { width: 120, height: 80, position: { x: 0, y: 0 }, globalPosition: { x: 12, y: 100 } });
      group.update(0, 1);
      const finish = group.begin(0);
      expect(group.handoff(0, false)).assertUndefined();
      group.land();
      expect(group.handoff(0, false)?.delay).assertEqual(180);
      expect(group.handoff(1, false)).assertUndefined();
      expect(group.handoff(0, true)).assertUndefined();
      group.release();
      expect(group.handoff(0, false)).assertUndefined();
      group.begin(0);
      finish();
      expect(group.opacity(0, false)).assertEqual(0);
      expect(group.transitionId(0)).assertEqual(group.id(0));
    });

    it('fitsSquareImagesToTheFrameAndCentersTheControlsWithIt', 0, () => {
      const width: number = mediaPanelWidth(376);
      expect(width).assertEqual(344);
      expect(imageStageHeight(760, width, 1)).assertEqual(344);
      expect(mediaPanelTop(760, width + MEDIA_CONTROLS_HEIGHT)).assertEqual(160);
      expect(mediaPanelWidth(1400)).assertEqual(1100);
    });

    it('centersTheSaveButtonAndControlsWithinThePhonePanel', 0, () => {
      const extra = IMAGE_SAVE_GAP + MEDIA_ISLAND_HEIGHT;
      expect(MEDIA_ISLAND_HEIGHT).assertEqual(52);
      expect(imageIslandWidth(false) + extra).assertEqual(226);
      expect(imageIslandWidth(true) + extra).assertEqual(326);
      expect((mediaPanelWidth(376) - imageIslandWidth(true) - extra) / 2).assertEqual(9);
      expect(mediaPanelWidth(360) >= imageIslandWidth(true) + extra).assertTrue();
    });

    it('keepsTallImagesAndLandscapeVideoClearOfTheHeaderAndInsets', 0, () => {
      const height: number = imageStageHeight(320, 700, 0.5);
      expect(height).assertEqual(146);
      expect(mediaPanelTop(320, height + MEDIA_CONTROLS_HEIGHT)).assertEqual(MEDIA_HEADER_SPACE);
      expect(mediaStageLimit(320, 0)).assertEqual(242);
      expect(mediaStageLimit(0, MEDIA_CONTROLS_HEIGHT)).assertEqual(1);
      expect(imageStageHeight(740, 344, 0.4)).assertEqual(566);
    });

    it('keepsTheFrameConcentricInsideThePanelStroke', 0, () => {
      expect(STARWARD_DIALOG_FRAME_OFFSET).assertEqual(8);
      expect(STARWARD_DIALOG_INNER_RADIUS).assertEqual(16);
      expect(STARWARD_DIALOG_INNER_RADIUS + STARWARD_DIALOG_BORDER + STARWARD_DIALOG_FRAME_INSET)
        .assertEqual(STARWARD_RADIUS_PANEL);
    });

    it('clipsWidthAndMaxHeightInsideBothFrameOffsets', 0, () => {
      expect(dialogInnerSize(348)).assertEqual(332);
      expect(dialogInnerSize(694.5)).assertEqual(678.5);
      expect(dialogInnerSize(16)).assertEqual(0);
      expect(dialogInnerSize(10)).assertEqual(0);
      expect(dialogInnerSize(0)).assertEqual(0);
    });

    it('subtractsTheBezelOnceFromReadingAndActionInsets', 0, () => {
      expect(dialogInnerPadding(348, 24, 44)).assertEqual(16);
      expect(dialogInnerPadding(348, 20, 40)).assertEqual(12);
      expect(dialogInnerPadding(560, 24, 44)).assertEqual(22);
      expect(dialogInnerPadding(960, 24, 40)).assertEqual(32);
      expect(dialogInnerSize(348) - 2 * (dialogInnerPadding(348, 24, 44) + STARWARD_DIALOG_BORDER))
        .assertEqual(298);
    });

    it('usesSolidSurfacesWhenDisabledOrUnknown', 0, () => {
      expect(popupSurface(false, true)).assertEqual('solid');
      expect(popupSurface(false, false)).assertEqual('solid');
      expect(popupSurface(true, undefined)).assertEqual('solid');
      expect(popupSurface(true, false)).assertEqual('blur');
      expect(popupSurface(true, true)).assertEqual('immersive');
    });

    it('cropsOnlyOptionThumbnails', 0, () => {
      expect(videoPosterFit(false)).assertEqual('contain');
      expect(videoPosterFit(true)).assertEqual('cover');
    });

    it('centersProgressWithoutChangingTheOriginalRailWidth', 0, () => {
      expect(STARWARD_PROGRESS_STEP).assertEqual(40);
      expect(STARWARD_PROGRESS_CURRENT_SLOT).assertEqual(46);
      expect(progressRailOffset(12, 0, 320)).assertEqual(0);
      expect(progressRailOffset(12, 6, 320)).assertEqual(112);
      expect(progressRailOffset(12, 11, 320)).assertEqual(184);
      expect(progressRailOffset(12, 11, 504)).assertEqual(0);
      expect(progressRailOffset(1, 0, 376)).assertEqual(0);
      expect(progressRailOffset(0, 0, 0)).assertEqual(0);
    });

    it('reservesTheStrokeAndSideGapsForThreeDigitTotals', 0, () => {
      expect(ringTextWidth(54, 3.5)).assertEqual(41);
      expect(ringTextWidth(62, 3.8)).assertEqual(48.4);
      expect(ringTextWidth(80, 4.5)).assertEqual(65);
      expect(ringTextWidth(0, 3.5)).assertEqual(0);
      const full: number = ringValueWidth(41, 100, 100);
      expect(full > 18 && full < 20).assertTrue();
      expect(ringValueWidth(41, 99, 100) < full).assertTrue();
      expect(ringValueWidth(41, 0, 100) < ringValueWidth(41, 99, 100)).assertTrue();
    });
  });
}
