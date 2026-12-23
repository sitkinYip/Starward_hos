import { common } from '@kit.AbilityKit';
import { WearEngineBridge } from 'wear_common/src/main/ets/platform/WearEngineBridge';
import { BluetoothWatchDiscovery } from '../platform/wear/BluetoothWatchDiscovery';
import { WearPreferences } from '../platform/wear/WearPreferences';
import { KeyboardAvoidMode as PageKeyboardAvoidMode, UIContext } from '@kit.ArkUI';
import { HomeLetterLinkKind, homeLetterLinkKind } from '../business/HomeLetter';
import { GameFailure } from '../business/Models';
import { NarrativeViewModel } from '../features/NarrativeViewModel';
import { InviteActions, NfcInviteCoordinator } from '../features/NfcInviteCoordinator';
import { PushAction, PushPermissionFlow } from '../features/PushPermissionFlow';
import { PushOnboardingViewModel } from '../features/PushOnboardingViewModel';
import { AuthFormState } from '../features/session/AuthFormState';
import { AppSessionViewModel } from '../features/AppSessionViewModel';
import { AppEnvironment } from '../platform/AppEnvironment';
import { AppLifecycle } from '../platform/window/AppLifecycle';
import { openExternalClueLink } from '../platform/network/ExternalClueLink';
import { LaunchRoutes, PushRoute, WidgetRoute } from '../platform/routing/LaunchRoutes';
import { StarwardFeedback } from '../ui/core/StarwardFeedback';
import { StarwardJourneyToast } from '../ui/primitives/StarwardJourneyToast';
import { StarwardMotion } from '../ui/core/StarwardMotion';
import { isLobbySyncReady, isPushOnboardingEligible, isSecureRouteReady } from './AppGatePolicy';
import { AppNavigationCoordinator } from './AppNavigationCoordinator';
import { AppPreferencesState } from './AppPreferencesState';
import { AppPushServices, attachAppStorage, createAppPushServices } from './AppShellServices';
import { AvatarPickerCoordinator } from './AvatarPickerCoordinator';
import { HostedPrivacyCoordinator } from './HostedPrivacyCoordinator';
import { JourneyToastCoordinator } from './JourneyToastCoordinator';

@ObservedV2
export class AppShellCoordinator {
  @Trace vm: AppSessionViewModel;
  @Trace narrative: NarrativeViewModel;
  @Trace navigation: AppNavigationCoordinator;
  @Trace privacy: HostedPrivacyCoordinator;
  @Trace invite: NfcInviteCoordinator = new NfcInviteCoordinator();
  @Trace auth: AuthFormState = new AuthFormState();
  @Trace avatar: AvatarPickerCoordinator = new AvatarPickerCoordinator();
  @Trace preferences: AppPreferencesState = new AppPreferencesState();
  @Trace motion: StarwardMotion = new StarwardMotion();
  @Trace foreground: boolean = true;
  @Trace pushFlow: PushPermissionFlow | null = null;
  @Trace pushOnboarding: PushOnboardingViewModel | null = null;
  @Trace narrativeFont: string = 'serif';
  private uiContext: UIContext | undefined = undefined;
  private journeyToastInset: (root: boolean) => number = () => 0;
  private readonly journeyToastView: StarwardJourneyToast = new StarwardJourneyToast();
  private clock: number = -1;
  private inviteConflict: boolean = false;
  private mailboxCombinationLinkHandoff: boolean = false;
  @Trace private widgetRouteInFlight: WidgetRoute | null = null;
  @Trace private pushRouteInFlight: PushRoute | null = null;
  @Trace private homeLetterLinkOwner: string = '';

  private readonly journeyToast: JourneyToastCoordinator = new JourneyToastCoordinator({
    playerId: () => this.vm.player.id,
    sessionReady: () => this.navigation.journeySessionReady(),
    avatarCovered: () => this.avatar.showAvatarCrop,
    show: (message: string, openInbox: () => void) => {
      if (this.uiContext !== undefined) {
        this.journeyToastView.show(this.uiContext, message, this.journeyToastInset(this.navigation.paths.size() === 0), openInbox);
      }
    },
    dismiss: () => this.journeyToastView.dismiss(),
    openInbox: () => this.openJourneyInbox()
  });

  constructor(vm: AppSessionViewModel) {
    this.vm = vm;
    vm.homeLetters.onPresentationSettled = (id: string) => this.inviteActions.openAssignment(id);
    this.narrative = vm.narrative;
    this.privacy = new HostedPrivacyCoordinator(this.invite, {
      isForeground: () => this.foreground,
      cancelInvite: () => this.cancelInvite(),
      showRetapHint: () => { this.auth.showRetapHint = true; },
      restoreIfReady: () => this.restoreIfReady(),
      revokeSession: () => this.signOutAndClear(true),
      suspendSession: () => this.suspendPrivateSession()
    });
    this.navigation = new AppNavigationCoordinator(vm, this.privacy, this.motion, {
      foreground: () => this.foreground,
      feedback: (message: string) => this.feedback(message),
      lobbyScopeChanged: () => this.lobbyVisibilityChanged(),
      scopeChanged: () => { this.lobbyVisibilityChanged(); this.journeyScopeChanged(); },
      suppressPushOnboarding: () => this.pushOnboarding?.setEligible(false)
    });
  }

  start(uiContext: UIContext, journeyToastInset: (root: boolean) => number): void {
    this.uiContext = uiContext;
    this.journeyToastInset = journeyToastInset;
    this.privacy.start();
    try {
      uiContext.getFont().registerFont({ familyName: 'StarwardSerif', familySrc: $rawfile('fonts/NotoSerifSC.ttf') });
      this.narrativeFont = 'StarwardSerif';
    } catch {
      this.narrativeFont = 'serif';
    }
    const context = uiContext.getHostContext() as common.UIAbilityContext | undefined;
    if (context !== undefined) {
      this.preferences.load(context);
      attachAppStorage(context, this.vm);
      try {
        this.vm.wear.attach(new BluetoothWatchDiscovery(context), new WearPreferences(context),
          new WearEngineBridge(context, 'phone'));
      } catch { /* Unavailable platform services leave the optional companion off. */ }
    }
    uiContext.setKeyboardAvoidMode(PageKeyboardAvoidMode.RESIZE);
    this.motion.start();
    AppLifecycle.subscribe(this.onForeground);
    LaunchRoutes.subscribe(this.routeListener);
    const paths: NavPathStack = this.navigation.paths;
    paths.setInterception({
      willShow: () => {
        this.navigation.navigationDepth = paths.size();
        this.journeyToast.clear();
        this.navigation.lobbyRouteTransitioning = true;
        this.lobbyVisibilityChanged();
        this.journeyScopeChanged();
      },
      didShow: () => {
        this.navigation.navigationDepth = paths.size();
        this.navigation.lobbyRouteTransitioning = false;
        this.lobbyVisibilityChanged();
        this.journeyScopeChanged();
        if (paths.size() === 0) { this.syncPushOnArrival(); }
      }
    });
    this.foreground = AppLifecycle.isForeground();
    this.receiveLaunchRoute();
    if (AppEnvironment.pushEnabled && context !== undefined) {
      const push: AppPushServices = createAppPushServices(context, this.vm,
        () => this.privacy.allowed ? this.vm.pushSyncOwner() : '', () => this.foreground);
      this.pushFlow = push.flow;
      this.pushOnboarding = push.onboarding;
    }
    this.privacy.subscribe();
    this.lobbyVisibilityChanged();
    this.startClock();
    this.restoreIfReady();
  }

  stop(): void {
    this.vm.wear.setActive(false);
    this.cancelInvite();
    this.pushOnboarding?.bindOwner('');
    this.journeyToast.clear();
    this.auth.clearToast();
    this.pushFlow?.reset();
    this.pushFlow = null;
    this.privacy.stop();
    this.vm.detachWidgets();
    if (AppEnvironment.hostedPrivacy && this.privacy.allowed) { this.suspendPrivateSession(false); }
    this.navigation.paths.setInterception({});
    this.vm.setHomeFeedActive(false);
    this.vm.setLobbyPolling(false);
    this.vm.homeLetters.setEligible(false);
    this.vm.homeLetters.setGlobalPolling(false);
    this.vm.homeLetters.cancelDirect();
    this.navigation.assignment.atmosphere.release();
    this.vm.stopBriefingSync();
    this.vm.narrative.close();
    this.vm.starLetters.suspend();
    this.vm.rewards.setActive(false);
    this.vm.journey.suspend();
    this.vm.play.leave();
    this.motion.stop();
    AppLifecycle.unsubscribe(this.onForeground);
    LaunchRoutes.unsubscribe(this.routeListener);
    this.stopClock();
    this.auth.clearPasswords();
    this.avatar.cancelAvatarCrop();
    this.uiContext = undefined;
  }

  private readonly onForeground: (foreground: boolean) => void = (foreground: boolean) => {
    this.foreground = foreground;
    if (!foreground) { this.vm.wear.setActive(false); }
    if (!foreground) {
      this.invite.pauseResolution();
      this.vm.homeLetters.setEligible(false);
      this.vm.homeLetters.setGlobalPolling(false);
      this.vm.homeLetters.cancelDirect();
    }
    if (foreground && AppEnvironment.hostedPrivacy) { this.privacy.checkHostedPrivacy(); }
    this.lobbyVisibilityChanged();
    if (foreground) {
      this.restoreIfReady();
      this.dispatchPendingRoute();
      this.startClock();
      if (AppEnvironment.pushEnabled && this.privacy.allowed) { this.vm.retryPushRemoval(); }
      if (this.navigation.homeGateActive()) {
        this.syncPushOnArrival();
        void this.vm.refresh(this.navigation.paths.size() === 0);
        this.vm.dates.cancelAdd();
        this.vm.refreshDesktopWidgets();
        const destinations: string[] = this.navigation.paths.getAllPathName();
        if (destinations[destinations.length - 1] === 'assignment' && this.navigation.assignment.selectedId.length > 0 &&
          !this.vm.play.visible) {
          this.vm.openAssignment(this.navigation.assignment.selectedId);
        }
        if (this.navigation.mainIndex === 2 && this.navigation.paths.size() === 0 && !this.vm.securityUnconfirmed) {
          if (this.navigation.mailboxCategory !== 2 || !this.mailboxCombinationLinkHandoff) {
            this.navigation.refreshVisibleMailboxArchive();
          }
          if (!this.vm.usesHomeFeed()) { this.vm.journey.refresh(); }
        }
      }
    } else {
      this.auth.clearToast();
      this.stopClock();
      this.navigation.assignment.atmosphere.suspend(true);
      this.vm.rewards.setActive(false);
      this.vm.stopBriefingSync();
      this.vm.starLetters.suspend();
      this.vm.journey.pauseReads();
      if (this.vm.play.starting) { this.vm.play.cancelAutomaticClues(); }
    }
  };

  private readonly inviteActions: InviteActions = {
    resume: () => this.dispatchPendingRoute(),
    feedback: (message: string) => this.feedback(message),
    openLetter: (id: string, assignment: string) => {
      void this.vm.homeLetters.requestDirect(id, assignment, (message: string) => this.feedback(message), 'invite');
    },
    fillLogin: (account: string, password: string) => this.auth.fillLogin(this.vm, account, password),
    fillOldPassword: (password: string) => this.auth.fillOldPassword(password),
    signOut: (): void => this.signOutAndClear(true),
    openAssignment: (id: string): void => {
      this.vm.narrative.close();
      if (LaunchRoutes.focusInviteAssignment(this.navigation.paths, this.navigation.assignment.selectedId, id,
        !this.motion.reduced)) { return; }
      this.navigation.paths.clear(!this.motion.reduced);
      void this.navigation.openAssignment(id);
    }
  };

  private readonly routeListener: (id: string) => void = (_id: string) => { this.receiveLaunchRoute(); };

  private receiveLaunchRoute(): void {
    const authInProgress: boolean = this.vm.securityBusy || ((this.vm.gate === 'login' ||
      this.vm.gate === 'password') && this.vm.busy);
    const result = this.invite.receiveLaunch(authInProgress, this.auth.hasDraft(this.vm.gate));
    if (result === 'accepted') { this.vm.homeLetters.cancelDirect(); }
    if (result !== 'none') {
      this.auth.showRetapHint = false;
      this.inviteConflict = result === 'busy' || this.inviteConflict;
      if (AppEnvironment.hostedPrivacy && this.foreground) { this.privacy.checkHostedPrivacy(); }
    }
    this.dispatchPendingRoute();
  }

  cancelInvite(): void {
    if (this.invite.active()) {
      if (this.invite.hasAccount()) { this.auth.discardInviteDraft(); }
      this.invite.cancel();
    }
    this.inviteConflict = false;
    this.auth.showRetapHint = false;
    LaunchRoutes.deferred.supersede();
  }

  advanceInvite(): void {
    if (!this.privacy.active || !this.auth.readyForGate(this.vm.gate)) { return; }
    if (this.inviteConflict && this.privacy.allowed && this.foreground) {
      this.inviteConflict = false;
      this.feedback('请先完成或取消当前流程，再碰新的邀请卡。');
    }
    this.invite.advance(this.vm, this.privacy.allowed, this.foreground, this.privacy.restorePending, this.inviteActions);
  }

  private dispatchPendingRoute(): void {
    this.advanceInvite();
    if (this.invite.active()) { return; }
    if (!this.foreground || !this.navigation.secureRoutesReady()) { return; }
    const push: PushRoute | null = LaunchRoutes.nextPush();
    if (push !== null) {
      if (push !== this.pushRouteInFlight) { void this.dispatchPushRoute(push); }
      return;
    }
    const widget: WidgetRoute | null = LaunchRoutes.nextWidget();
    if (widget !== null) {
      if (widget !== this.widgetRouteInFlight) { void this.dispatchWidgetRoute(widget); }
      return;
    }
    const id: string = LaunchRoutes.take();
    if (id.length === 0) {
      return;
    }
    this.vm.narrative.close();
    this.navigation.paths.clear(!this.motion.reduced);
    this.navigation.openAssignment(id);
  }

  private async dispatchWidgetRoute(route: WidgetRoute): Promise<void> {
    this.widgetRouteInFlight = route;
    const owner: string = this.vm.pushSyncOwner();
    try {
      if (!await this.vm.confirmWidgetRoute(route) || !this.privacy.allowed || !this.foreground ||
        this.vm.pushSyncOwner() !== owner || !LaunchRoutes.consumeWidget(route)) { return; }
      switch (route.kind) {
        case 'assignment':
          this.vm.narrative.close();
          this.navigation.paths.clear(!this.motion.reduced);
          void this.navigation.openAssignment(route.target);
          break;
        case 'progress':
          if (this.navigation.topDestination() !== 'progress-watches') { this.navigation.goMain(3); }
          this.navigation.openProgressWatches(route.target);
          break;
        case 'milestone':
          this.navigation.openMilestones(route.target);
          break;
        case 'passport':
          this.navigation.goMain(3);
          break;
        case 'inbox':
          this.navigation.selectMailboxCategory(0);
          this.navigation.goMain(2);
          void this.vm.journey.refresh();
          break;
        case 'rewards':
          this.navigation.goMain(1);
          void this.vm.rewards.refresh();
          break;
        default:
          this.navigation.history = false;
          this.navigation.goMain(0);
          break;
      }
    } catch (error) {
      if (this.privacy.allowed && this.foreground && this.vm.pushSyncOwner() === owner &&
        LaunchRoutes.consumeWidget(route)) {
        const message: string = error instanceof GameFailure ? error.message : '暂时无法打开卡片内容，请稍后重试。';
        this.feedback(message);
      }
    } finally {
      if (this.widgetRouteInFlight === route) { this.widgetRouteInFlight = null; }
    }
  }

  private async dispatchPushRoute(route: PushRoute): Promise<void> {
    this.pushRouteInFlight = route;
    const owner: string = this.vm.pushSyncOwner();
    try {
      const matches: boolean = await this.vm.matchesPushProfile(route.profileId).catch(() => false);
      if (!this.foreground || !this.navigation.secureRoutesReady() || this.vm.pushSyncOwner() !== owner ||
        !LaunchRoutes.consumePush(route) || !matches) { return; }
      if (route.kind === 'home_letter') {
        await this.vm.homeLetters.requestDirect(route.target, '', (message: string) => this.feedback(message), 'push');
      } else if (route.kind === 'inbox') {
        this.navigation.selectMailboxCategory(0);
        const alreadyOnInbox: boolean = this.navigation.mainIndex === 2;
        this.navigation.goMain(2);
        if (alreadyOnInbox) { void this.vm.journey.refresh(); }
      } else if (route.kind === 'progress') {
        this.navigation.openProgressWatches(route.target);
      } else {
        this.vm.narrative.close();
        this.navigation.paths.clear(!this.motion.reduced);
        void this.navigation.openAssignment(route.target);
      }
    } finally {
      if (this.pushRouteInFlight === route) { this.pushRouteInFlight = null; }
    }
  }

  globalHomeLettersAvailable(): boolean {
    const play = this.vm.play;
    return this.foreground && !this.navigation.lobbyRouteTransitioning && this.navigation.secureRoutesReady() &&
      this.vm.player.id.length > 0 && !this.vm.player.mustChangePassword && !play.minigame.busy &&
      play.minigame.session === null && !play.submitting && !play.starting && !play.advancing &&
      play.automaticClue === null && play.answerBurst === null && play.rankUp === null && play.finaleStage === 'idle' &&
      this.vm.narrative.route === null && this.vm.journey.activeNotificationId.length === 0 &&
      !this.privacy.busy && !this.avatar.showAvatarCrop && !this.avatar.avatarPicking && !this.invite.active() &&
      this.pushFlow?.busy !== true && this.pushOnboarding?.checking !== true &&
      (this.pushOnboarding === null || this.pushOnboarding.phase === 'hidden') && this.homeLetterLinkOwner.length === 0 &&
      this.pushRouteInFlight === null && this.widgetRouteInFlight === null && LaunchRoutes.pending.length === 0 &&
      LaunchRoutes.nextPush() === null && LaunchRoutes.nextWidget() === null;
  }

  async openHomeLetterLink(href: string): Promise<void> {
    if (!this.globalHomeLettersAvailable()) { return; }
    const kind: HomeLetterLinkKind = homeLetterLinkKind(href);
    if (kind === 'none') { return; }
    if (kind === 'internal' && this.navigation.openJourneyLink(href)) { return; }
    if (kind !== 'external') {
      this.feedback('暂时无法打开首页信链接。');
      return;
    }
    const owner: string = this.vm.pushSyncOwner();
    this.homeLetterLinkOwner = owner;
    try {
      const context = this.uiContext?.getHostContext() as common.UIAbilityContext | undefined;
      await openExternalClueLink(context, href);
    } catch {
      if (this.vm.pushSyncOwner() === owner) { this.feedback('暂时无法打开首页信链接。'); }
    } finally {
      if (this.homeLetterLinkOwner === owner) { this.homeLetterLinkOwner = ''; }
    }
  }

  pushAvailable(): boolean {
    return AppEnvironment.pushEnabled && this.navigation.secureRoutesReady() && this.foreground;
  }

  private syncPushOnArrival(): void {
    const canPrompt: boolean = this.pushFlow?.promptChecked !== true && !this.privacy.busy &&
      !this.avatar.showAvatarCrop && !this.avatar.avatarPicking && !this.navigation.lobbyRouteTransitioning &&
      this.navigation.paths.size() === 0;
    this.syncPush(canPrompt ? 'initial' : 'sync');
  }

  pushOnboardingOwner(): string {
    return AppEnvironment.pushEnabled && this.navigation.secureRoutesReady() ? this.vm.player.id : '';
  }

  pushOnboardingEligible(): boolean {
    return isPushOnboardingEligible({
      owner: this.pushOnboardingOwner(), foreground: this.foreground,
      permissionChecked: this.pushFlow?.promptChecked === true, permissionBusy: this.pushFlow?.busy === true,
      privacyBusy: this.privacy.busy, avatarCovered: this.avatar.showAvatarCrop, avatarPicking: this.avatar.avatarPicking,
      transitioning: this.navigation.lobbyRouteTransitioning, assignmentShown: this.navigation.assignment.gameplayDestinationShown,
      navigationDepth: this.navigation.navigationDepth, pathDepth: this.navigation.paths.size(),
      narrativeOpen: this.vm.narrative.route !== null, activeNotificationId: this.vm.journey.activeNotificationId
    });
  }

  syncPush(action: PushAction): void {
    if (this.pushAvailable()) { void this.pushFlow?.sync(action); }
  }

  private restoreIfReady(): void {
    if (this.privacy.active && this.foreground && this.privacy.allowed && this.privacy.restorePending &&
      !this.vm.busy && this.vm.gate === 'login') {
      this.privacy.restorePending = false;
      void this.vm.restoreSession().then(() => this.advanceInvite());
    }
  }

  private suspendPrivateSession(privacySuspended: boolean = true): void {
    if (privacySuspended) { this.invite.pauseForPrivacy(); }
    this.privacy.allowed = false;
    this.pushFlow?.reset();
    // 显式退出负责清除持久凭据，退出期间不发起续登。
    this.privacy.restorePending = this.vm.gate !== 'signout' && this.vm.gate !== 'signout-error';
    this.vm.suspendSession(privacySuspended);
    this.clearAccountContext();
  }

  authForegroundAllowed(): boolean { return this.foreground && this.privacy.allowed; }

  wearVisibilityChanged(): void {
    const ready = this.foreground && isSecureRouteReady(this.privacy.allowed, this.vm.gate,
      this.vm.securityBusy, this.vm.securityUnconfirmed);
    if (ready) {
      const route = this.narrative.route;
      const hasTask = this.navigation.assignmentAuthorized() && (!route || route.assignmentId === this.vm.detail.id);
      this.vm.wear.update(this.vm.player, hasTask ? this.vm.detail : null, this.narrative.content);
    }
    this.vm.wear.setActive(ready);
  }

  rewardsVisibilityChanged(): void {
    this.vm.rewards.setActive(this.navigation.rewardsVisible(), this.navigation.mainTabsReading());
  }

  lobbyVisibilityChanged(): void {
    const root: boolean = isLobbySyncReady(this.privacy.allowed, this.foreground, this.navigation.paths.size(),
      this.navigation.lobbyRouteTransitioning, this.vm.securityBusy, this.vm.securityUnconfirmed);
    if (root) {
      this.vm.homeLetters.setGlobalPolling(false);
      this.vm.setHomeFeedActive(true);
    }
    this.rewardsVisibilityChanged();
    if (!root) { this.vm.setHomeFeedActive(false); }
    this.vm.setLobbyPolling(this.navigation.mainTabsReading());
  }

  journeyScopeChanged(): void {
    this.journeyToast.clear();
    // 场次哨兵管理目的页的读取，大厅轮询在目的页可见时暂停。
    this.vm.journey.setInboxPolling(this.navigation.journeySessionReady() && !this.navigation.assignment.gameplayDestinationShown);
  }

  journeyArrived(count: number): void {
    this.journeyToast.notifyArrived(count, this.navigation.journeySessionReady() &&
      !this.navigation.assignment.gameplayDestinationShown && this.vm.narrative.route === null &&
      !(this.navigation.mainIndex === 2 && this.navigation.paths.size() === 0) && !this.avatar.showAvatarCrop);
  }

  journeyReadCompleted(): void {
    this.journeyToast.notifyAllRead(this.vm.journey.unreadClearedRevision, this.vm.journey.unreadCount,
      this.navigation.assignmentDestinationActive());
  }

  setMailboxCombinationLinkHandoff(active: boolean): void { this.mailboxCombinationLinkHandoff = active; }

  openJourneyInbox(): void {
    if (!this.navigation.journeySessionReady()) { return; }
    this.journeyToast.clear();
    this.navigation.selectMailboxCategory(0);
    this.navigation.goMain(2);
    this.vm.journey.clearRouteArchive();
    void this.vm.journey.refresh();
    this.journeyScopeChanged();
  }

  gateChanged(): void {
    this.auth.clearToast();
    this.auth.showHelp = false;
    this.journeyToast.clear();
    this.auth.resetForGate(this.vm.gate);
    if (this.vm.gate !== 'home') {
      if (this.vm.gate === 'signout' || this.vm.gate === 'signout-error') { LaunchRoutes.clear(); }
      this.pushFlow?.reset();
      this.navigation.assignment.atmosphere.release();
      this.navigation.paths.clear(false);
      this.navigation.mainIndex = 0;
      this.navigation.returnAssignmentId = '';
      this.avatar.cancelAvatarCrop();
    }
    this.restoreIfReady();
    this.dispatchPendingRoute();
    if (this.vm.gate === 'home') { this.syncPushOnArrival(); }
  }

  secureRoutesAvailable(): void {
    if (this.pushAvailable()) { this.syncPushOnArrival(); }
    this.dispatchPendingRoute();
  }

  private startClock(): void {
    this.stopClock();
    this.vm.tick();
    this.clock = setInterval(() => this.vm.tick(), 1000);
  }

  private stopClock(): void {
    if (this.clock !== -1) {
      clearInterval(this.clock);
      this.clock = -1;
    }
  }

  logout(): void {
    this.cancelInvite();
    this.signOutAndClear();
  }

  signOutAndClear(waitForCleanup: boolean = false): void {
    this.vm.logout(waitForCleanup);
    this.clearAccountContext();
  }

  private clearAccountContext(): void {
    LaunchRoutes.clear();
    this.pushRouteInFlight = null;
    this.widgetRouteInFlight = null;
    this.homeLetterLinkOwner = '';
    this.navigation.assignment.atmosphere.release();
    this.navigation.assignment.celebrationTone = 'none';
    this.navigation.paths.clear(false);
    this.auth.clearPasswords();
    this.auth.account = '';
    this.navigation.history = false;
    this.navigation.assignment.selectedId = '';
    this.navigation.mainIndex = 0;
    this.navigation.mailboxCategory = 0;
    this.navigation.returnAssignmentId = '';
    this.avatar.cancelAvatarCrop();
  }

  private feedback(message: string): void {
    if (this.uiContext !== undefined) { StarwardFeedback.toast(this.uiContext, message); }
  }
}
