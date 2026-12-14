import { common } from '@kit.AbilityKit';
import { AppNavigationCoordinator } from '../../app/AppNavigationCoordinator';
import { assignmentBackgroundSource, gameplayBackgroundSource } from '../../business/GameplayBackground';
import { assignmentBgmSource, gameplayBgmSource } from '../../business/GameplayBgm';
import { GameplayPresentation, GameplaySnapshot } from '../../business/GameplayModels';
import { StarwardAssignmentRequest } from '../../ui/primitives/StarwardAssignmentRequest';
import { StarwardCanvasBackdrop } from '../../ui/primitives/StarwardCanvasBackdrop';
import { StarwardCelebrationTone } from '../../ui/primitives/StarwardCelebrationBackdrop';
import { STARWARD_SESSION_TITLE_HEIGHT, StarwardSessionTitle } from '../../ui/primitives/StarwardGlassHeader';
import { StarwardMaterial } from '../../ui/core/StarwardMaterial';
import { StarwardQuestAtmosphere } from '../../ui/primitives/StarwardQuestAtmosphere';
import { StarwardQuestBackground } from '../../ui/primitives/StarwardQuestBackground';
import { AssignmentAtmosphereState } from '../AssignmentAtmosphereState';
import { GAMEPLAY_MAX_CONTENT_WIDTH, GAMEPLAY_TITLE_MIN_TOP, GAMEPLAY_TITLE_SIDE_GUTTER } from '../GameplayChrome';
import { GameplayPage } from '../GameplayPage';
import { GameplayViewModel } from '../GameplayViewModel';
import { JourneyNotificationsViewModel } from '../JourneyNotificationsViewModel';
import { NarrativeViewModel } from '../NarrativeViewModel';
import { AppSessionViewModel } from '../AppSessionViewModel';
import { AssignmentBriefPage } from './AssignmentBriefPage';

/** 简介和答题共用常驻哨兵，按目的页状态协调轮询与媒体。 */
@ComponentV2
export struct AssignmentSynchronization {
  @Require @Param journey: JourneyNotificationsViewModel;
  @Require @Param play: GameplayViewModel;
  @Require @Param narrative: NarrativeViewModel;
  @Require @Param atmosphere: AssignmentAtmosphereState;
  @Require @Param atmosphereOwner: string;
  @Require @Param accountId: string;
  @Require @Param briefingPresentation: GameplayPresentation | null;
  @Require @Param assignmentId: string;
  @Require @Param destinationActive: boolean;
  @Require @Param backgroundPlayback: boolean;
  @Require @Param authorized: boolean;
  @Require @Param assigned: boolean;
  @Event briefingPollingChanged: (id: string) => void = () => {};

  aboutToAppear(): void {
    this.update();
    this.updateAtmosphere();
  }

  aboutToDisappear(): void {
    this.journey.setPolling(false);
    this.briefingPollingChanged('');
    this.atmosphere.release();
  }

  @Monitor('assignmentId', 'destinationActive', 'authorized', 'assigned', 'narrative.route', 'play.visible', 'play.snapshot',
    'play.error', 'play.refreshing')
  private update(): void {
    this.briefingPollingChanged(this.destinationActive && this.narrative.route === null && !this.play.visible ?
      this.assignmentId : '');
    this.journey.setPolling(this.destinationActive && this.authorized && this.narrative.route === null &&
      !this.play.refreshing &&
      (this.play.visible ? this.play.snapshot?.detail.id === this.assignmentId &&
        this.play.snapshot?.detail.status !== 'cancelled' && this.play.error.length === 0 : this.assigned));
  }

  @Monitor('assignmentId', 'destinationActive', 'backgroundPlayback', 'authorized', 'assigned', 'accountId',
    'atmosphereOwner', 'briefingPresentation', 'narrative.route', 'play.visible', 'play.snapshot', 'play.error', 'play.activeIndex')
  private updateAtmosphere(): void {
    if (!this.authorized) { this.atmosphere.release(); return; }
    const foreground: boolean = this.destinationActive && this.narrative.route === null;
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (this.play.visible) {
      const snapshot: GameplaySnapshot | null = this.play.snapshot;
      if (snapshot === null || snapshot.detail.id !== this.assignmentId || snapshot.detail.player !== this.accountId ||
        (snapshot.detail.status !== 'active' && snapshot.detail.status !== 'completed') || this.play.error.length > 0) {
        this.atmosphere.release();
        return;
      }
      const level = this.play.currentLevel();
      this.atmosphere.update(context, this.atmosphereOwner, this.accountId, gameplayBackgroundSource(snapshot, level),
        gameplayBgmSource(snapshot, level), foreground, this.backgroundPlayback);
    } else if (this.assigned && this.briefingPresentation !== null) {
      this.atmosphere.update(context, this.atmosphereOwner, this.accountId,
        assignmentBackgroundSource(this.briefingPresentation), assignmentBgmSource(this.briefingPresentation), foreground);
    } else {
      this.atmosphere.release();
    }
  }

  build() {
    Column() {}.width(0).height(0).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
  }
}

@ComponentV2
export struct AssignmentDestination {
  @Require @Param vm: AppSessionViewModel;
  @Require @Param navigation: AppNavigationCoordinator;
  @Require @Param revision: Object;
  @Require @Param topInset: number;
  @Require @Param bottomInset: number;
  @Require @Param leftInset: number;
  @Require @Param rightInset: number;
  @Param displayFont: string = 'sans-serif';
  @Param foreground: boolean = false;
  @Param privacyAllowed: boolean = false;
  @Param windowHeight: number = 0;
  @Param keyboardVisible: boolean = false;
  @Param avatarCovered: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param answerHapticsEnabled: boolean = true;
  @Event openInbox: () => void = () => {};

  @Builder
  private assignmentBackdrop(owner: string) {
    if (this.foreground && this.vm.narrative.route === null && this.navigation.assignment.atmosphere.owns(owner)) {
      if (this.navigation.assignment.atmosphere.background.length > 0) {
        StarwardQuestBackground({ source: this.navigation.assignment.atmosphere.background, ownerKey: owner,
          sourceIsCurrent: (key: string, source: string) => this.navigation.assignment.atmosphere.owns(key) &&
            source === this.navigation.assignment.atmosphere.background,
          imageCache: this.navigation.assignment.atmosphere.imageCache,
          retryRevision: this.navigation.assignment.atmosphere.backgroundRetryRevision })
      }
      StarwardQuestAtmosphere({ reducedMotion: this.reducedMotion })
    }
  }

  private assignmentFirstLoading(): boolean {
    return this.vm.gate === 'home' && !this.vm.play.visible && this.vm.detailBusy &&
      this.vm.detail.id.length === 0 && this.vm.detailError.length === 0;
  }

  private gameplayTitleText(): string {
    return this.vm.play.visible && this.vm.play.error.length === 0 ? this.vm.play.snapshot?.detail.title ?? '' : '';
  }

  private gameplayTitleTop(): number { return Math.max(GAMEPLAY_TITLE_MIN_TOP, this.topInset); }

  @Builder
  private gameplayTitle() {
    Column() {
      Row() {
        StarwardSessionTitle({ title: this.gameplayTitleText(), backId: 'gameplay-title-back',
          titleId: 'gameplay-session-title', inNavigationTitle: true, reducedMotion: this.reducedMotion,
          back: () => {
            if (!this.navigation.assignment.handleJourneyBack(this.vm.play.visible)) { this.navigation.leaveGameplay(); }
          } })
      }.width('100%').constraintSize({ maxWidth: GAMEPLAY_MAX_CONTENT_WIDTH }).hitTestBehavior(HitTestMode.Transparent)
    }.id('gameplay-floating-title').width('100%').alignItems(HorizontalAlign.Center)
      .padding({ top: this.gameplayTitleTop(), left: Math.max(GAMEPLAY_TITLE_SIDE_GUTTER, this.leftInset),
        right: Math.max(GAMEPLAY_TITLE_SIDE_GUTTER, this.rightInset) })
  }

  @Builder
  private canvasBackdrop() {
    StarwardCanvasBackdrop()
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Top }) {
        if (!this.assignmentFirstLoading()) {
          this.assignmentBackdrop(this.navigation.assignment.atmosphereOwner(this.vm.player.id, this.revision))
        }
        if (this.assignmentFirstLoading()) {
          StarwardAssignmentRequest({ loadingId: 'briefing-loading', loadingLabel: '正在准备本场冒险…', fullScreen: true,
            topInset: this.topInset, bottomInset: this.bottomInset, reducedMotion: this.reducedMotion,
            motionEnabled: this.foreground && !this.avatarCovered && !this.reducedMotion })
        } else if (this.vm.play.visible) {
          GameplayPage({ play: this.vm.play, journey: this.vm.journey, autoNextDelay: 1500,
            answerHapticsEnabled: this.answerHapticsEnabled,
            openInbox: () => this.openInbox(),
            atmosphere: this.navigation.assignment.atmosphere,
            atmosphereOwner: this.navigation.assignment.atmosphereOwner(this.vm.player.id, this.revision),
            playerId: this.vm.gate === 'home' ? this.vm.player.id : '',
            displayFont: this.displayFont, bottomClearance: 24 + this.bottomInset,
            statusInset: this.topInset,
            leftInset: this.leftInset, rightInset: this.rightInset,
            windowHeight: this.windowHeight, keyboardVisible: this.keyboardVisible, reducedMotion: this.reducedMotion,
            narrativeCovered: this.vm.narrative.route !== null, accountCovered: this.avatarCovered,
            minigameAccess: this.navigation.assignment.gameplayDestinationShown && this.privacyAllowed &&
              !this.vm.securityUnconfirmed,
            journeyPollingAllowed: this.navigation.assignment.gameplayDestinationShown && this.vm.gate === 'home' &&
              !this.vm.securityUnconfirmed,
            openJourneyLink: (href: string) => this.navigation.openJourneyLink(href),
            journeyBackHandlerChanged: (handler: (() => boolean) | null) => {
              this.navigation.assignment.setGameplayJourneyBack(handler);
            },
            titleVisibilityChanged: (hidden: boolean, covered: boolean) => {
              if (this.revision === this.navigation.assignment.assignmentDestinationRevision) {
                this.navigation.assignment.gameplayTitleHidden = hidden;
                this.navigation.assignment.gameplayTitleCovered = covered;
              }
            },
            profilePollingChanged: (active: boolean) => { this.vm.setGameplayPlayerPolling(active); },
            openNarrative: (assignmentId: string, contentId: string) =>
              this.navigation.openFinaleNarrative(assignmentId, contentId),
            openNarrativeClue: (assignmentId: string, clueId: string, contentId: string) =>
              this.navigation.openQuestClue(assignmentId, clueId, contentId),
            celebrationBackdropChanged: (tone: StarwardCelebrationTone) => {
              if (this.revision === this.navigation.assignment.assignmentDestinationRevision) {
                this.navigation.assignment.celebrationTone = tone;
              }
            },
            leave: () => this.navigation.leaveGameplay() })
        } else {
          AssignmentBriefPage({ vm: this.vm, navigation: this.navigation,
            atmosphereOwner: this.navigation.assignment.atmosphereOwner(this.vm.player.id, this.revision),
            displayFont: this.displayFont, foreground: this.foreground, keyboardVisible: this.keyboardVisible,
            avatarCovered: this.avatarCovered, reducedMotion: this.reducedMotion, topInset: this.topInset,
            bottomInset: this.bottomInset, leftInset: this.leftInset, rightInset: this.rightInset,
            openInbox: () => this.openInbox() })
        }
      }.width('100%').height('100%')
    }.systemTransition(this.reducedMotion ? NavigationSystemTransitionType.NONE : NavigationSystemTransitionType.FADE)
      .title({ builder: this.gameplayTitle, height: this.gameplayTitleTop() + STARWARD_SESSION_TITLE_HEIGHT },
        StarwardMaterial.overlayTitleOptions())
      .hideTitleBar(this.navigation.assignment.gameplayTitleHidden || this.navigation.assignment.gameplayTitleCovered ||
        this.gameplayTitleText().length === 0,
        !this.navigation.assignment.gameplayTitleCovered && !this.reducedMotion)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP])
      .hideBackButton(true).backgroundColor($r('app.color.canvas')).background(this.canvasBackdrop())
      .onBackPressed(() => this.revision === this.navigation.assignment.assignmentDestinationRevision &&
        this.navigation.assignment.handleJourneyBack(this.vm.play.visible))
      .onShown((reason: VisibilityChangeReason) => {
        const route = this.navigation.assignment;
        if (this.revision === route.assignmentDestinationRevision && reason === VisibilityChangeReason.TRANSITION) {
          route.gameplayDestinationShown = true;
        }
      })
      .onHidden((reason: VisibilityChangeReason) => {
        // 剧情覆盖时保留场次媒体所有权，只暂停配乐。
        const route = this.navigation.assignment;
        if (this.revision !== route.assignmentDestinationRevision || reason !== VisibilityChangeReason.TRANSITION) { return; }
        route.gameplayDestinationShown = false;
        if (this.vm.narrative.route === null) { route.atmosphere.release(); } else { route.atmosphere.suspend(); }
        this.vm.stopBriefingSync();
        this.vm.journey.setPolling(false);
        this.vm.journey.clearRouteArchive();
      })
  }
}
