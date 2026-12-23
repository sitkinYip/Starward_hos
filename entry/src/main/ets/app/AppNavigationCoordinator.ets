import { parseInternalJourneyLink, InternalJourneyTarget } from '../business/InternalLinks';
import { StarLetterEntry } from '../business/StarLetters';
import { AssignmentRouteState } from '../features/lobby/AssignmentRouteState';
import { NarrativeRoute } from '../features/NarrativeViewModel';
import { AppSessionViewModel } from '../features/AppSessionViewModel';
import { StarwardMotion } from '../ui/core/StarwardMotion';
import { canSelectMainTab, hasJourneySession, isAssignmentDestinationActive, isAssignmentDestinationAuthorized,
  isHomeGateActive, isLobbyTabVisible, isMainTabsReadScope, isProfileTabAccessible, isRewardsTabVisible,
  isSecureRouteReady, isVerifiedHomeGate } from './AppGatePolicy';
import { HostedPrivacyCoordinator } from './HostedPrivacyCoordinator';

export interface AppNavigationActions {
  foreground: () => boolean;
  feedback: (message: string) => void;
  lobbyScopeChanged: () => void;
  scopeChanged: () => void;
  suppressPushOnboarding: () => void;
}

@ObservedV2
export class AppNavigationCoordinator {
  readonly paths: NavPathStack = new NavPathStack();
  @Trace assignment: AssignmentRouteState = new AssignmentRouteState();
  @Trace mainIndex: number = 0;
  @Trace history: boolean = false;
  @Trace mailboxCategory: number = 0;
  @Trace returnAssignmentId: string = '';
  @Trace navigationDepth: number = 0;
  @Trace lobbyRouteTransitioning: boolean = false;
  private starLettersInterrupted: boolean = false;
  private readonly vm: AppSessionViewModel;
  private readonly privacy: HostedPrivacyCoordinator;
  private readonly motion: StarwardMotion;
  private readonly actions: AppNavigationActions;

  constructor(vm: AppSessionViewModel, privacy: HostedPrivacyCoordinator, motion: StarwardMotion, actions: AppNavigationActions) {
    this.vm = vm;
    this.privacy = privacy;
    this.motion = motion;
    this.actions = actions;
  }

  homeGateActive(): boolean { return isHomeGateActive(this.privacy.allowed, this.vm.gate); }

  secureRoutesReady(): boolean {
    return isSecureRouteReady(this.privacy.allowed, this.vm.gate, this.vm.securityBusy, this.vm.securityUnconfirmed);
  }

  private verifiedHome(): boolean {
    return this.privacy.allowed && isVerifiedHomeGate(this.vm.gate, this.vm.securityUnconfirmed);
  }

  profileActive(): boolean {
    return isProfileTabAccessible(this.homeGateActive(), this.mainIndex, this.navigationDepth);
  }

  lobbyVisible(): boolean {
    return isLobbyTabVisible(this.verifiedHome(), this.actions.foreground(), this.mainIndex, this.paths.size(),
      this.lobbyRouteTransitioning);
  }

  rewardsVisible(): boolean {
    return isRewardsTabVisible(this.verifiedHome(), this.actions.foreground(), this.mainIndex, this.paths.size(),
      this.vm.narrative.route !== null);
  }

  private journeySessionScope(): boolean { return hasJourneySession(this.secureRoutesReady(), this.vm.player.id); }

  journeySessionReady(): boolean { return this.actions.foreground() && this.journeySessionScope(); }

  mainTabsReadScope(): boolean {
    return isMainTabsReadScope(this.journeySessionScope(), this.paths.size(), this.lobbyRouteTransitioning,
      this.vm.narrative.route !== null);
  }

  mainTabsReading(): boolean { return this.actions.foreground() && this.mainTabsReadScope(); }

  assignmentDestinationActive(): boolean {
    return isAssignmentDestinationActive(this.verifiedHome(), this.actions.foreground(),
      this.assignment.gameplayDestinationShown, this.assignment.selectedId);
  }

  assignmentAuthorized(): boolean {
    return isAssignmentDestinationAuthorized(this.verifiedHome(), this.assignment.selectedId,
      this.assignment.gameplayDestinationShown || this.vm.narrative.route !== null, this.vm.detail, this.vm.player.id);
  }

  canSelectMain(index: number): boolean {
    return this.vm.gate === 'home' && this.paths.size() === 0 && this.allowTab(index);
  }

  openLobbyPassport(): void {
    if (this.vm.gate === 'home' && this.mainIndex === 0 && this.paths.size() === 0) { this.selectMain(3); }
  }

  private allowTab(index: number): boolean {
    if (canSelectMainTab(index, this.vm.securityUnconfirmed)) { return true; }
    this.actions.feedback('请先退出并重新登录，确认密码修改结果。');
    return false;
  }

  private beginRouteTransition(): void {
    // 入栈前同步停掉通知引导，避免转场消耗仅有一次的本机记录。
    this.lobbyRouteTransitioning = true;
    this.actions.suppressPushOnboarding();
  }

  goMain(index: number, animated: boolean = true): void {
    if (this.vm.gate !== 'home') {
      return;
    }
    const gameplayVisible: boolean = this.vm.play.visible;
    if (!this.allowTab(index)) { return; }
    if (this.paths.size() > 0 && this.assignment.selectedId.length > 0) {
      this.returnAssignmentId = this.assignment.selectedId;
    }
    this.assignment.atmosphere.release();
    this.vm.stopBriefingSync();
    this.vm.narrative.close();
    this.vm.play.leave();
    this.vm.journey.setPolling(false);
    this.vm.journey.leaveRoute(this.assignment.selectedId);
    this.paths.clear(animated && !this.motion.reduced);
    this.selectMain(index);
    if (gameplayVisible) {
      this.vm.refresh();
    }
  }

  selectMain(index: number): void {
    if (!this.allowTab(index)) { return; }
    if (this.mainIndex !== index) {
      if (this.mainIndex === 2) {
        this.vm.starLetters.suspend();
        this.vm.journey.close();
      }
      this.mainIndex = index;
      this.actions.scopeChanged();
      if (index === 2) { this.refreshVisibleMailboxArchive(); }
    }
    if (index === 3) { this.vm.openProfile(); }
  }

  selectMailboxCategory(index: number): void {
    if ((index !== 0 && index !== 1 && index !== 2) || this.mailboxCategory === index) { return; }
    this.vm.starLetters.suspend();
    this.mailboxCategory = index;
    if ((index === 1 && !this.vm.starLetters.letters.ready) || (index === 2 && !this.vm.starLetters.clues.ready)) {
      this.refreshVisibleMailboxArchive();
    }
  }

  refreshVisibleMailboxArchive(): void {
    if (this.mainIndex === 2 && this.mailboxCategory !== 0 && this.mainTabsReading()) {
      void this.vm.starLetters.refresh(this.mailboxCategory === 2 ? 'session_clues' : 'star_letters');
    }
  }

  leaveGameplay(popPath: boolean = true): void {
    const gameplayVisible: boolean = this.vm.play.visible;
    this.assignment.celebrationTone = 'none';
    this.assignment.atmosphere.release();
    this.vm.stopBriefingSync();
    this.vm.journey.setPolling(false);
    this.vm.journey.leaveRoute(this.assignment.selectedId);
    this.vm.play.leave();
    if (popPath) {
      this.paths.pop(!this.motion.reduced);
    }
    if (gameplayVisible) {
      this.vm.refresh();
    }
  }

  openFinaleNarrative(assignmentId: string, contentId: string): void {
    if (!isVerifiedHomeGate(this.vm.gate, this.vm.securityUnconfirmed) ||
      !this.vm.play.canOpenFinaleNarrative(assignmentId, contentId)) { return; }
    const route: NarrativeRoute = new NarrativeRoute(assignmentId, contentId);
    if (!this.vm.narrative.open(route)) { return; }
    this.vm.play.cancelAutomaticClues();
    this.paths.pushPath({ name: 'narrative', param: route }, !this.motion.reduced);
  }

  openStarLetter(entry: StarLetterEntry): void {
    if (!this.actions.foreground() || !isVerifiedHomeGate(this.vm.gate, this.vm.securityUnconfirmed) || this.mainIndex !== 2 ||
      this.mailboxCategory !== 1 || this.paths.size() !== 0 ||
      !this.vm.starLetters.canOpen(entry.assignmentId, entry.contentId)) { return; }
    const route: NarrativeRoute = new NarrativeRoute(entry.assignmentId, entry.contentId, 'star-letters');
    if (!this.vm.narrative.open(route)) { return; }
    this.starLettersInterrupted = this.vm.starLetters.letters.loading && !this.vm.starLetters.letters.loadingMore;
    this.vm.starLetters.suspend();
    this.paths.pushPath({ name: 'narrative', param: route }, !this.motion.reduced);
  }

  openQuestClue(assignmentId: string, clueId: string, contentId: string): boolean {
    const names: string[] = this.paths.getAllPathName();
    if (!this.actions.foreground() || !isVerifiedHomeGate(this.vm.gate, this.vm.securityUnconfirmed) ||
      names[names.length - 1] !== 'assignment' ||
      !this.vm.play.canOpenNarrativeClue(assignmentId, clueId, contentId)) { return false; }
    const route: NarrativeRoute = new NarrativeRoute(assignmentId, contentId, 'quest-clue');
    if (!this.vm.narrative.open(route)) { return false; }
    this.vm.play.cancelAutoAdvance();
    this.paths.pushPath({ name: 'narrative', param: route }, !this.motion.reduced);
    return true;
  }

  openJourneyLink(href: string): boolean {
    if (!this.actions.foreground() || !isVerifiedHomeGate(this.vm.gate, this.vm.securityUnconfirmed) ||
      this.vm.narrative.route !== null) { return false; }
    const target: InternalJourneyTarget = parseInternalJourneyLink(href);
    switch (target.kind) {
      case 'invalid': return false;
      case 'narrative': {
        const route: NarrativeRoute = new NarrativeRoute(target.assignmentId, target.contentId, 'journey');
        if (!this.vm.narrative.open(route)) { return false; }
        this.vm.journey.pauseReads();
        this.vm.journey.close();
        this.vm.journey.clearRouteArchive();
        this.vm.play.cancelAutoAdvance();
        this.paths.pushPath({ name: 'narrative', param: route }, !this.motion.reduced);
        return true;
      }
      case 'assignment':
        this.vm.journey.close();
        if (!this.vm.play.visible || target.assignmentId !== this.assignment.selectedId) {
          this.paths.clear(!this.motion.reduced);
          void this.openAssignment(target.assignmentId);
        }
        return true;
      default:
        this.vm.journey.close();
        this.goMain(target.kind === 'lobby' ? 0 : target.kind === 'rewards' ? 1 : target.kind === 'letters' ? 2 : 3);
        return true;
    }
  }

  closeNarrative(): boolean {
    const names: string[] = this.paths.getAllPathName();
    if (names[names.length - 1] !== 'narrative') { return false; }
    const route: NarrativeRoute | null = this.vm.narrative.route;
    const lost: boolean = this.vm.narrative.accessLost;
    const interrupted: boolean = this.starLettersInterrupted;
    this.starLettersInterrupted = false;
    this.vm.narrative.close();
    this.paths.pop(!this.motion.reduced);
    if (route?.source === 'star-letters') {
      if (lost) { this.vm.starLetters.hideEntry(route.assignmentId, route.contentId); }
      if (interrupted || lost) { this.refreshVisibleMailboxArchive(); }
    } else if (route?.source === 'quest-clue' && lost && this.actions.foreground() && this.vm.gate === 'home') {
      this.vm.play.refresh();
    }
    return true;
  }

  async openAssignment(id: string): Promise<void> {
    if (this.vm.gate !== 'home') {
      return;
    }
    if (this.vm.securityUnconfirmed) {
      this.actions.feedback('请先退出并重新登录，确认密码修改结果。');
      return;
    }
    this.beginRouteTransition();
    this.selectMain(0);
    this.assignment.atmosphere.release();
    this.vm.stopBriefingSync();
    this.assignment.gameplayDestinationShown = false;
    this.assignment.gameplayTitleHidden = false;
    this.assignment.gameplayTitleCovered = false;
    this.assignment.celebrationTone = 'none';
    this.assignment.selectedId = id;
    this.vm.journey.setPolling(false);
    this.vm.journey.clearRouteArchive();
    this.vm.narrative.close();
    this.vm.play.leave();
    this.paths.pushPath({ name: 'assignment', param: ++this.assignment.assignmentDestinationRevision }, !this.motion.reduced);
    this.actions.lobbyScopeChanged();
    await this.vm.openAssignment(id);
  }

  openMilestones(formId?: string): void {
    if (!this.secureRoutesReady()) { return; }
    const onTop = this.topDestination() === 'milestones';
    // Even an unbound form (empty ID) has already played the system's launch animation.
    const fromForm = formId !== undefined;
    if (fromForm && !onTop) { this.goMain(3, false); }
    this.vm.dates.open(formId);
    void this.vm.refreshDates();
    if (onTop) { return; }
    this.beginRouteTransition();
    this.paths.pushPath({ name: 'milestones', param: fromForm ? 'form' : 'passport' },
      !this.motion.reduced && !fromForm);
  }

  closeMilestones(): boolean {
    if (this.topDestination() !== 'milestones') { return false; }
    if (!this.vm.dates.back()) { this.paths.pop(!this.motion.reduced); }
    return true;
  }

  openSettings(): void {
    if (!this.homeGateActive() || this.settingsOnTop()) {
      return;
    }
    this.beginRouteTransition();
    this.paths.pushPath({ name: 'settings' }, !this.motion.reduced);
  }

  closeSettings(): boolean {
    if (!this.settingsOnTop()) { return false; }
    this.paths.pop(!this.motion.reduced);
    return true;
  }

  openProgressWatches(id: string = ''): void {
    if (!this.secureRoutesReady()) { return; }
    const onTop: boolean = this.topDestination() === 'progress-watches';
    if (id.length > 0) { this.vm.progressWatches.selectFromPush(id, onTop); }
    if (onTop) { return; }
    if (id.length === 0 && (!this.settingsOnTop() || !this.vm.progressWatches.settingsVisible)) { return; }
    this.beginRouteTransition();
    this.paths.pushPath({ name: 'progress-watches' }, !this.motion.reduced);
  }

  closeProgressWatches(): boolean {
    if (this.topDestination() !== 'progress-watches') { return false; }
    this.paths.pop(!this.motion.reduced);
    return true;
  }

  topDestination(): string {
    const destinations: string[] = this.paths.getAllPathName();
    return destinations[destinations.length - 1] ?? '';
  }

  settingsOnTop(): boolean {
    return this.topDestination() === 'settings';
  }
}
