import { GameplayClue } from '../../business/GameplayModels';
import { questBgmCoordinate } from '../../business/QuestBgmDock';
import { StarwardBgmControl } from '../../ui/media/StarwardBgmControl';
import { StarwardCombinationLauncher } from './ui/StarwardCombinationLauncher';
import { StarwardFinalDestination } from './ui/StarwardFinalDestination';
import { JourneyDockObstacle, StarwardJourneyLauncher } from '../../ui/primitives/StarwardJourneyLauncher';
import { StarwardNarrativeAttention } from './ui/StarwardNarrativeAttention';
import { StarwardSyncNotice } from '../../ui/primitives/StarwardSyncNotice';
import { AssignmentAtmosphereState } from '../AssignmentAtmosphereState';
import { GameplayViewModel } from '../GameplayViewModel';
import { JourneyNotificationsViewModel } from '../JourneyNotificationsViewModel';
import { GameplayPageCoordinator } from './GameplayPageCoordinator';
import { GameplayPageInputs } from './GameplayPageInputs';
import { attentionInset, destinationBottomInset, foregroundTopInset } from './GameplayScrollCoordinator';

@ComponentV2
export struct GameplayFloatingLayer {
  @Require @Param scene: GameplayPageCoordinator;
  @Require @Param play: GameplayViewModel;
  @Require @Param journey: JourneyNotificationsViewModel;
  @Require @Param atmosphere: AssignmentAtmosphereState;
  @Event openInbox: () => void = () => {};
  @Local private combinationDock: JourneyDockObstacle | null = null;

  private get inputs(): GameplayPageInputs { return this.scene.inputs; }

  private bgmLeft(): number {
    return questBgmCoordinate(this.atmosphere.position.x, this.inputs.viewportWidth, this.inputs.leftInset, this.inputs.rightInset);
  }

  private bgmTop(): number {
    return questBgmCoordinate(this.atmosphere.position.y, this.inputs.viewportHeight, foregroundTopInset(this.inputs),
      this.scene.bgmLayoutBottomInset());
  }

  private measureCombinationDock(area: Area | null): void {
    if (area === null) {
      this.combinationDock = null;
      return;
    }
    const left: number = Number(area.position.x);
    const top: number = Number(area.position.y);
    const width: number = Number(area.width);
    const height: number = Number(area.height);
    if (!Number.isFinite(left) || !Number.isFinite(top) ||
      !Number.isFinite(width) || width <= 0 || !Number.isFinite(height) || height <= 0) { return; }
    const previous: JourneyDockObstacle | null = this.combinationDock;
    if (previous === null || previous.left !== left || previous.top !== top ||
      previous.width !== width || previous.height !== height) {
      this.combinationDock = new JourneyDockObstacle(left, top, width, height);
    }
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (foregroundTopInset(this.inputs) > 0) {
        // 顶端渐隐固定在视口，与阅读内容分开绘制。
        Column().width('100%').height(foregroundTopInset(this.inputs) + 6)
          .linearGradient({ direction: GradientDirection.Bottom,
            colors: [[$r('app.color.canvas'), 0], [Color.Transparent, 1]] })
          .position({ x: 0, y: 0 }).hitTestBehavior(HitTestMode.None)
          .accessibilityLevel('no-hide-descendants')
      }
      if (this.scene.showCombinationLauncher()) {
        StarwardCombinationLauncher({ viewportWidth: this.inputs.viewportWidth, viewportHeight: this.inputs.viewportHeight,
          topInset: foregroundTopInset(this.inputs), bottomInset: this.scene.bgmLayoutBottomInset(),
          bgmLeft: this.scene.showBgmControl() ? this.bgmLeft() : -1,
          bgmTop: this.scene.showBgmControl() ? this.bgmTop() : -1,
          reducedMotion: this.inputs.reducedMotion, open: () => this.scene.dialogs.openLatestCombination(),
          dockChanged: (area: Area | null) => this.measureCombinationDock(area) })
      }
      if (this.scene.showBgmControl()) {
        StarwardBgmControl({ state: this.atmosphere.state, reducedMotion: this.inputs.reducedMotion,
          interactionBlocked: this.scene.gate.imageCoverVisible(),
          viewportWidth: this.inputs.viewportWidth, viewportHeight: this.inputs.viewportHeight,
          topInset: foregroundTopInset(this.inputs), leftInset: this.inputs.leftInset, rightInset: this.inputs.rightInset,
          bottomInset: this.scene.bgmLayoutBottomInset(), savedX: this.atmosphere.position.x, savedY: this.atmosphere.position.y,
          ownerKey: this.inputs.atmosphereOwner, positionCommitted: (owner: string, x: number, y: number) => {
            if (!this.scene.gate.imageCoverVisible() && this.scene.showBgmControl()) { this.atmosphere.rememberPosition(owner, x, y); }
          }, toggle: () => {
            if (!this.scene.gate.imageCoverVisible() && this.scene.showBgmControl()) { this.atmosphere.toggle(this.inputs.atmosphereOwner); }
          } })
      }
      if (this.scene.showJourneyLauncher()) {
        StarwardJourneyLauncher({ entries: this.journey.unreadEntries, unreadCount: this.journey.unreadCount,
          viewportWidth: this.inputs.viewportWidth, viewportHeight: this.inputs.viewportHeight,
          topInset: foregroundTopInset(this.inputs), bottomInset: this.scene.bgmLayoutBottomInset(),
          leftInset: this.inputs.leftInset, rightInset: this.inputs.rightInset, displayFont: this.inputs.displayFont,
          bgmLeft: this.scene.showBgmControl() ? this.bgmLeft() : -1, bgmTop: this.scene.showBgmControl() ? this.bgmTop() : -1,
          combinationDock: this.scene.showCombinationLauncher() ? this.combinationDock : null,
          reducedMotion: this.inputs.reducedMotion, select: (id: string) => this.scene.openManualJourney(id),
          openInbox: () => { if (!this.scene.gate.imageCoverVisible()) { this.openInbox(); } } })
      }
      if (this.scene.clues.attentionClue() !== null) {
        Column() {
          StarwardNarrativeAttention({ clue: this.scene.clues.attentionClue() as GameplayClue,
            showArrow: this.inputs.viewportWidth > 420, reducedMotion: this.inputs.reducedMotion,
            opened: (id: string) => this.scene.clues.openPendingNarrative(id) })
            .constraintSize({ maxWidth: 430 })
            .onAreaChange((_previous: Area, area: Area) => {
              const height: number = Number(area.height);
              if (Number.isFinite(height) && height > 0 && this.scene.clues.attentionHeight !== height) {
                this.scene.clues.attentionHeight = height;
              }
            })
        }.width('100%').height('100%').alignItems(HorizontalAlign.Center).justifyContent(FlexAlign.End)
          .padding({ bottom: attentionInset(this.scene.bgmBottomInset()),
            left: Math.max(16, this.inputs.leftInset), right: Math.max(16, this.inputs.rightInset) })
          .hitTestBehavior(HitTestMode.None)
      }
      if (this.inputs.foreground && this.scene.clues.finalDestination() !== null &&
        this.inputs.viewportWidth - this.inputs.leftInset - this.inputs.rightInset > 28) {
        Column() {
          StarwardFinalDestination({
            panelWidth: Math.min(760, this.inputs.viewportWidth - 28 - this.inputs.leftInset - this.inputs.rightInset),
            displayFont: this.inputs.displayFont, launching: this.scene.clues.destinationLaunching,
            reducedMotion: this.inputs.reducedMotion,
            later: () => {
              this.scene.clues.dismissFinalDestination();
            }, proceed: () => this.scene.clues.openFinalDestination() })
            .onAreaChange((_previous: Area, area: Area) => {
              const height: number = Number(area.height);
              if (height > 0 && Number.isFinite(height) && this.scene.clues.destinationHeight !== height) {
                this.scene.clues.destinationHeight = height;
              }
            })
        }.width('100%').height('100%').justifyContent(FlexAlign.End)
          .padding({ bottom: destinationBottomInset(this.scene.bgmBottomInset()),
            left: this.inputs.leftInset, right: this.inputs.rightInset })
          .hitTestBehavior(HitTestMode.None)
      }
      if (this.inputs.foreground && this.play.syncEpisode > 0 && this.play.syncEpisode !== this.play.dismissedSyncEpisode &&
        this.play.error.length === 0) {
        Column() {
          StarwardSyncNotice({ reducedMotion: this.inputs.reducedMotion, retryMessage: this.play.refreshError,
            retryNodePrefix: 'gameplay-refresh', retryEnabled: this.play.canRefresh(),
            retry: () => { this.scene.refreshQuestion(); },
            dismiss: () => { if (!this.scene.gate.imageCoverVisible()) { this.play.dismissSyncNotice(); } } })
        }.width('100%').align(Alignment.Top).alignItems(HorizontalAlign.Center)
          .padding({ top: this.scene.readingTopInset(),
            left: 16 + this.inputs.leftInset, right: 16 + this.inputs.rightInset })
          .hitTestBehavior(HitTestMode.Transparent)
      }
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }
}
