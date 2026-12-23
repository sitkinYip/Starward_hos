import { GameRepository } from '../business/GameRepository';
import { isRestoredSessionInvalid } from '../business/CredentialStore';
import { AssignmentDetail, AssignmentSummary, AvatarImage, AvatarUpload, GameFailure, Player,
  errorMessage } from '../business/Models';
import { GameplayPresentation, GameplaySnapshot } from '../business/GameplayModels';
import { GameplayViewModel } from './GameplayViewModel';
import { NarrativeViewModel } from './NarrativeViewModel';
import { StarLettersViewModel } from './StarLettersViewModel';
import { JourneyNotificationsViewModel } from './JourneyNotificationsViewModel';
import { HomeLettersViewModel } from './HomeLettersViewModel';
import { WearCompanionViewModel } from './WearCompanionViewModel';
import { ResolvedInvitation } from '../business/Invitation';
import { RewardsViewModel } from './RewardsViewModel';
import { createRequestIdentity } from '../platform/network/RequestIdentity';
import { ReadCancellation } from '../business/ReadCancellation';
import { PushDevice, PushStatus } from '../business/PushRegistration';
import { PushSubscriptionsViewModel } from './PushSubscriptionsViewModel';
import { ProgressWatchViewModel } from './ProgressWatchViewModel';
import { LobbyUnread } from './LobbyUnread';
import { GameReward } from '../business/GameReward';
import { MilestoneBookViewModel } from './milestones/MilestoneBookViewModel';
import { WidgetClearMode, WidgetSnapshot } from '../business/WidgetSnapshot';
import { WidgetRoute } from '../platform/routing/LaunchRoutes';
import { WidgetSync } from './WidgetSync';
import { AccountScoped } from './session/AccountScoped';
import { SESSION_REQUEST_FAILURE_MESSAGE } from './session/SessionFailures';
import { ProfileDraftCoordinator, ProfileDraftState } from './passport/ProfileDraftCoordinator';
import { PassportAccountView } from './passport/PassportAccountView';
import { AccountSecurityCoordinator, AccountSecurityState } from './passport/AccountSecurityCoordinator';
import { ASSIGNMENT_SYNC_INTERVAL_MS, LobbySyncCoordinator, LobbySyncState } from './lobby/LobbySyncCoordinator';
import { AssignmentBriefCoordinator, AssignmentBriefState } from './lobby/AssignmentBriefCoordinator';
import { WidgetRouteResolver } from './widgets/WidgetRouteResolver';

export function sessionClearMode(error: Object): WidgetClearMode {
  return error instanceof GameFailure && error.status === 401 &&
    !['ACCOUNT_DISABLED', 'PASSWORD_CHANGE_REQUIRED', 'SAVED_SESSION_MISMATCH'].includes(error.code) ? 'expired' : 'hide';
}

function loginConnectionMessage(error: Object): string {
  if (!(error instanceof GameFailure)) { return ''; }
  if (error.code === 'TLS_ERROR') { return '安全连接失败，请稍后重试。'; }
  if (error.code === 'TIMEOUT' || error.status === 408) { return '连接超时，请稍后重试。'; }
  if (error.code === 'NETWORK_ERROR') { return '网络连接中断，请检查网络后重试。'; }
  if (error.status === 429) { return '登录请求过于频繁，请稍后重试。'; }
  return error.status >= 500 ? '登录服务暂不可用，请稍后重试。' : '';
}

@ObservedV2
export class AppSessionViewModel implements ProfileDraftState, AccountSecurityState, LobbySyncState, AssignmentBriefState,
  PassportAccountView {
  @Trace gate: string = 'login';
  @Trace busy: boolean = false;
  @Trace error: string = '';
  @Trace errorCode: string = '';
  @Trace loginNetworkError: boolean = false;
  @Trace player: Player = new Player();
  @Trace items: AssignmentSummary[] = [];
  @Trace detail: AssignmentDetail = new AssignmentDetail();
  @Trace briefingPresentation: GameplayPresentation | null = null;
  @Trace listBusy: boolean = false;
  @Trace detailBusy: boolean = false;
  @Trace listError: string = '';
  @Trace lobbyHasList: boolean = false;
  @Trace showLobbySyncNotice: boolean = false;
  @Trace detailError: string = '';
  @Trace profileName: string = '';
  @Trace profileUpload: AvatarUpload | null = null;
  @Trace profilePreview: AvatarImage | null = null;
  @Trace profileBusy: boolean = false;
  @Trace profileError: string = '';
  @Trace profileSaved: boolean = false;
  @Trace avatarImage: AvatarImage | null = null;
  @Trace avatarBusy: boolean = false;
  @Trace avatarError: string = '';
  @Trace securityBusy: boolean = false;
  @Trace securityError: string = '';
  @Trace securitySaved: boolean = false;
  @Trace securityUnconfirmed: boolean = false;
  @Trace securitySuccessRevision: number = 0;
  @Trace now: number = Date.now();
  readonly dates: MilestoneBookViewModel = new MilestoneBookViewModel();
  readonly mode: string;
  readonly play: GameplayViewModel;
  readonly narrative: NarrativeViewModel;
  readonly starLetters: StarLettersViewModel;
  readonly journey: JourneyNotificationsViewModel;
  readonly homeLetters: HomeLettersViewModel;
  readonly wear: WearCompanionViewModel;
  readonly rewards: RewardsViewModel;
  readonly lobbyUnread: LobbyUnread = new LobbyUnread();
  readonly pushSubscriptions: PushSubscriptionsViewModel;
  readonly progressWatches: ProgressWatchViewModel;
  readonly onboardingSubscriptions: PushSubscriptionsViewModel;
  private readonly repository: GameRepository;
  private generation: number = 0;
  private restoreRead: ReadCancellation | null = null;
  private readonly accountModules: AccountScoped[];
  private readonly profile: ProfileDraftCoordinator;
  private readonly security: AccountSecurityCoordinator;
  private readonly lobby: LobbySyncCoordinator;
  private readonly briefing: AssignmentBriefCoordinator;
  private readonly widgetRoutes: WidgetRouteResolver;
  private widgets: WidgetSync | null = null;
  private widgetClear: Promise<void> | null = null;
  private expiredWidgetGeneration: number = -1;
  private clearMode: WidgetClearMode = 'hide';
  private rejectedWidgetGeneration: number = -1;

  constructor(repository: GameRepository,
    lobbySyncIntervalMs: number = ASSIGNMENT_SYNC_INTERVAL_MS) {
    this.repository = repository;
    this.mode = repository.mode;
    // 玩法、剧情和来信回调只传展示文案，保留原有的空错误码。
    const rejectSession = (message: string): void => this.endRejectedSession(message);
    const rejectPlayer = (error: Object): void => this.rejectPlayerSession(error);
    this.narrative = new NarrativeViewModel(repository, rejectSession);
    this.starLetters = new StarLettersViewModel(repository, rejectSession);
    this.journey = new JourneyNotificationsViewModel(repository, rejectSession,
      undefined, (count: number) => this.widgets?.acceptUnread(count));
    this.homeLetters = new HomeLettersViewModel(repository, rejectPlayer);
    this.wear = new WearCompanionViewModel(repository, this.homeLetters, rejectPlayer,
      (manual: boolean) => this.widgets?.refreshMilestones(manual ? 0 : 30000) ?? Promise.resolve());
    this.wear.dateSource = () => this.dates.watchChoice();
    this.dates.watchChanged = () => this.wear.datesChanged();
    this.rewards = new RewardsViewModel(repository, rejectPlayer,
      (rewards: GameReward[] | null) => this.widgets?.acceptRewards(rewards));
    this.pushSubscriptions = new PushSubscriptionsViewModel(repository, rejectPlayer);
    this.progressWatches = new ProgressWatchViewModel(repository, rejectPlayer);
    this.onboardingSubscriptions = new PushSubscriptionsViewModel(repository, rejectPlayer);
    this.play = new GameplayViewModel(repository, (snapshot: GameplaySnapshot) => {
      if (this.gate === 'home' && snapshot.detail.player === this.player.id) {
        this.briefing.publishDetail(snapshot.detail);
      }
    }, rejectSession, createRequestIdentity, (player: Player, rewardGranted: boolean, earnedXp: number) => {
      if (this.gate === 'home' && player.id === this.player.id) {
        // 判题返回的完整玩家状态使尚未完成的玩家读取失效。
        this.profile.invalidatePlayerReads();
        this.lobby.interruptPlayerPoll();
        this.acceptPlayer(player);
        this.wear.pulse(earnedXp);
        if (rewardGranted) { void this.widgets?.refreshRewards(); }
        this.lobby.schedulePlayerPoll();
      }
    }, () => this.gate === 'home' ? this.player : null, (id: string) => this.widgets?.removeAssignment(id));
    this.accountModules = [this.play, this.narrative, this.starLetters, this.journey, this.homeLetters, this.rewards,
      this.wear, this.lobbyUnread, this.pushSubscriptions, this.progressWatches, this.onboardingSubscriptions];

    const generation = (): number => this.generation;
    const acceptPlayer = (player: Player): void => this.acceptPlayer(player);
    this.profile = new ProfileDraftCoordinator(repository, this, {
      generation, rejectSession,
      acceptPlayer: (player: Player, avatarReplaced: boolean) => this.acceptPlayer(player, avatarReplaced),
      publishAvatar: (image: AvatarImage | null) => this.publishWidgetAvatar(image),
      pauseReads: () => this.lobby.interruptReads(),
      resumeReads: () => this.lobby.scheduleReads()
    });
    this.lobby = new LobbySyncCoordinator(repository, this, {
      generation, acceptPlayer,
      profileRevision: () => this.profile.revision(),
      canPollBriefing: () => this.briefing.canPollBriefing(),
      rejectPlayerSession: rejectPlayer,
      publishAssignments: (items: AssignmentSummary[]) => this.widgets?.refreshAssignments(items)
    }, lobbySyncIntervalMs);
    this.briefing = new AssignmentBriefCoordinator(repository, this, {
      generation,
      updatePlayerPolling: () => this.lobby.updatePlayerPolling(),
      interruptPlayerPoll: () => this.lobby.interruptPlayerPoll(),
      schedulePlayerPoll: () => this.lobby.schedulePlayerPoll(),
      rejectPlayerSession: rejectPlayer,
      acceptAssignment: (detail: AssignmentDetail, offset: number) => this.widgets?.acceptAssignment(detail, offset),
      removeAssignment: (id: string) => this.widgets?.removeAssignment(id)
    });
    this.security = new AccountSecurityCoordinator(repository, this, {
      generation,
      interruptReads: () => {
        this.profile.invalidatePlayerReads();
        this.lobby.interruptReads();
      },
      cancelAssignmentRead: () => this.briefing.cancelAssignmentRead(),
      resumeReads: () => {
        this.briefing.scheduleBriefingPoll();
        this.lobby.scheduleReads();
      },
      rotateSession: (player: Player, forced: boolean) => this.rotateSession(player, forced),
      refreshHome: () => {
        this.refreshDesktopWidgets();
        return this.refresh();
      },
      clearWidgets: () => this.clearWidgets(),
      logout: (waitForCleanup?: boolean) => this.logout(waitForCleanup)
    });
    this.widgetRoutes = new WidgetRouteResolver(repository, {
      owner: () => this.pushSyncOwner(), playerId: () => this.player.id, acceptPlayer, rejectPlayerSession: rejectPlayer,
      widgets: () => this.widgets, serverOffset: () => this.briefing.timeOffset()
    });
  }

  attachWidgets(owner: (id: string) => string,
    publish: (snapshot: WidgetSnapshot | null, avatarData?: ArrayBuffer | null, mode?: WidgetClearMode) => Promise<void>,
    avatarVersion?: () => string): void {
    if (this.widgets !== null) { return; }
    const widgets: WidgetSync = new WidgetSync(this.repository, owner, publish,
      (error: Object) => this.rejectPlayerSession(error), avatarVersion, this.dates);
    this.widgets = widgets;
    this.progressWatches.attachWidgets(widgets);
    this.repository.observeSessionLoss?.((failure: GameFailure) => {
      const generation = this.generation;
      this.rejectedWidgetGeneration = generation;
      const mode = sessionClearMode(failure);
      if (mode === 'expired') { this.expiredWidgetGeneration = generation; }
      void this.clearWidgets(mode).catch(() => {});
      // Clearing a widget read cancels its callback. Still close a rejected session in that case.
      setTimeout(() => {
        if (this.generation === generation && this.gate === 'home') { this.rejectPlayerSession(failure); }
      }, 0);
    });
    if (this.pushSyncOwner().length > 0 && this.rejectedWidgetGeneration !== this.generation) {
      widgets.acceptPlayer(this.player);
      if (this.avatarImage !== null) { this.publishWidgetAvatar(this.avatarImage); }
      if (this.lobbyHasList) { widgets.refreshAssignments(this.items); }
      if (this.rewards.loaded) { widgets.acceptRewards(this.rewards.entries); }
      widgets.acceptUnread(this.journey.unreadCount);
      this.refreshDesktopWidgets();
    }
  }

  refreshDesktopWidgets(): void {
    if (this.pushSyncOwner().length > 0) {
      void this.widgets?.refreshCompanion();
      void this.widgets?.refreshMilestones();
    }
  }

  detachWidgets(): void {
    this.widgets?.suspend();
    this.widgets = null;
  }

  async refreshDates(): Promise<void> { await this.widgets?.refreshMilestones(); }

  private clearWidgets(mode: WidgetClearMode = 'hide'): Promise<void> {
    if (this.widgets === null) { return Promise.resolve(); }
    if (this.widgetClear !== null && (this.clearMode === mode || this.clearMode === 'hide')) { return this.widgetClear; }
    this.clearMode = mode;
    const clearing = this.widgets.clear(mode).catch(() => {
      throw new GameFailure('WIDGET_CLEAR_ERROR', '桌面卡片摘要清理失败，请重试。');
    }).finally(() => { if (this.widgetClear === clearing) { this.widgetClear = null; } });
    this.widgetClear = clearing;
    return clearing;
  }

  private rejectPlayerSession(error: Object): void {
    if (sessionClearMode(error) === 'expired') { this.expiredWidgetGeneration = this.generation; }
    this.endRejectedSession(errorMessage(error, SESSION_REQUEST_FAILURE_MESSAGE),
      error instanceof GameFailure ? error.code : 'UNKNOWN_ERROR');
  }

  private endRejectedSession(message: string, code: string = ''): void {
    this.logout(false, this.expiredWidgetGeneration === this.generation ? 'expired' : 'hide');
    this.error = message;
    this.errorCode = code;
  }

  private bindAccountModules(owner: string, retainLobbyHistory: boolean = false): void {
    for (const accountModule of this.accountModules) {
      // 同一玩家轮换凭据时仍保留已确认的大厅未读记录。
      if (!retainLobbyHistory || accountModule !== this.lobbyUnread) { accountModule.bindOwner(owner); }
    }
  }

  private acceptPlayer(player: Player, avatarReplaced: boolean = false): void {
    const identityChanged: boolean = this.player.id !== player.id;
    const avatarChanged: boolean = avatarReplaced || identityChanged || this.player.avatar !== player.avatar;
    this.player = player;
    this.profile.acceptPlayerName(identityChanged);
    if (player.mustChangePassword) { void this.clearWidgets().catch(() => {}); }
    else if (!this.securityUnconfirmed && this.rejectedWidgetGeneration !== this.generation) {
      this.widgets?.acceptPlayer(player, avatarReplaced);
    }
    this.gate = player.mustChangePassword ? 'password' : 'home';
    this.bindAccountModules(player.mustChangePassword ? '' : player.id);
    this.play.setPlayerSyncFailed(false);
    this.profile.syncPlayerAvatar(avatarChanged, avatarReplaced);
    if (player.mustChangePassword) {
      this.lobby.setLobbyPolling(false);
      this.briefing.stopBriefingSync();
      this.lobby.setGameplayPlayerPolling(false);
      this.lobby.clearAssignments();
      this.briefing.clearDetail();
      this.detailError = '';
    }
  }

  private rotateSession(player: Player, forced: boolean): number {
    // 凭据轮换后，旧请求即使属于同一玩家也不能发布结果。
    const generation: number = ++this.generation;
    if (forced) {
      this.briefing.cancelAssignmentRead();
    } else {
      this.play.reset();
      this.bindAccountModules('', true);
      this.profile.invalidateAvatarRead();
    }
    this.listBusy = false;
    this.acceptPlayer(player);
    return generation;
  }

  openProfile(): void { this.profile.openProfile(); }

  editProfileName(value: string): void { this.profile.editProfileName(value); }

  selectProfileAvatar(upload: AvatarUpload | null): void { this.profile.selectProfileAvatar(upload); }

  reportProfileError(message: string): void { this.profile.reportProfileError(message); }

  reportAvatarDecodeFailure(image: AvatarImage): void { this.profile.reportAvatarDecodeFailure(image); }

  private publishWidgetAvatar(image: AvatarImage | null): void {
    if (this.widgets === null || this.rejectedWidgetGeneration === this.generation) { return; }
    this.widgets.acceptAvatar(this.player, image?.data ?? null);
  }

  loadAvatar(forceRefresh: boolean = false): Promise<void> { return this.profile.loadAvatar(forceRefresh); }

  saveProfile(): Promise<void> { return this.profile.saveProfile(); }

  clearSecurityFeedback(): void { this.security.clearFeedback(); }

  changeAccountPassword(oldPassword: string, password: string, confirmation: string): Promise<void> {
    return this.security.changeAccountPassword(oldPassword, password, confirmation);
  }

  async restoreSession(): Promise<void> {
    if (this.mode !== 'https' || this.busy || (this.gate !== 'login' && this.gate !== 'restore-error')) { return; }
    const generation: number = ++this.generation;
    const read: ReadCancellation = new ReadCancellation();
    this.restoreRead = read;
    this.gate = 'restoring';
    this.busy = true;
    this.error = '';
    this.errorCode = '';
    this.loginNetworkError = false;
    try {
      const player: Player | null = await this.repository.restoreSession(read);
      if (generation !== this.generation) { return; }
      if (player === null) {
        await this.clearWidgets('restore').catch(() => {});
        if (generation !== this.generation) { return; }
        this.gate = 'login';
        return;
      }
      this.acceptPlayer(player);
      if (!player.mustChangePassword) {
        this.refreshDesktopWidgets();
        await this.lobby.refreshHome(false);
      }
    } catch (error) {
      if (generation === this.generation) {
        this.errorCode = error instanceof GameFailure ? error.code : 'UNKNOWN_ERROR';
        if (this.errorCode === 'CREDENTIAL_CLEAR_ERROR') {
          void this.clearWidgets().catch(() => {});
          this.gate = 'signout-error';
          this.error = errorMessage(error as Object, SESSION_REQUEST_FAILURE_MESSAGE);
        } else if (isRestoredSessionInvalid(error as Object)) {
          void this.clearWidgets(sessionClearMode(error as Object)).catch(() => {});
          this.gate = 'login';
          this.error = '登录已失效，请重新登录。';
        } else {
          this.gate = 'restore-error';
          this.error = errorMessage(error as Object, SESSION_REQUEST_FAILURE_MESSAGE);
        }
      }
    } finally {
      if (generation === this.generation) {
        this.restoreRead = null;
        this.busy = false;
      }
    }
  }

  async login(account: string, password: string, beforeEnterHome?: (player: Player) => void): Promise<void> {
    if (this.busy || this.gate !== 'login') {
      return;
    }
    this.loginNetworkError = false;
    if (account.trim().length === 0 || password.length === 0) {
      this.error = '请输入账号和密码。';
      this.errorCode = 'VALIDATION_ERROR';
      return;
    }
    const generation: number = ++this.generation;
    this.busy = true;
    this.error = '';
    this.errorCode = '';
    try {
      if (this.widgets !== null) { await this.clearWidgets('restore'); }
      if (generation !== this.generation) { return; }
      const player: Player = await this.repository.login(account, password);
      if (generation !== this.generation) {
        return;
      }
      if (!player.mustChangePassword) {
        try {
          beforeEnterHome?.(player);
        } catch {
          // 系统表单处理失败时继续完成已确认的登录。
        }
      }
      this.acceptPlayer(player);
      if (!player.mustChangePassword) {
        this.refreshDesktopWidgets();
        await this.refresh();
      }
    } catch (error) {
      if (generation === this.generation) {
        const connectionMessage: string = loginConnectionMessage(error as Object);
        this.loginNetworkError = connectionMessage.length > 0;
        this.error = this.loginNetworkError ? connectionMessage : errorMessage(error as Object, SESSION_REQUEST_FAILURE_MESSAGE);
        this.errorCode = error instanceof GameFailure ? error.code : 'UNKNOWN_ERROR';
        if (this.errorCode === 'CREDENTIAL_CLEAR_ERROR') { this.gate = 'signout-error'; }
      }
    } finally {
      if (generation === this.generation) {
        this.busy = false;
      }
    }
  }

  clearLoginInputError(): void {
    if (this.gate === 'login' && !this.busy && !this.loginNetworkError) {
      this.error = '';
      this.errorCode = '';
    }
  }

  changePassword(oldPassword: string, password: string, confirmation: string,
    beforeCredentialRecovery?: () => void): Promise<void> {
    return this.security.changeForcedPassword(oldPassword, password, confirmation, beforeCredentialRecovery);
  }

  refresh(includeAssignments: boolean = true): Promise<void> {
    if (this.pushSyncOwner().length > 0) { void this.widgets?.refreshMilestones(); }
    return this.lobby.refreshHome(true, includeAssignments);
  }

  setLobbyPolling(active: boolean): void { this.lobby.setLobbyPolling(active); }

  setHomeFeedActive(active: boolean): void { this.lobby.setHomeFeedActive(active); }

  usesHomeFeed(): boolean { return this.lobby.usesHomeFeed(); }

  dismissLobbySyncNotice(): void { this.lobby.dismissLobbySyncNotice(); }

  setGameplayPlayerPolling(active: boolean): void { this.lobby.setGameplayPlayerPolling(active); }

  setBriefingPolling(id: string): void { this.briefing.setBriefingPolling(id); }

  stopBriefingSync(): void { this.briefing.stopBriefingSync(); }

  enterAssignment(id: string): Promise<void> { return this.briefing.enterAssignment(id); }

  openAssignment(id: string): Promise<void> { return this.briefing.openAssignment(id); }

  tick(): void { this.briefing.tick(); }

  resolveInvitation(code: string, read: ReadCancellation): Promise<ResolvedInvitation> {
    return this.repository.resolveInvitation(code, read);
  }

  attachPush(device: PushDevice): void { this.repository.attachPush?.(device); }

  retryPushRemoval(): void {
    if (this.gate === 'login' && !this.busy) { this.repository.retryPushRemoval?.(); }
  }

  pushSyncOwner(): string {
    if (this.gate !== 'home' || this.securityBusy || this.securityUnconfirmed || this.player.id.length === 0) {
      return '';
    }
    return `${this.generation}:${this.player.id}`;
  }

  async syncPush(force: boolean): Promise<PushStatus> {
    if (this.pushSyncOwner().length === 0) { return 'unknown'; }
    return await this.repository.syncPush?.(force) ?? 'unknown';
  }

  async matchesPushProfile(profileId: string): Promise<boolean> {
    if (this.gate !== 'home' || this.securityBusy || this.securityUnconfirmed) { return false; }
    return await this.repository.matchesPushProfile?.(profileId) ?? false;
  }

  confirmWidgetRoute(route: WidgetRoute): Promise<boolean> {
    return this.widgetRoutes.confirm(route);
  }

  /** 清除当前账号的内存请求与状态，保留已存储的登录凭据。 */
  suspendSession(privacySuspended: boolean = true): void {
    if (this.gate === 'signout' || this.gate === 'signout-error') { return; }
    this.repository.suspendSession?.();
    if (privacySuspended) { void this.clearWidgets().catch(() => {}); }
    this.gate = 'login';
    this.clearSessionState();
  }

  logout(waitForCleanup: boolean = false, mode: WidgetClearMode = 'hide'): void {
    if (this.gate === 'signout') { return; }
    const clearing: Promise<void> = Promise.all([this.clearWidgets(mode), this.repository.logout()]).then(() => {});
    this.gate = this.mode === 'https' || waitForCleanup ? 'signout' : 'login';
    const generation: number = this.clearSessionState();
    void this.finishLogout(clearing, generation);
  }

  private clearSessionState(): number {
    const generation: number = ++this.generation;
    const restore: ReadCancellation | null = this.restoreRead;
    this.restoreRead = null;
    restore?.cancel();
    this.lobby.setLobbyPolling(false);
    this.lobby.setHomeFeedActive(false);
    this.briefing.stopBriefingSync();
    this.lobby.setGameplayPlayerPolling(false);
    this.play.reset();
    this.bindAccountModules('');
    this.busy = false;
    this.error = '';
    this.errorCode = '';
    this.loginNetworkError = false;
    this.player = new Player();
    this.lobby.clearAssignments();
    this.listBusy = false;
    this.briefing.reset();
    this.profile.reset();
    this.security.reset();
    return generation;
  }

  private async finishLogout(clearing: Promise<void>, generation: number): Promise<void> {
    try {
      await clearing;
      if (generation === this.generation && this.gate === 'signout') { this.gate = 'login'; }
    } catch (error) {
      if (generation === this.generation) {
        this.gate = 'signout-error';
        this.error = errorMessage(error as Object, SESSION_REQUEST_FAILURE_MESSAGE);
        this.errorCode = error instanceof GameFailure ? error.code : 'UNKNOWN_ERROR';
      }
    }
  }
}
