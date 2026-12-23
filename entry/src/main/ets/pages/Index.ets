import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppShellCoordinator } from '../app/AppShellCoordinator';
import { environmentLabel } from '../app/AppShellServices';
import { JourneyUnreadEvents } from '../app/JourneyUnreadEvents';
import { AvatarImage, AvatarUpload } from '../business/Models';
import { StarLetterEntry } from '../business/StarLetters';
import { createAppSessionViewModel } from '../features/createAppSessionViewModel';
import { AssignmentBriefSyncNoticeBanner } from '../features/lobby/AssignmentBriefPage';
import { AssignmentDestination, AssignmentSynchronization } from '../features/lobby/AssignmentDestination';
import { LobbyPage, LobbySyncNoticeBanner } from '../features/lobby/LobbyPage';
import { NarrativeDestination } from '../features/NarrativeDestination';
import { moveDateCard } from '../features/milestones/DateMotion';
import { MilestonePage } from '../features/milestones/MilestonePage';
import { ProfilePage } from '../features/ProfilePage';
import { ProgressWatchPage } from '../features/ProgressWatchPage';
import { RewardsPage } from '../features/RewardsPage';
import { AUTH_TITLE_HEIGHT, AuthPage, AuthPrivacyBackdrop, AuthSessionStatus, AuthTitle,
  authTitleVisible } from '../features/session/AuthPage';
import { SettingsPage } from '../features/SettingsPage';
import { StarLettersPage } from '../features/StarLettersPage';
import { StarwardPushOnboarding } from '../features/StarwardPushOnboarding';
import { AppEnvironment } from '../platform/AppEnvironment';
import { AppTheme, StarwardResolvedTheme } from '../platform/window/AppTheme';
import { safeBottomInset, safeLeftInset, safeRightInset, safeTopInset } from '../ui/core/SafeAreaInsets';
import { StarwardAccountSheet } from '../ui/primitives/StarwardAccountSheet';
import { StarwardAvatarCrop } from '../features/passport/StarwardAvatarCrop';
import { StarwardCanvasBackdrop } from '../ui/primitives/StarwardCanvasBackdrop';
import { StarwardCelebrationBackdrop } from '../ui/primitives/StarwardCelebrationBackdrop';
import { StarwardGlassBackdrop, StarwardModalBackdropState } from '../ui/primitives/StarwardGlassBackdrop';
import { STARWARD_GLASS_DIALOG_FADE } from '../ui/primitives/StarwardGlassDialog';
import { StarwardHomeLetterDialog } from '../ui/primitives/StarwardHomeLetterDialog';
import { StarwardKeyboard } from '../ui/core/StarwardKeyboard';
import { StarwardMaterial, StarwardTitleSurface } from '../ui/core/StarwardMaterial';
import { StarwardPrivacySheet } from '../ui/primitives/StarwardPrivacySheet';
import { STARWARD_RADIUS_CONTROL } from '../ui/core/StarwardRadii';
import { StarwardBottomTabs } from '../ui/primitives/StarwardTabs';
import { StarwardPassportThemePicker, StarwardThemePicker } from '../ui/primitives/StarwardThemePicker';

@Entry
@ComponentV2
struct Index {
  @Provider('starwardModalBackdrop') private modalBackdrop: StarwardModalBackdropState = new StarwardModalBackdropState();
  @Env(ReadonlyEnvKey.WINDOW_AVOID_AREA) private avoidArea: window.UIEnvWindowAvoidAreaInfoVP;
  @Env(ReadonlyEnvKey.WINDOW_SIZE) private windowSize: window.SizeInVP;
  @Local private shell: AppShellCoordinator = new AppShellCoordinator(createAppSessionViewModel());
  @Local private theme: StarwardResolvedTheme = AppTheme.resolved;
  private readonly displayFont: string = 'sans-serif';

  aboutToAppear(): void {
    this.shell.start(this.getUIContext(), (root: boolean) =>
      root ? this.bottomContentClearance() : this.safeBottom() + 12);
  }

  aboutToDisappear(): void { this.shell.stop(); }

  @Monitor('shell.navigation.mainIndex', 'shell.navigation.navigationDepth', 'shell.foreground', 'shell.privacy.allowed',
    'shell.vm.gate', 'shell.vm.player', 'shell.vm.securityBusy', 'shell.vm.securityUnconfirmed', 'shell.narrative.route')
  private rewardsVisibilityChanged(): void { this.shell.rewardsVisibilityChanged(); }

  @Monitor('shell.foreground', 'shell.privacy.allowed', 'shell.vm.gate', 'shell.vm.player',
    'shell.vm.securityBusy', 'shell.vm.securityUnconfirmed', 'shell.narrative.content',
    'shell.vm.detail', 'shell.navigation.assignment.gameplayDestinationShown', 'shell.navigation.assignment.selectedId',
    'shell.narrative.route')
  private wearVisibilityChanged(): void { this.shell.wearVisibilityChanged(); }

  @Monitor('shell.navigation.navigationDepth', 'shell.foreground', 'shell.privacy.allowed', 'shell.vm.gate',
    'shell.vm.securityBusy', 'shell.vm.securityUnconfirmed')
  private lobbyVisibilityChanged(): void { this.shell.lobbyVisibilityChanged(); }

  @Monitor('shell.navigation.mainIndex', 'shell.foreground', 'shell.privacy.allowed', 'shell.vm.gate',
    'shell.vm.securityUnconfirmed', 'shell.vm.securityBusy', 'shell.avatar.showAvatarCrop',
    'shell.navigation.assignment.gameplayDestinationShown')
  private journeyScopeChanged(): void { this.shell.journeyScopeChanged(); }

  @Monitor('shell.vm.gate')
  private gateChanged(): void { this.shell.gateChanged(); }

  @Monitor('shell.vm.busy')
  private authBusyChanged(): void { this.shell.advanceInvite(); }

  @Monitor('shell.vm.securityUnconfirmed', 'shell.vm.securityBusy', 'shell.privacy.allowed')
  private secureRoutesAvailable(): void { this.shell.secureRoutesAvailable(); }

  @Monitor('shell.avatar.showAvatarCrop')
  private cropVisibilityChanged(): void { this.shell.avatar.cropVisibilityChanged(); }

  @Computed
  get unreadAssignmentIds(): string[] { return this.shell.vm.lobbyUnread.assignments(this.shell.vm.items); }

  @Computed
  get unreadRewardIds(): string[] { return this.shell.vm.lobbyUnread.rewards(this.shell.vm.rewards.entries); }

  private closeMilestones(): boolean {
    const navigation = this.shell.navigation;
    if (navigation.topDestination() !== 'milestones') { return false; }
    const dates = this.shell.vm.dates;
    if (dates.draft || !dates.selectedId) { return navigation.closeMilestones(); }
    moveDateCard(this.getUIContext(), this.shell.motion.reduced, false, () => { navigation.closeMilestones(); });
    return true;
  }

  onBackPress(): boolean {
    if (!this.shell.privacy.allowed) { return false; }
    const navigation = this.shell.navigation;
    const vm = this.shell.vm;
    const keyboardHeight: number = Math.max(this.avoidArea.keyboard.bottomRect.height,
      this.avoidArea.keyboard.topRect.height, this.avoidArea.keyboard.leftRect.height, this.avoidArea.keyboard.rightRect.height);
    hilog.info(0x0000, 'StarwardBack', 'keyboard=%{public}s height=%{public}d main=%{public}d depth=%{public}d',
      this.avoidArea.keyboard.visible.toString(), Math.round(keyboardHeight), navigation.mainIndex, navigation.paths.size());
    if (vm.gate === 'signout') { return true; }
    if (this.avoidArea.keyboard.visible && keyboardHeight > 0) {
      StarwardKeyboard.dismiss(this.getUIContext());
      return true;
    }
    if (this.shell.avatar.showAvatarCrop) {
      this.shell.avatar.cancelAvatarCrop();
      return true;
    }
    // 设置和剧情各自消费栈顶，进度订阅保留目的页的返回回调。
    if (this.closeMilestones()) { return true; }
    if (navigation.closeSettings()) { return true; }
    if (navigation.closeNarrative()) { return true; }
    if (navigation.assignment.handleJourneyBack(vm.play.visible)) { return true; }
    if (vm.rewards.selected !== null && navigation.mainIndex === 1) {
      vm.rewards.close();
      return true;
    }
    if (vm.gate === 'home' && navigation.paths.size() === 0 && navigation.mainIndex !== 0) {
      navigation.goMain(0);
      return true;
    }
    if (navigation.paths.size() > 0) {
      navigation.leaveGameplay(false);
    }
    return false;
  }

  @Builder
  private authTitle() {
    if (authTitleVisible(this.shell.vm.gate)) {
      AuthTitle({ preferences: this.shell.preferences, mode: this.shell.vm.mode, reducedMotion: this.shell.motion.reduced,
        topInset: this.safeTop(), leftInset: this.safeLeft(), rightInset: this.safeRight() })
    }
  }

  @Builder
  private rootNavigation() {
    Navigation(this.shell.navigation.paths) {
      if (this.shell.vm.gate === 'home') {
        this.home()
      } else if (authTitleVisible(this.shell.vm.gate)) {
        AuthPage({ vm: this.shell.vm, form: this.shell.auth, invite: this.shell.invite, preferences: this.shell.preferences,
          foreground: this.shell.foreground, reducedMotion: this.shell.motion.reduced,
          topInset: this.safeTop(), bottomInset: this.safeBottom(), leftInset: this.safeLeft(), rightInset: this.safeRight(),
          keyboardVisible: this.keyboardOccupiesViewport(),
          loginAllowed: () => this.shell.authForegroundAllowed() && !this.shell.privacy.restorePending,
          passwordSaveAllowed: () => this.shell.privacy.active && this.shell.authForegroundAllowed(),
          authForegroundAllowed: () => this.shell.authForegroundAllowed(), advanceInvite: () => this.shell.advanceInvite(),
          cancelInvite: () => this.shell.cancelInvite(), signOut: () => this.shell.signOutAndClear(true),
          logout: () => this.shell.logout(),
          openPrivacyPolicy: () => { void this.shell.privacy.openHostedPrivacyPolicy(this.getUIContext()); } })
      } else {
        AuthSessionStatus({ vm: this.shell.vm, invite: this.shell.invite, foreground: this.shell.foreground,
          topInset: this.safeTop(), bottomInset: this.safeBottom(), reducedMotion: this.shell.motion.reduced,
          cancelInvite: () => this.shell.cancelInvite(), signOut: () => this.shell.signOutAndClear(true) })
      }
    }.navDestination(this.destination)
      .mode(this.shell.vm.gate === 'home' ? NavigationMode.Auto : NavigationMode.Stack)
      .navBarWidth('40%').navBarWidthRange([320, 440]).minContentWidth(360)
      .title({ builder: this.authTitle, height: AUTH_TITLE_HEIGHT + this.safeTop() }, StarwardMaterial.titleOptions())
      .hideTitleBar(!authTitleVisible(this.shell.vm.gate)).hideBackButton(true)
      .width('100%').height('100%').backgroundColor(Color.Transparent)
  }

  @Builder
  home() {
    StarwardBottomTabs({ floatingGap: 10 + this.safeBottom(), selectedIndex: this.shell.navigation.mainIndex,
      unreadAssignments: this.unreadAssignmentIds.length, unreadRewards: this.unreadRewardIds.length,
      unreadLetters: this.shell.vm.journey.unreadCount,
      reducedMotion: this.shell.motion.reduced,
      hideBar: this.keyboardOccupiesViewport(), materialInteractionEnabled: !this.shell.motion.reduced,
      canSelect: (index: number) => this.shell.navigation.canSelectMain(index),
      selected: (index: number) => this.shell.navigation.selectMain(index),
      journeys: () => { this.lobby() }, rewards: () => { this.rewards() }, letters: () => { this.starLetters() },
      passport: () => { this.profile() }
    })
  }

  @Builder
  private lobby() {
    LobbyPage({ vm: this.shell.vm, unreadAssignmentIds: this.unreadAssignmentIds, viewportWidth: this.windowSize.width,
      topInset: this.safeTop(), leftInset: this.safeLeft(), rightInset: this.safeRight(),
      bottomClearance: this.bottomContentClearance(), history: this.shell.navigation.history,
      selected: this.shell.navigation.mainIndex === 0, active: this.shell.navigation.lobbyVisible(),
      reducedMotion: this.shell.motion.reduced,
      historyChanged: (history: boolean) => { this.shell.navigation.history = history; },
      openAssignment: (id: string) => { void this.shell.navigation.openAssignment(id); },
      clearUnread: () => {
        if (this.shell.navigation.lobbyVisible()) {
          this.shell.vm.lobbyUnread.acknowledgeAssignments(this.unreadAssignmentIds);
        }
      }, openPassport: () => this.shell.navigation.openLobbyPassport() })
  }

  @Builder
  rewards() {
    Column() {
      RewardsPage({ model: this.shell.vm.rewards, playerId: this.shell.vm.player.id,
        unreadRewardIds: this.unreadRewardIds, clearUnread: () => {
          if (this.shell.navigation.rewardsVisible()) { this.shell.vm.lobbyUnread.acknowledgeRewards(this.unreadRewardIds); }
        },
        bottomClearance: this.bottomContentClearance(), reducedMotion: this.shell.motion.reduced,
        active: this.shell.navigation.rewardsVisible(),
        canReturnToAssignment: this.shell.navigation.returnAssignmentId.length > 0,
        returnToAssignment: () => {
          const id: string = this.shell.navigation.returnAssignmentId;
          if (id.length > 0) { void this.shell.navigation.openAssignment(id); }
        }, returnHome: () => this.shell.navigation.goMain(0),
        openInternalLink: (href: string) => this.shell.navigation.openJourneyLink(href) })
    }.width('100%').height('100%').padding({ top: this.safeTop(), left: this.safeLeft(), right: this.safeRight() })
  }

  @Builder
  starLetters() {
    Column() {
      StarLettersPage({ model: this.shell.vm.starLetters, journey: this.shell.vm.journey, playerId: this.shell.vm.player.id,
        displayFont: this.displayFont, openInternalLink: (href: string) => this.shell.navigation.openJourneyLink(href),
        bottomClearance: this.bottomContentClearance(), reducedMotion: this.shell.motion.reduced,
        combinationScopeActive: this.shell.navigation.mainIndex === 2 && this.shell.navigation.navigationDepth === 0 &&
          this.shell.navigation.mainTabsReadScope(),
        combinationPanelWidth: Math.min(680, this.windowSize.width - this.safeLeft() - this.safeRight() - 40),
        combinationPanelHeight: this.windowSize.height - this.safeTop() - this.safeBottom() - 48,
        category: this.shell.navigation.mailboxCategory,
        categoryChanged: (index: number) => this.shell.navigation.selectMailboxCategory(index),
        active: this.shell.navigation.mainIndex === 2 && this.shell.navigation.mainTabsReading(),
        combinationLinkHandoffChanged: (active: boolean) => { this.shell.setMailboxCombinationLinkHandoff(active); },
        openLetter: (entry: StarLetterEntry) => this.shell.navigation.openStarLetter(entry) })
    }.width('100%').height('100%').padding({ top: this.safeTop(), left: this.safeLeft(), right: this.safeRight() })
  }

  @Builder
  profile() {
    Column() {
      ProfilePage({ vm: this.shell.vm, player: this.shell.vm.player, active: this.shell.navigation.profileActive(),
        rewardsCount: this.shell.vm.rewards.loaded ? this.shell.vm.rewards.entries.length : null,
        motionEnabled: this.shell.foreground && !this.shell.motion.reduced, reducedMotion: this.shell.motion.reduced,
        bottomClearance: this.bottomContentClearance(), pickingAvatar: this.shell.avatar.avatarPicking,
        showPrivacyPolicy: AppEnvironment.hostedPrivacy,
        themeLabel: this.shell.preferences.themeLabel(), themeError: this.shell.preferences.themeError,
        environmentLabel: AppEnvironment.showEnvironmentDiagnostics ? environmentLabel(this.shell.vm.mode) : '',
        appearanceControls: () => { this.passportThemePicker() },
        openMilestones: () => this.shell.navigation.openMilestones(),
        chooseAvatar: () => this.shell.avatar.pickAvatar(this.shell.vm), openSettings: () => this.shell.navigation.openSettings(),
        openPrivacyPolicy: () => { void this.shell.privacy.openHostedPrivacyPolicy(this.getUIContext()); },
        logout: () => this.shell.logout() })
    }.width('100%').height('100%').padding({ top: this.safeTop(), left: this.safeLeft(), right: this.safeRight() })
  }

  @Builder
  private passportThemePicker() {
    StarwardPassportThemePicker({ preferences: this.shell.preferences, reducedMotion: this.shell.motion.reduced })
  }

  @Builder
  private settingsThemePicker() {
    StarwardThemePicker({ preferences: this.shell.preferences })
  }

  @Builder
  private destination(name: string, param: Object) {
    if (name === 'assignment') {
      AssignmentDestination({ vm: this.shell.vm, navigation: this.shell.navigation, revision: param,
        topInset: this.safeTop(), bottomInset: this.safeBottom(), leftInset: this.safeLeft(), rightInset: this.safeRight(),
        windowHeight: this.windowSize.height,
        displayFont: this.displayFont, foreground: this.shell.foreground, privacyAllowed: this.shell.privacy.allowed,
        keyboardVisible: this.keyboardOccupiesViewport(), avatarCovered: this.shell.avatar.showAvatarCrop,
        reducedMotion: this.shell.motion.reduced, answerHapticsEnabled: this.shell.preferences.answerHapticsEnabled,
        openInbox: () => this.shell.openJourneyInbox() })
    } else if (name === 'milestones') {
      NavDestination() {
        if (this.shell.navigation.secureRoutesReady()) {
          MilestonePage({ book: this.shell.vm.dates, wear: this.shell.vm.wear, pageWidth: this.windowSize.width, pageHeight: this.windowSize.height,
            topInset: this.safeTop(), bottomInset: this.safeBottom(),
            leftInset: this.safeLeft(), rightInset: this.safeRight(), reducedMotion: this.shell.motion.reduced,
            keyboard: this.keyboardOccupiesViewport(), now: Math.floor(this.shell.vm.now / 60000) * 60000,
            request: () => this.shell.vm.refreshDates(), close: () => { this.closeMilestones(); } })
        }
      }.systemTransition(this.shell.motion.reduced ? NavigationSystemTransitionType.NONE :
        param === 'form' ? NavigationSystemTransitionType.FADE : NavigationSystemTransitionType.SLIDE_RIGHT)
        .hideTitleBar(true).backgroundColor($r('app.color.canvas')).background(this.canvasBackdrop())
        .onBackPressed(() => this.closeMilestones())
    } else if (name === 'settings') {
      NavDestination() {
        if (this.shell.vm.gate === 'home') {
          SettingsPage({
            wear: this.shell.vm.wear, dates: this.shell.vm.dates, viewportHeight: this.windowSize.height,
            bottomInset: this.safeBottom(), leftInset: this.safeLeft(), rightInset: this.safeRight(),
            reducedMotion: this.shell.motion.reduced,
            answerHapticsEnabled: this.shell.preferences.answerHapticsEnabled,
            answerHapticsError: this.shell.preferences.answerHapticsError,
            answerHapticsChanged: (enabled: boolean) => this.shell.preferences.setAnswerHaptics(this.getUIContext(), enabled),
            openSystemHapticsSettings: () => this.shell.preferences.showSystemHapticsSettings(this.getUIContext()),
            themeError: this.shell.preferences.themeError, pushVisible: AppEnvironment.pushEnabled,
            pushAvailable: this.shell.pushAvailable(),
            pushBusy: this.shell.pushFlow?.busy ?? false, pushPermission: this.shell.pushFlow?.permission ?? null,
            pushStatus: this.shell.pushFlow?.status ?? 'unknown',
            pushSettingsError: this.shell.pushFlow?.settingsError ?? '',
            appearanceControls: () => { this.settingsThemePicker() },
            subscriptions: this.shell.vm.pushSubscriptions, progressWatches: this.shell.vm.progressWatches,
            active: this.shell.foreground && this.shell.navigation.settingsOnTop(),
            openProgressWatches: () => this.shell.navigation.openProgressWatches(),
            openNotificationSettings: () => this.shell.syncPush('settings'),
            retryNotificationSync: () => this.shell.syncPush('retry')
          })
        }
      }.systemTransition(this.shell.motion.reduced ? NavigationSystemTransitionType.NONE :
        NavigationSystemTransitionType.SLIDE_RIGHT)
        .title({ builder: this.settingsTitle, height: 60 + this.safeTop() }, StarwardMaterial.titleOptions())
        .hideBackButton(true).backgroundColor($r('app.color.canvas')).background(this.canvasBackdrop())
        .onBackPressed(() => this.shell.navigation.closeSettings())
    } else if (name === 'progress-watches') {
      NavDestination() {
        if (this.shell.navigation.secureRoutesReady()) {
          ProgressWatchPage({ model: this.shell.vm.progressWatches,
            active: this.shell.foreground && this.shell.navigation.topDestination() === 'progress-watches',
            permission: this.shell.pushFlow?.permission ?? null,
            localPushEnabled: AppEnvironment.pushEnabled,
            bottomInset: this.safeBottom(), leftInset: this.safeLeft(), rightInset: this.safeRight(),
            panelWidth: Math.min(400, this.windowSize.width - this.safeLeft() - this.safeRight() - 40),
            reducedMotion: this.shell.motion.reduced,
            openSystemSettings: () => this.shell.syncPush('settings') })
        }
      }.systemTransition(this.shell.motion.reduced ? NavigationSystemTransitionType.NONE :
        NavigationSystemTransitionType.SLIDE_RIGHT)
        .title({ builder: this.progressWatchesTitle, height: 60 + this.safeTop() }, StarwardMaterial.titleOptions())
        .hideBackButton(true).backgroundColor($r('app.color.canvas')).background(this.canvasBackdrop())
        .onBackPressed(() => this.shell.navigation.closeProgressWatches())
    } else if (name === 'narrative') {
      NarrativeDestination({ model: this.shell.vm.narrative, routeParam: param, gate: this.shell.vm.gate,
        player: this.shell.vm.player, avatar: this.shell.vm.avatarImage, displayFont: this.displayFont,
        narrativeFont: this.shell.narrativeFont, foreground: this.shell.foreground, reducedMotion: this.shell.motion.reduced,
        topInset: this.safeTop(), bottomInset: this.safeBottom(),
        decodeFailed: (avatar: AvatarImage) => this.shell.vm.reportAvatarDecodeFailure(avatar),
        close: () => this.shell.navigation.closeNarrative(), goHome: () => this.shell.navigation.goMain(0) })
    }
  }

  @Builder
  settingsTitle() {
    StarwardTitleSurface({ titleHeight: 60, horizontalGutter: 16, topInset: this.safeTop(),
      reducedMotion: this.shell.motion.reduced,
      titleContent: () => { this.settingsTitleContent('设置', 'settings', () => { this.shell.navigation.closeSettings(); }) } })
  }

  @Builder
  progressWatchesTitle() {
    StarwardTitleSurface({ titleHeight: 60, horizontalGutter: 16, topInset: this.safeTop(),
      reducedMotion: this.shell.motion.reduced, titleContent: () => {
        this.settingsTitleContent('进度订阅', 'progress-watch', () => { this.shell.navigation.closeProgressWatches(); })
      } })
  }

  @Builder
  settingsTitleContent(title: string, nodeId: string, close: () => void) {
    Row({ space: 10 }) {
      Button({ type: ButtonType.Normal }) {
        Image($r('app.media.icon_arrow_left')).width(20).height(20).fillColor($r('app.color.accent_text'))
          .objectFit(ImageFit.Contain).accessibilityLevel('no')
      }.id(nodeId + '-back').width(44).height(44).padding(0).borderRadius(STARWARD_RADIUS_CONTROL)
        .backgroundColor($r('app.color.accent_faint')).accessibilityText('返回').onClick(() => close())
      Text(title)
        .id(nodeId + '-heading').fontSize(23)
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.strong'))
    }.width('100%').padding({ left: this.safeLeft(), right: this.safeRight() })
  }

  @Builder
  private privacyGatedContent() {
    if (this.shell.privacy.allowed) {
      this.appContent()
    } else {
      AuthPrivacyBackdrop({ topInset: this.safeTop(), bottomInset: this.safeBottom(), leftInset: this.safeLeft(),
        rightInset: this.safeRight(), foreground: this.shell.foreground, reducedMotion: this.shell.motion.reduced })
    }
  }

  @Builder
  private appContent() {
    // 裁剪抽屉始终锚定整棵导航，打开时保留护照编辑实例。
    StarwardAccountSheet({ visible: this.shell.avatar.showAvatarCrop, title: '裁剪头像',
      $visible: (visible: boolean) => { this.shell.avatar.showAvatarCrop = visible; },
      closeId: 'avatar-crop-close', leftInset: this.safeLeft(), rightInset: this.safeRight(),
      anchor: () => { this.rootNavigation() }, content: () => { this.avatarCropContent() }
    }).width('100%').height('100%')
    if (this.shell.pushOnboarding !== null) {
      StarwardPushOnboarding({ model: this.shell.pushOnboarding, permission: this.shell.pushFlow?.permission ?? null,
        owner: this.shell.pushOnboardingOwner(), eligible: this.shell.pushOnboardingEligible(),
        widthVp: this.windowSize.width, heightVp: this.windowSize.height, reducedMotion: this.shell.motion.reduced,
        notificationsConfirmed: () => this.shell.syncPush('sync') })
    }
    JourneyUnreadEvents({ journey: this.shell.vm.journey, arrived: (count: number) => this.shell.journeyArrived(count),
      allRead: () => this.shell.journeyReadCompleted() })
    StarwardHomeLetterDialog({ model: this.shell.vm.homeLetters,
      eligible: this.shell.globalHomeLettersAvailable() && !this.modalBackdrop.priorityVisible &&
        !this.modalBackdrop.mediaVisible && !this.keyboardOccupiesViewport(),
      lobby: this.shell.navigation.lobbyVisible(), stacked: this.shell.navigation.navigationDepth > 0,
      atmosphere: this.shell.navigation.assignment.atmosphere,
      widthVp: this.shell.vm.homeLetters.current?.template === 'immersive' ? this.windowSize.width :
        Math.min(480, this.windowSize.width - this.safeLeft() - this.safeRight() - 40),
      maxHeight: this.shell.vm.homeLetters.current?.template === 'immersive' ? this.windowSize.height :
        this.windowSize.height - safeTopInset(this.avoidArea, true) - this.safeBottom() - 36,
      appTheme: this.theme.mode, reducedMotion: this.shell.motion.reduced, narrativeFont: this.shell.narrativeFont,
      openLink: (href: string) => { void this.shell.openHomeLetterLink(href); } })
    this.assignmentSynchronization()
    if (this.shell.navigation.assignmentDestinationActive() && !this.shell.vm.play.visible &&
      this.shell.vm.detail.status === 'assigned' &&
      this.shell.vm.detail.id === this.shell.navigation.assignment.selectedId && this.shell.vm.play.syncEpisode > 0 &&
      this.shell.vm.play.syncEpisode !== this.shell.vm.play.dismissedSyncEpisode) {
      AssignmentBriefSyncNoticeBanner({ vm: this.shell.vm, leftInset: this.safeLeft(), rightInset: this.safeRight(),
        reducedMotion: this.shell.motion.reduced })
        .width('100%').position({ x: 0, y: this.safeTop() + 16 })
        .hitTestBehavior(HitTestMode.Transparent).zIndex(2)
    }
    if (this.shell.navigation.lobbyVisible() && this.shell.vm.showLobbySyncNotice) {
      LobbySyncNoticeBanner({ vm: this.shell.vm, leftInset: this.safeLeft(), rightInset: this.safeRight(),
        reducedMotion: this.shell.motion.reduced })
        .width('100%').position({ x: 0, y: this.safeTop() + 16 })
        .hitTestBehavior(HitTestMode.Transparent).zIndex(2)
    }
  }

  @Builder
  private assignmentSynchronization() {
    AssignmentSynchronization({ journey: this.shell.vm.journey, play: this.shell.vm.play, narrative: this.shell.vm.narrative,
      atmosphere: this.shell.navigation.assignment.atmosphere,
      atmosphereOwner: this.shell.navigation.assignment.atmosphereOwner(this.shell.vm.player.id,
        this.shell.navigation.assignment.assignmentDestinationRevision),
      accountId: this.shell.vm.player.id, briefingPresentation: this.shell.vm.briefingPresentation,
      assignmentId: this.shell.navigation.assignment.selectedId,
      destinationActive: this.shell.navigation.assignmentDestinationActive(),
      backgroundPlayback: this.shell.navigation.assignment.gameplayDestinationShown && this.shell.vm.play.visible &&
        this.shell.vm.narrative.route === null,
      authorized: this.shell.navigation.assignmentAuthorized(), assigned: this.shell.vm.detail.status === 'assigned',
      briefingPollingChanged: (id: string) => { this.shell.vm.setBriefingPolling(id); } })
  }

  @Builder
  avatarCropContent() {
    StarwardAvatarCrop({ selection: this.shell.avatar.avatarSelection, reducedMotion: this.shell.motion.reduced,
      confirmed: (upload: AvatarUpload) => {
        if (this.shell.vm.gate === 'home') {
          this.shell.vm.selectProfileAvatar(upload);
        }
        this.shell.avatar.cancelAvatarCrop();
      }, cancelled: () => this.shell.avatar.cancelAvatarCrop(), reselect: () => this.shell.avatar.pickAvatar(this.shell.vm) })
  }

  private keyboardOccupiesViewport(): boolean {
    const area: window.UIEnvAvoidAreaVP = this.avoidArea.keyboard;
    return area.visible && Math.max(area.bottomRect.height, area.topRect.height,
      area.leftRect.height, area.rightRect.height) > 0;
  }

  private bottomContentClearance(): number {
    return this.keyboardOccupiesViewport() ? 20 : 84 + this.safeBottom();
  }

  private safeTop(): number { return safeTopInset(this.avoidArea); }

  private safeBottom(): number { return safeBottomInset(this.avoidArea); }

  private safeLeft(): number { return safeLeftInset(this.avoidArea); }

  private safeRight(): number { return safeRightInset(this.avoidArea); }

  @Builder
  private canvasBackdrop() {
    StarwardCanvasBackdrop()
  }

  build() {
    Stack() {
      this.canvasBackdrop()
      StarwardPrivacySheet({
        visible: !this.shell.privacy.allowed, busy: this.shell.privacy.busy, reducedMotion: this.shell.motion.reduced,
        error: this.shell.vm.gate === 'signout-error' ? this.shell.vm.error : this.shell.privacy.error,
        cleanupFailed: this.shell.vm.gate === 'signout-error', retryCleanup: () => this.shell.signOutAndClear(true),
        hasInvite: this.shell.invite.active(), cancelInvite: () => this.shell.cancelInvite(),
        viewportHeight: this.windowSize.height, leftInset: this.safeLeft(), rightInset: this.safeRight(),
        bottomInset: this.safeBottom(),
        continueConsent: () => { void this.shell.privacy.requestHostedPrivacy(this.getUIContext()); },
        openPolicy: () => { void this.shell.privacy.openHostedPrivacyPolicy(this.getUIContext()); },
        anchor: () => { this.privacyGatedContent() }
      })
      if (this.modalBackdrop.visible) {
        StarwardGlassBackdrop({ nodeId: 'starward-window-modal-backdrop' })
          .transition(TransitionEffect.OPACITY.animation({
            duration: this.shell.motion.reduced ? 0 : STARWARD_GLASS_DIALOG_FADE, curve: Curve.Ease
          }))
      }
      if (this.shell.navigation.assignment.celebrationTone !== 'none' &&
        this.shell.navigation.assignment.gameplayDestinationShown &&
        this.shell.foreground && this.shell.vm.gate === 'home') {
        StarwardCelebrationBackdrop({ tone: this.shell.navigation.assignment.celebrationTone,
          reducedMotion: this.shell.motion.reduced }).zIndex(1)
      }
    }.width('100%').height('100%').backgroundColor($r('app.color.canvas'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
