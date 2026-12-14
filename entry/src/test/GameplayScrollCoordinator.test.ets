import { describe, expect, it } from '@ohos/hypium';
import { GameplayPageInputs } from '../main/ets/features/gameplay/GameplayPageInputs';
import { celebrationMotionAllowed, celebrationMotionMode } from '../main/ets/ui/primitives/StarwardCelebrationLight';
import { attentionInset, bgmLayoutBottomInset, celebrationNoticeWidth, clueDialogHeight, clueDialogWidth,
  composerClearance, composerInset, destinationBottomInset, dockBottomMargin, foregroundTopInset,
  GameplayFloatingClearance, GameplayScrollCoordinator, readingGutter, readingSidePadding,
  readingTopInset, safeBottom, scrollBottomClearance, titleTopInset } from '../main/ets/features/gameplay/GameplayScrollCoordinator';

class ScrollFixture {
  offset: number = 0;
  scrolls: string[] = [];
  readonly coordinator: GameplayScrollCoordinator = new GameplayScrollCoordinator({
    offset: () => this.offset,
    scrollTo: (offset: number, animated: boolean) => {
      this.offset = offset;
      this.scrolls.push(`${offset}:${animated}`);
    }
  });

  scroll(offset: number, focused: boolean = false, keyboard: boolean = false): void {
    this.offset = offset;
    this.coordinator.syncTitle(focused, keyboard);
  }
}

async function afterScheduledPosition(): Promise<void> {
  await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 0); });
}

function readingArea(y: number, height: number): Area {
  return { width: 320, height, position: { x: 0, y }, globalPosition: { x: 0, y } };
}

export default function gameplayScrollCoordinatorTests(): void {
  describe('GameplayScrollCoordinator', () => {
    it('usesTheFullWindowForDialogsWhileTheKeyboardResizesTheViewport', 0, () => {
      const inputs = new GameplayPageInputs();
      inputs.windowHeight = 800;
      inputs.viewportHeight = 490;
      inputs.viewportTop = 4;
      inputs.statusInset = 30;
      inputs.bottomClearance = 48;
      inputs.keyboardVisible = true;
      expect(clueDialogHeight(inputs)).assertEqual(698);
      inputs.keyboardVisible = false;
      expect(clueDialogHeight(inputs)).assertEqual(698);
      inputs.viewportHeight = 800;
      expect(clueDialogHeight(inputs)).assertEqual(698);
      inputs.windowHeight = 740;
      expect(clueDialogHeight(inputs)).assertEqual(638);
    });

    it('fallsBackToTheMeasuredViewportBeforeTheWindowSizeIsAvailable', 0, () => {
      const inputs = new GameplayPageInputs();
      inputs.viewportHeight = 490;
      inputs.viewportTop = 4;
      inputs.statusInset = 30;
      inputs.bottomClearance = 48;
      expect(inputs.windowHeight).assertEqual(0);
      expect(clueDialogHeight(inputs)).assertEqual(392);
    });

    it('usesTheFullSafeViewportWidthForCelebrations', 0, () => {
      const inputs = new GameplayPageInputs();
      expect(celebrationNoticeWidth(inputs)).assertEqual(0);
      inputs.viewportWidth = 376;
      expect(celebrationNoticeWidth(inputs)).assertEqual(376);
      inputs.viewportWidth = 900;
      inputs.leftInset = 30;
      inputs.rightInset = 12;
      expect(celebrationNoticeWidth(inputs)).assertEqual(858);
    });

    it('retainsCelebrationGeometryAcrossImeResizeAndAsymmetricSafeInsets', 0, () => {
      const inputs = new GameplayPageInputs();
      inputs.viewportWidth = 388;
      inputs.leftInset = 18;
      inputs.rightInset = 10;
      inputs.viewportHeight = 490;
      inputs.windowHeight = 810;
      inputs.statusInset = 36;
      inputs.bottomClearance = 40;
      inputs.keyboardVisible = true;
      expect(celebrationNoticeWidth(inputs)).assertEqual(360);
      expect(clueDialogHeight(inputs)).assertEqual(710);
      inputs.keyboardVisible = false;
      inputs.viewportHeight = 798;
      expect(celebrationNoticeWidth(inputs)).assertEqual(360);
      expect(clueDialogHeight(inputs)).assertEqual(710);
    });

    it('mountsCelebrationMotionOnlyInForegroundAndWithinTheVisibleArea', 0, () => {
      expect(celebrationMotionMode(celebrationMotionAllowed(true, false), true, true)).assertEqual(2);
      expect(celebrationMotionMode(celebrationMotionAllowed(true, false), true, false)).assertEqual(1);
      expect(celebrationMotionMode(celebrationMotionAllowed(true, false), false, true)).assertEqual(0);
      expect(celebrationMotionMode(celebrationMotionAllowed(false, false), true, true)).assertEqual(0);
      expect(celebrationMotionMode(celebrationMotionAllowed(true, true), true, false)).assertEqual(0);
    });

    it('usesTheOriginalTitleOffsetAndMomentumThresholds', 0, () => {
      const f = new ScrollFixture();
      f.scroll(16);
      expect(f.coordinator.titleHidden).assertFalse();
      f.scroll(55);
      expect(f.coordinator.titleHidden).assertFalse();
      f.scroll(56);
      expect(f.coordinator.titleHidden).assertTrue();
      f.scroll(51);
      expect(f.coordinator.titleHidden).assertTrue();
      f.scroll(50);
      expect(f.coordinator.titleHidden).assertFalse();
      f.scroll(59);
      expect(f.coordinator.titleHidden).assertFalse();
      f.scroll(60);
      expect(f.coordinator.titleHidden).assertTrue();
      f.scroll(16);
      expect(f.coordinator.titleHidden).assertFalse();
    });

    it('showsTheTitleForFocusKeyboardAndPendingQuestionPosition', 0, () => {
      const f = new ScrollFixture();
      f.scroll(96, true);
      expect(f.coordinator.titleHidden).assertFalse();
      f.scroll(134, false, true);
      expect(f.coordinator.titleHidden).assertFalse();
      f.scroll(180);
      expect(f.coordinator.titleHidden).assertTrue();
      f.coordinator.trackQuestionPosition('level-1');
      f.scroll(198);
      expect(f.coordinator.titleHidden).assertFalse();
    });

    it('positionsOnlyAfterCurrentSwiperSettlesAndCoversClear', 0, async () => {
      const f = new ScrollFixture();
      const scroll: GameplayScrollCoordinator = f.coordinator;
      let visible: boolean = false;
      let owner: string = 'account:assignment:level1';
      let interaction: boolean = false;
      const ready = (): boolean => scroll.questionPositionReady(owner, true, visible ? 700 : 0, interaction);
      f.offset = 120;
      scroll.trackQuestionPosition(owner);
      scroll.scheduleQuestionPosition(ready, () => owner);
      expect(ready()).assertFalse();
      visible = true;
      interaction = true;
      scroll.questionSwiperSettled('level0', 'level1', owner);
      expect(ready()).assertFalse();
      scroll.questionSwiperSettled('level1', 'level1', owner);
      expect(ready()).assertTrue();
      scroll.scheduleQuestionPosition(ready, () => owner);
      interaction = false;
      await afterScheduledPosition();
      expect(f.scrolls.length).assertEqual(0);
      interaction = true;
      scroll.scheduleQuestionPosition(ready, () => owner);
      scroll.scheduleQuestionPosition(ready, () => owner);
      await afterScheduledPosition();
      expect(f.scrolls.join(',')).assertEqual('0:false');
      expect(ready()).assertFalse();
      owner = 'account:assignment:level2';
      scroll.trackQuestionPosition(owner);
      expect(scroll.composerRevealOwner).assertEqual(owner);
      expect(ready()).assertFalse();
    });

    it('rechecksOwnerAndCancelsScheduledScrollOnDisappear', 0, async () => {
      const f = new ScrollFixture();
      const scroll: GameplayScrollCoordinator = f.coordinator;
      let owner: string = 'level-1';
      const ready = (): boolean => scroll.questionPositionReady(owner, false, 700, true);
      f.offset = 80;
      scroll.trackQuestionPosition(owner);
      scroll.scheduleQuestionPosition(ready, () => owner);
      owner = 'level-2';
      await afterScheduledPosition();
      expect(f.scrolls.length).assertEqual(0);
      scroll.trackQuestionPosition(owner);
      scroll.scheduleQuestionPosition(ready, () => owner);
      scroll.resetForDisappear();
      await afterScheduledPosition();
      expect(f.scrolls.length).assertEqual(0);
    });

    it('showsPenaltyOnlyWhenItsBottomScrollsAboveTheReadingViewport', 0, async () => {
      const f = new ScrollFixture();
      const scroll: GameplayScrollCoordinator = f.coordinator;
      const owner: string = 'account:assignment:question';
      scroll.trackQuestionPosition(owner);
      scroll.scheduleQuestionPosition(() => true, () => owner);
      await afterScheduledPosition();
      scroll.measureQuestionCard(owner, readingArea(108, 1750));
      scroll.measurePenalty(owner, 'cooldown', readingArea(156, 46), 36);
      expect(scroll.penaltyFloating(owner, 'cooldown')).assertFalse();
      f.offset = 165;
      scroll.syncPenaltyVisibility(36);
      expect(scroll.penaltyFloating(owner, 'cooldown')).assertFalse();
      f.offset = 166;
      scroll.syncPenaltyVisibility(36);
      expect(scroll.penaltyFloating(owner, 'cooldown')).assertTrue();
      scroll.returnToQuestionTop(owner, 'cooldown', 92, false);
      expect(f.scrolls.join(',')).assertEqual('16:true');
      scroll.syncPenaltyVisibility(88);
      expect(scroll.penaltyFloating(owner, 'cooldown')).assertFalse();
    });

    it('ignoresStalePenaltyMeasurementsAndActionsWhenOwnerOrStateChanges', 0, async () => {
      const f = new ScrollFixture();
      const scroll: GameplayScrollCoordinator = f.coordinator;
      const previous: string = 'old:assignment:question';
      const owner: string = 'new:assignment:question';
      scroll.trackQuestionPosition(previous);
      scroll.trackQuestionPosition(owner);
      scroll.scheduleQuestionPosition(() => true, () => owner);
      await afterScheduledPosition();
      f.offset = 600;
      scroll.measurePenalty(previous, 'cooldown', readingArea(-200, 46), 36);
      expect(scroll.penaltyFloating(previous, 'cooldown')).assertFalse();
      scroll.measureQuestionCard(owner, readingArea(-200, 1750));
      scroll.measurePenalty(owner, 'cooldown', readingArea(-140, 46), 36);
      expect(scroll.penaltyFloating(owner, 'cooldown')).assertTrue();
      scroll.resetPenaltyKind(owner, 'locked');
      expect(scroll.penaltyFloating(owner, 'cooldown')).assertFalse();
      expect(scroll.penaltyFloating(owner, 'locked')).assertFalse();
      scroll.returnToQuestionTop(owner, 'cooldown', 92, false);
      expect(f.scrolls.length).assertEqual(0);
      scroll.measurePenalty(owner, 'locked', readingArea(-130, 46), 36);
      expect(scroll.penaltyFloating(owner, 'locked')).assertTrue();
      scroll.returnToQuestionTop(owner, 'locked', 92, true);
      expect(f.scrolls.join(',')).assertEqual('308:false');
      scroll.resetForDisappear();
      expect(scroll.penaltyFloating(owner, 'locked')).assertFalse();
    });

    it('keepsSafeAreasAndFloatingControlsInTheOriginalCoordinateSpace', 0, () => {
      const inputs = new GameplayPageInputs();
      inputs.viewportWidth = 376;
      inputs.viewportHeight = 700;
      inputs.viewportTop = 4;
      inputs.statusInset = 30;
      inputs.bottomClearance = 48;
      inputs.leftInset = 22;
      expect(foregroundTopInset(inputs)).assertEqual(26);
      expect(titleTopInset(inputs)).assertEqual(26);
      expect(readingTopInset(inputs, false)).assertEqual(26);
      expect(readingTopInset(inputs, true)).assertEqual(92);
      expect(readingGutter(621, 0)).assertEqual(20);
      expect(readingSidePadding(inputs).left).assertEqual(22);
      expect(readingSidePadding(inputs).right).assertEqual(14);
      expect(clueDialogWidth(inputs)).assertEqual(314);
      expect(clueDialogHeight(inputs)).assertEqual(602);
      expect(safeBottom(inputs)).assertEqual(24);
      expect(composerInset(inputs)).assertEqual(24);
      expect(dockBottomMargin(inputs, 4)).assertEqual(20);
      expect(composerClearance(inputs, true, 58, 4)).assertEqual(88);
      expect(composerClearance(inputs, false, 58, 4)).assertEqual(36);
      inputs.keyboardVisible = true;
      expect(safeBottom(inputs)).assertEqual(0);
      expect(composerInset(inputs)).assertEqual(8);
      expect(composerClearance(inputs, true, 50, 0)).assertEqual(68);
      const floating: GameplayFloatingClearance = {
        destination: false, destinationHeight: 50, attention: false, attentionReserved: false, attentionHeight: 80
      };
      expect(scrollBottomClearance(88, 56, floating)).assertEqual(156);
      expect(attentionInset(88)).assertEqual(96);
      floating.attentionReserved = true;
      expect(scrollBottomClearance(88, 56, floating)).assertEqual(244);
      expect(bgmLayoutBottomInset(88, floating)).assertEqual(88);
      floating.attention = true;
      expect(bgmLayoutBottomInset(88, floating)).assertEqual(186);
      floating.destination = true;
      expect(destinationBottomInset(88)).assertEqual(102);
      expect(bgmLayoutBottomInset(88, floating)).assertEqual(162);
      expect(scrollBottomClearance(88, 56, floating)).assertEqual(220);
    });
  });
}
