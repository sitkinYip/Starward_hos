import { LengthMetrics } from '@kit.ArkUI';
import { AppNavigationCoordinator } from '../../app/AppNavigationCoordinator';
import { GameNotification } from '../../business/GameNotification';
import { QUEST_BGM_MARGIN, QUEST_BGM_SIZE, questBgmCoordinate } from '../../business/QuestBgmDock';
import { StarwardAssignmentRequest } from '../../ui/primitives/StarwardAssignmentRequest';
import { StarwardBgmControl } from '../../ui/media/StarwardBgmControl';
import { STARWARD_SESSION_TITLE_HEIGHT, StarwardSessionTitle } from '../../ui/primitives/StarwardGlassHeader';
import { JOURNEY_LAUNCHER_SIZE, StarwardJourneyLauncher } from '../../ui/primitives/StarwardJourneyLauncher';
import { StarwardJourneyNotificationDialog } from '../../ui/primitives/StarwardJourneyNotificationDialog';
import { StarwardQuestMessages } from '../../ui/core/StarwardQuestMessages';
import { StarwardSyncNotice } from '../../ui/primitives/StarwardSyncNotice';
import { AssignmentBrief } from '../AssignmentBrief';
import { GAMEPLAY_MAX_CONTENT_WIDTH, GAMEPLAY_TITLE_MIN_TOP, GAMEPLAY_TITLE_SIDE_GUTTER } from '../GameplayChrome';
import { AppSessionViewModel } from '../AppSessionViewModel';
import { assignmentLevelLabel, assignmentTimeLabel } from './AssignmentLabels';

@ComponentV2
export struct AssignmentBriefSyncNoticeBanner {
  @Require @Param vm: AppSessionViewModel;
  @Require @Param leftInset: number;
  @Require @Param rightInset: number;
  @Require @Param reducedMotion: boolean;

  build() {
    Column() {
      StarwardSyncNotice({ reducedMotion: this.reducedMotion, dismiss: () => this.vm.play.dismissSyncNotice() })
    }.width('100%').alignItems(HorizontalAlign.Center)
      .padding({ left: 16 + this.leftInset, right: 16 + this.rightInset })
      .hitTestBehavior(HitTestMode.Transparent)
  }
}

@ComponentV2
export struct AssignmentBriefPage {
  @Require @Param vm: AppSessionViewModel;
  @Require @Param navigation: AppNavigationCoordinator;
  @Require @Param atmosphereOwner: string;
  @Require @Param topInset: number;
  @Require @Param bottomInset: number;
  @Require @Param leftInset: number;
  @Require @Param rightInset: number;
  @Param displayFont: string = 'sans-serif';
  @Param foreground: boolean = false;
  @Param keyboardVisible: boolean = false;
  @Param avatarCovered: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event openInbox: () => void = () => {};

  private enterBriefing(): void {
    if (this.briefJourneyNote() === null && this.vm.detail.id === this.navigation.assignment.selectedId) {
      void this.vm.enterAssignment(this.navigation.assignment.selectedId);
    }
  }

  private briefJourneyReady(): boolean {
    return !this.vm.play.visible && this.navigation.assignmentDestinationActive() &&
      this.navigation.assignmentAuthorized() && this.vm.detail.status === 'assigned' &&
      this.vm.narrative.route === null && !this.vm.detailBusy && !this.vm.play.starting && !this.vm.play.retryEntry &&
      !this.avatarCovered && !this.keyboardVisible && this.vm.journey.gameplayReady &&
      this.navigation.assignment.briefViewportWidth - this.leftInset - this.rightInset >= 160 &&
      this.navigation.assignment.briefViewportHeight - this.briefJourneyTopInset() >= 120;
  }

  private briefJourneyNote(): GameNotification | null {
    return this.briefJourneyReady() ? this.vm.journey.archivedOnRoute(this.navigation.assignment.selectedId) ??
      this.vm.journey.automaticUnreadOnRoute(this.navigation.assignment.selectedId) : null;
  }

  private briefHeaderTop(): number {
    return Math.max(0, Math.max(GAMEPLAY_TITLE_MIN_TOP, this.topInset) - this.navigation.assignment.briefViewportTop);
  }

  private briefJourneyTopInset(): number {
    return this.briefHeaderTop() + STARWARD_SESSION_TITLE_HEIGHT + 8;
  }

  private showBriefJourneyLauncher(): boolean {
    return this.briefJourneyReady() && this.vm.journey.unreadCount > 0 && this.briefJourneyNote() === null &&
      this.navigation.assignment.briefViewportHeight - this.briefJourneyTopInset() - this.bottomInset >= JOURNEY_LAUNCHER_SIZE + 24;
  }

  private showBriefBgm(): boolean {
    const minimum: number = QUEST_BGM_SIZE + 2 * QUEST_BGM_MARGIN;
    const route = this.navigation.assignment;
    return this.foreground && route.atmosphere.owns(this.atmosphereOwner) && route.atmosphere.trackAvailable &&
      !this.keyboardVisible && route.briefViewportWidth - this.leftInset - this.rightInset >= minimum &&
      route.briefViewportHeight - this.briefJourneyTopInset() - this.bottomInset >= minimum;
  }

  private briefBgmLeft(): number {
    const route = this.navigation.assignment;
    return questBgmCoordinate(route.atmosphere.position.x, route.briefViewportWidth, this.leftInset, this.rightInset);
  }

  private briefBgmTop(): number {
    const route = this.navigation.assignment;
    return questBgmCoordinate(route.atmosphere.position.y, route.briefViewportHeight, this.briefJourneyTopInset(), this.bottomInset);
  }

  private briefScrollClearance(): number {
    const reserve: number = this.showBriefBgm() ? QUEST_BGM_SIZE :
      this.showBriefJourneyLauncher() ? JOURNEY_LAUNCHER_SIZE : 0;
    return 24 + this.bottomInset + reserve;
  }

  private async closeBriefJourneyNote(id: string, retry: boolean): Promise<void> {
    if (this.briefJourneyNote()?.id === id) {
      await this.vm.journey.closeRouteNote(this.navigation.assignment.selectedId, id, retry);
    }
  }

  private measureBriefViewport(area: Area): void {
    const width: number = Number(area.width);
    const height: number = Number(area.height);
    const top: number = Number(area.globalPosition.y);
    if (Number.isFinite(width) && width > 0) { this.navigation.assignment.briefViewportWidth = width; }
    if (Number.isFinite(height) && height > 0) { this.navigation.assignment.briefViewportHeight = height; }
    if (Number.isFinite(top) && top >= 0) { this.navigation.assignment.briefViewportTop = top; }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Scroll() {
        Column({ space: 16 }) {
          if (this.vm.gate === 'home') {
            if (this.vm.detailError.length > 0) {
              StarwardAssignmentRequest({ loadingId: 'briefing-loading', loadingLabel: '正在准备本场冒险…',
                displayFont: this.displayFont, message: this.vm.detailError, retryable: !this.vm.detailBusy,
                reducedMotion: this.reducedMotion,
                motionEnabled: this.navigation.assignmentDestinationActive() && !this.avatarCovered && !this.reducedMotion,
                retry: () => {
                  const id: string = this.navigation.assignment.selectedId;
                  if (id.length > 0) { void this.vm.openAssignment(id); }
                }, returnHome: () => { this.navigation.leaveGameplay(); void this.vm.refresh(); } })
            }
            if (this.vm.detail.id.length > 0) {
              if (this.vm.detail.extraDisplay.length > 0) {
                StarwardQuestMessages({ groupId: 'assignment-extra', items: this.vm.detail.extraDisplay })
              }
              AssignmentBrief({ detail: this.vm.detail, rank: this.vm.player.level.order, now: this.vm.now,
                rankLabel: assignmentLevelLabel(this.vm.detail),
                opensAt: this.vm.detail.startsAt.length > 0 ? assignmentTimeLabel(this.vm.detail.startsAt) : '现在就能出发',
                closesAt: this.vm.detail.endsAt.length > 0 ? assignmentTimeLabel(this.vm.detail.endsAt) : '',
                viewportWidth: this.navigation.assignment.briefViewportWidth, reducedMotion: this.reducedMotion,
                entryAvailable: !this.vm.play.starting && !this.vm.detailBusy && this.briefJourneyNote() === null,
                starting: this.vm.play.starting, retryEntry: this.vm.play.retryEntry, error: this.vm.play.error,
                start: () => this.enterBriefing(), returnHome: () => this.navigation.leaveGameplay() })
            }
          }
        }.width('100%').constraintSize({ maxWidth: 720 + 2 * GAMEPLAY_TITLE_SIDE_GUTTER })
          .alignItems(HorizontalAlign.Center)
          .padding({ left: Math.max(GAMEPLAY_TITLE_SIDE_GUTTER, this.leftInset),
            right: Math.max(GAMEPLAY_TITLE_SIDE_GUTTER, this.rightInset),
            top: this.briefHeaderTop() + STARWARD_SESSION_TITLE_HEIGHT + 14,
            bottom: this.briefScrollClearance() })
      }.id('assignment-brief-scroll').height('100%').width('100%').align(Alignment.Top).scrollBar(BarState.Off)
        .clipContent(ContentClipMode.BOUNDARY)
        .fadingEdge(this.topInset > 0, { fadingEdgeLength: LengthMetrics.vp(this.topInset + 6) })
      if (this.showBriefBgm()) {
        StarwardBgmControl({ state: this.navigation.assignment.atmosphere.state, reducedMotion: this.reducedMotion,
          viewportWidth: this.navigation.assignment.briefViewportWidth,
          viewportHeight: this.navigation.assignment.briefViewportHeight,
          topInset: this.briefJourneyTopInset(), leftInset: this.leftInset, rightInset: this.rightInset,
          bottomInset: this.bottomInset, savedX: this.navigation.assignment.atmosphere.position.x,
          savedY: this.navigation.assignment.atmosphere.position.y,
          ownerKey: this.atmosphereOwner, positionCommitted: (key: string, x: number, y: number) => {
            if (this.showBriefBgm()) { this.navigation.assignment.atmosphere.rememberPosition(key, x, y); }
          }, toggle: () => { if (this.showBriefBgm()) { this.navigation.assignment.atmosphere.toggle(this.atmosphereOwner); } } })
      }
      if (this.showBriefJourneyLauncher()) {
        StarwardJourneyLauncher({ entries: this.vm.journey.unreadEntries, unreadCount: this.vm.journey.unreadCount,
          viewportWidth: this.navigation.assignment.briefViewportWidth,
          viewportHeight: this.navigation.assignment.briefViewportHeight,
          topInset: this.briefJourneyTopInset(), bottomInset: 24 + this.bottomInset,
          leftInset: this.leftInset, rightInset: this.rightInset, displayFont: this.displayFont,
          bgmLeft: this.showBriefBgm() ? this.briefBgmLeft() : -1,
          bgmTop: this.showBriefBgm() ? this.briefBgmTop() : -1,
          reducedMotion: this.reducedMotion, openInbox: () => this.openInbox(), select: (id: string) => {
            if (this.showBriefJourneyLauncher()) { this.vm.journey.openRouteArchive(this.navigation.assignment.selectedId, id); }
          } })
      }
      Column() {
        StarwardSessionTitle({ title: this.vm.detail.title || '场次详情',
          titleId: 'briefing-session-title', backId: 'return-home', backLabel: '返回启程',
          reducedMotion: this.reducedMotion, back: () => {
            if (!this.navigation.assignment.handleJourneyBack(this.vm.play.visible)) { this.navigation.leaveGameplay(); }
          } }).constraintSize({ maxWidth: GAMEPLAY_MAX_CONTENT_WIDTH })
      }.id('assignment-brief-header').width('100%').alignItems(HorizontalAlign.Center)
        .padding({ left: Math.max(GAMEPLAY_TITLE_SIDE_GUTTER, this.leftInset),
          right: Math.max(GAMEPLAY_TITLE_SIDE_GUTTER, this.rightInset), top: this.briefHeaderTop() })
        .hitTestBehavior(HitTestMode.None)
      StarwardJourneyNotificationDialog({ note: this.briefJourneyNote(), playerId: this.vm.player.id,
        active: this.briefJourneyReady(), displayFont: this.displayFont, reducedMotion: this.reducedMotion,
        queuedCount: this.vm.journey.archivedOnRoute(this.navigation.assignment.selectedId) === null ?
          this.vm.journey.unreadCount : 1,
        pending: this.vm.journey.readingId.length > 0,
        error: this.briefJourneyNote()?.id === this.vm.journey.readErrorId ? this.vm.journey.readErrorMessage : '',
        close: (id: string) => { this.closeBriefJourneyNote(id, false); },
        acknowledge: (id: string) => { this.closeBriefJourneyNote(id, true); },
        openInternalLink: (href: string) => {
          if (this.briefJourneyNote() === null || !this.navigation.openJourneyLink(href)) { return false; }
          this.vm.journey.clearRouteArchive();
          return true;
        },
        backHandlerChanged: (handler: (() => boolean) | null) => { this.navigation.assignment.setBriefJourneyBack(handler); },
        playingChanged: (open: boolean) => this.navigation.assignment.atmosphere.setVideo(this.atmosphereOwner, 'briefing', open),
        playbackReady: () => this.navigation.assignment.atmosphere.whenQuiet(this.atmosphereOwner) })
    }.width('100%').height('100%')
      .onAreaChange((_oldArea: Area, area: Area) => this.measureBriefViewport(area))
  }
}
