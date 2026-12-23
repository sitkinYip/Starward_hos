import { decodeMilestones } from './MilestoneDecoder';
import { MilestoneCalendar, WearAwakening, WearCompanionConfig } from 'wear_common';
import { decodeWearConfig, validateWearReceipt } from './WearConfigDecoder';
import { GameRepository } from '../business/GameRepository';
import { CredentialStore, isRestoredSessionInvalid, SavedSession } from '../business/CredentialStore';
import { GameplayAnswerResult, GameplayLevel, GameplayMinigameStartResult, GameplayMinigameSubmitInput,
  GameplaySnapshot } from '../business/GameplayModels';
import { isMinigameSubmitInput } from '../business/MinigameProtocol';
import { NarrativeContent } from '../business/NarrativeModels';
import { MAILBOX_ARCHIVE_LIMIT, MailboxArchiveCategory, MailboxArchivePage, MailboxClueDetail } from '../business/StarLetters';
import { decodeGameplay, decodeGameplayAnswer, decodeMinigameStart } from './GameplayDecoder';
import { decodeMailboxArchive, decodeMailboxClue } from './MailboxDecoder';
import { decodeNarrative } from './NarrativeDecoder';
import { AssignmentDetail, AssignmentSummary, AvatarImage, AvatarUpload, GameFailure, Player,
  validatePasswordChange } from '../business/Models';
import { HttpTransport, NativeHttpTransport } from '../platform/network/HttpTransport';
import { ReadCancellation } from '../business/ReadCancellation';
import { GameNotification } from '../business/GameNotification';
import { GameReward } from '../business/GameReward';
import { LobbyFeed } from '../business/LobbyFeed';
import { HomeLetter, HomeLetterAckCommand, HomeLetterAckResult, isHomeLetterId } from '../business/HomeLetter';
import { isInvitationCode, ResolvedInvitation } from '../business/Invitation';
import { decodeInvitation } from './InvitationDecoder';
import { decodeHomeLetterAck, decodeDirectLetter, decodeGlobalLetters } from './HomeLetterDecoder';
import { ProgressWatchCommand, ProgressWatchDetail, ProgressWatchList } from '../business/ProgressWatch';
import { PushDevice, PushRegistration, PushStatus } from '../business/PushRegistration';
import { JourneyPushSubscription, PERSONAL_JOURNEY_SCOPE, PushSubscriptionCommand } from '../business/PushSubscription';
import { decodeJourneyPushSubscription } from './PushSubscriptionDecoder';
import { decodeAssignment, decodeAssignments, decodeLogin, decodePassword, decodePlayer,
  decodeLobbyFeed, decodeNotificationReceipt, decodeNotificationReceipts, decodeNotifications, decodeRewards,
  decodeProgressWatchDetail, decodeProgressWatchList, LoginResult, PasswordResult } from './DtoDecoder';
import { AuthenticatedHttpClient } from './AuthenticatedHttpClient';
import { PlayerProfileClient } from './PlayerProfileClient';
import { SessionCredentialManager } from './SessionCredentialManager';

const PROGRESS_WATCH_PATH: string = '/api/questions/v1/me/progress-watches';

export class HttpsGameRepository implements GameRepository {
  readonly mode: string = 'https';
  private readonly session: SessionCredentialManager;
  private readonly http: AuthenticatedHttpClient;
  private readonly profile: PlayerProfileClient;
  private push: PushRegistration | null = null;

  constructor(baseUrl: string, transport: HttpTransport = new NativeHttpTransport(), probeBoundary: boolean = false,
    credentials: CredentialStore | null = null) {
    this.session = new SessionCredentialManager(credentials);
    this.http = new AuthenticatedHttpClient(baseUrl, transport, probeBoundary, this.session, () => this.logout());
    this.profile = new PlayerProfileClient(this.session, this.http);
  }

  observeSessionLoss(listener: (failure: GameFailure) => void): void { this.http.observeSessionLoss(listener); }

  async restoreSession(cancellation?: ReadCancellation): Promise<Player | null> {
    if (!this.session.hasCredentialStore) { return null; }
    this.resetSession();
    const generation: number = this.session.generation;
    let saved: SavedSession | null;
    try {
      saved = await this.session.readCredential(generation);
    } catch (error) {
      this.session.assertCurrent(generation);
      const locked: boolean = error instanceof GameFailure && error.code === 'SESSION_STORAGE_LOCKED';
      throw new GameFailure('CREDENTIAL_READ_ERROR', locked ? '请解锁设备后重试恢复登录。' :
        '未能读取本机登录状态，请重试。');
    }
    this.session.assertCurrent(generation);
    if (saved === null) {
      this.removePush();
      return null;
    }

    let player: Player;
    try {
      if (saved.token.length === 0 || saved.playerId.length === 0) {
        throw new GameFailure('SAVED_SESSION_MISMATCH', '本机登录记录无效，请重新登录。', 401);
      }
      const response: string = await this.http.request('/api/questions/v1/me', 'GET', '', generation,
        cancellation, saved.token, false);
      this.session.assertCurrent(generation);
      player = decodePlayer(response);
      if (player.id !== saved.playerId) {
        throw new GameFailure('SAVED_SESSION_MISMATCH', '本机登录记录无效，请重新登录。', 401);
      }
    } catch (error) {
      this.session.assertCurrent(generation);
      if (isRestoredSessionInvalid(error as Object)) {
        await this.logout();
      }
      throw error as Error;
    }
    this.session.acceptSession(saved, player);
    return player;
  }

  async login(account: string, password: string): Promise<Player> {
    this.resetSession();
    const generation: number = this.session.generation;
    if (this.session.hasCredentialStore) {
      await this.session.clearCredential();
      this.session.assertCurrent(generation);
    }
    const auth: LoginResult = decodeLogin(await this.http.request('/api/collections/game_players/auth-with-password',
      'POST', JSON.stringify({ identity: account.trim().toLowerCase(), password }), generation, undefined, ''));
    const player: Player = decodePlayer(await this.http.request('/api/questions/v1/me', 'GET', '', generation,
      undefined, auth.token));
    this.session.assertCurrent(generation);
    if (player.id !== auth.playerId) {
      throw new GameFailure('CONTRACT_ERROR', '登录身份与玩家资料不一致，请重新登录。');
    }
    const session: SavedSession = new SavedSession(auth.token, player.id);
    if (this.session.hasCredentialStore) { await this.session.saveCredential(session, generation); }
    this.session.assertCurrent(generation);
    this.session.acceptSession(session, player);
    return player;
  }

  me(cancellation?: ReadCancellation): Promise<Player> { return this.profile.me(cancellation); }

  async changePassword(oldPassword: string, password: string, confirmation: string): Promise<Player> {
    this.session.requireSession();
    const validation: string = validatePasswordChange(oldPassword, password, confirmation);
    if (validation.length > 0) {
      throw new GameFailure('VALIDATION_ERROR', validation);
    }
    const owner: string = this.session.playerId;
    // 提交前切换代次。响应丢失时服务端可能已改密，写入只提交一次。
    const generation: number = this.session.beginPasswordChange();
    try {
      const result: PasswordResult = decodePassword(await this.http.request('/api/questions/v1/me/change-password',
        'POST', JSON.stringify({ oldPassword, password, passwordConfirm: confirmation }), generation));
      this.session.assertCurrent(generation);
      if (result.player.id !== owner) {
        throw new GameFailure('CONTRACT_ERROR', '服务返回的玩家身份不一致。');
      }
      if (this.session.hasCredentialStore) {
        try {
          await this.session.saveCredential(new SavedSession(result.token, result.player.id), generation);
        } catch (error) {
          this.session.assertCurrent(generation);
          this.resetSession();
          if (error instanceof GameFailure && error.code === 'CREDENTIAL_CLEAR_ERROR') {
            throw new GameFailure('CREDENTIAL_CLEAR_ERROR', '密码已修改。请重试清除登录记录，再用新密码登录。');
          }
          throw new GameFailure('PASSWORD_CHANGED_SESSION_NOT_SAVED',
            '密码已修改，但未能保存登录状态。请使用新密码重新登录。');
        }
      }
      this.session.assertCurrent(generation);
      this.session.replaceToken(result.token);
      this.push?.invalidate();
      this.session.rememberAvatar(result.player, true);
      return result.player;
    } finally {
      this.session.finishPasswordChange(generation, owner);
    }
  }

  updateProfile(displayName: string, avatar: AvatarUpload | null = null): Promise<Player> {
    return this.profile.updateProfile(displayName, avatar);
  }

  avatar(forceRefresh: boolean = false): Promise<AvatarImage | null> { return this.profile.avatar(forceRefresh); }

  async assignments(cancellation?: ReadCancellation): Promise<AssignmentSummary[]> {
    const generation: number = this.session.requireSession();
    const items: AssignmentSummary[] = decodeAssignments(await this.http.request('/api/questions/v1/assignments',
      'GET', '', generation, cancellation));
    for (let i: number = 0; i < items.length; i++) {
      if (items[i].player !== this.session.playerId) {
        throw new GameFailure('CONTRACT_ERROR', '服务返回的场次身份不一致。');
      }
    }
    return items;
  }

  async journeyPushSubscription(cancellation?: ReadCancellation): Promise<JourneyPushSubscription> {
    const generation: number = this.session.requireSession();
    return decodeJourneyPushSubscription(await this.http.request('/api/questions/v1/me/push/journey-subscription',
      'GET', '', generation, cancellation));
  }

  async updateJourneyPushSubscription(command: PushSubscriptionCommand): Promise<JourneyPushSubscription> {
    const generation: number = this.session.requireSession();
    if (command.scope !== PERSONAL_JOURNEY_SCOPE || command.requestId.length === 0 || command.requestId.length > 100 ||
      !Number.isInteger(command.expectedRevision) || command.expectedRevision < 0 ||
      command.expectedRevision > Number.MAX_SAFE_INTEGER || (command.pushEnabled && !command.subscribed)) {
      throw new GameFailure('VALIDATION_ERROR', '无法确认本次订阅操作，请重新打开设置。');
    }
    return decodeJourneyPushSubscription(await this.http.request('/api/questions/v1/me/push/journey-subscription',
      'PUT', JSON.stringify(command), generation));
  }

  async progressWatches(cancellation?: ReadCancellation): Promise<ProgressWatchList> {
    const generation: number = this.session.requireSession();
    return decodeProgressWatchList(await this.http.request(PROGRESS_WATCH_PATH, 'GET', '', generation, cancellation));
  }

  async progressWatch(id: string, cancellation?: ReadCancellation): Promise<ProgressWatchDetail> {
    const generation: number = this.session.requireSession();
    const path: string = PROGRESS_WATCH_PATH + '/' + encodeURIComponent(id);
    return decodeProgressWatchDetail(await this.http.request(path, 'GET', '', generation, cancellation), id);
  }

  async updateProgressWatch(id: string, command: ProgressWatchCommand): Promise<ProgressWatchDetail> {
    const generation: number = this.session.requireSession();
    const path: string = PROGRESS_WATCH_PATH + '/' + encodeURIComponent(id);
    return decodeProgressWatchDetail(await this.http.request(path, 'PUT', JSON.stringify(command), generation), id);
  }

  async assignment(id: string): Promise<AssignmentDetail> {
    const generation: number = this.session.requireSession();
    const detail: AssignmentDetail = decodeAssignment(await this.http.request('/api/questions/v1/assignments/' +
      encodeURIComponent(id), 'GET', '', generation));
    if (detail.id !== id || detail.player !== this.session.playerId) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回的场次身份不一致。');
    }
    return detail;
  }

  private acceptGameplay(body: string, id: string, generation: number): GameplaySnapshot {
    const snapshot: GameplaySnapshot = decodeGameplay(body);
    this.session.assertCurrent(generation);
    if (snapshot.detail.id !== id || snapshot.detail.player !== this.session.playerId) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回的场次身份不一致。');
    }
    return snapshot;
  }

  async startAssignment(id: string, requestId: string): Promise<GameplaySnapshot> {
    const generation: number = this.session.requireSession();
    if (id.length === 0 || requestId.trim().length === 0 || requestId.length > 100) {
      throw new GameFailure('VALIDATION_ERROR', '无法确认本次入场请求，请返回后重试。');
    }
    // 显式重试沿用调用方绑定当前账号的原 requestId。
    const body: string = await this.http.request('/api/questions/v1/assignments/' + encodeURIComponent(id) +
      '/start', 'POST', JSON.stringify({ requestId }), generation);
    const snapshot: GameplaySnapshot = this.acceptGameplay(body, id, generation);
    if (snapshot.detail.startedAt.length === 0 ||
      (snapshot.detail.status !== 'active' && snapshot.detail.status !== 'completed' &&
        snapshot.detail.status !== 'cancelled')) {
      throw new GameFailure('CONTRACT_ERROR', '服务尚未确认本次入场，请重试确认结果。');
    }
    return snapshot;
  }

  async gameplay(id: string, cancellation?: ReadCancellation): Promise<GameplaySnapshot> {
    const generation: number = this.session.requireSession();
    if (id.length === 0) {
      throw new GameFailure('VALIDATION_ERROR', '缺少场次，请返回后重试。');
    }
    const body: string = await this.http.request('/api/questions/v1/assignments/' + encodeURIComponent(id),
      'GET', '', generation, cancellation);
    return this.acceptGameplay(body, id, generation);
  }

  async narrative(assignmentId: string, contentId: string, cancellation?: ReadCancellation): Promise<NarrativeContent> {
    const generation: number = this.session.requireSession();
    const routeId: RegExp = /^[A-Za-z0-9_-]{1,100}$/;
    if (!routeId.test(assignmentId) || !routeId.test(contentId)) {
      throw new GameFailure('VALIDATION_ERROR', '缺少有效的场次或剧情，请返回后重试。');
    }
    const body: string = await this.http.request('/api/questions/v1/assignments/' + encodeURIComponent(assignmentId) +
      '/narratives/' + encodeURIComponent(contentId), 'GET', '', generation, cancellation);
    this.session.assertCurrent(generation);
    if (cancellation?.cancelled) { throw new GameFailure('CANCELLED', '剧情读取已取消。'); }
    const content: NarrativeContent = decodeNarrative(body);
    if (content.id !== contentId) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回的剧情身份不一致。');
    }
    return content;
  }

  async mailboxArchive(category: MailboxArchiveCategory, cursor: string | null,
    cancellation?: ReadCancellation): Promise<MailboxArchivePage> {
    const generation: number = this.session.requireSession();
    const path: string = `/api/questions/v1/mailbox/archive?category=${category}&limit=${MAILBOX_ARCHIVE_LIMIT}` +
      (cursor === null ? '' : `&cursor=${encodeURIComponent(cursor)}`);
    const body: string = await this.http.request(path, 'GET', '', generation, cancellation);
    return decodeMailboxArchive(body, category);
  }

  async mailboxClue(assignmentId: string, cancellation?: ReadCancellation): Promise<MailboxClueDetail> {
    const generation: number = this.session.requireSession();
    if (!/^[A-Za-z0-9_-]{1,100}$/.test(assignmentId)) {
      throw new GameFailure('VALIDATION_ERROR', '缺少有效的场次，请返回后重试。');
    }
    const body: string = await this.http.request('/api/questions/v1/mailbox/session-clues/' + encodeURIComponent(assignmentId),
      'GET', '', generation, cancellation);
    return decodeMailboxClue(body, assignmentId);
  }

  async notifications(cancellation?: ReadCancellation): Promise<GameNotification[]> {
    const generation: number = this.session.requireSession();
    return decodeNotifications(await this.http.request('/api/questions/v1/notifications', 'GET', '', generation, cancellation));
  }

  async home(cancellation?: ReadCancellation): Promise<LobbyFeed> {
    const generation: number = this.session.requireSession();
    const playerId: string = this.session.playerId;
    const body: string = await this.http.request('/api/questions/v1/home', 'GET', '', generation, cancellation);
    return decodeLobbyFeed(body, playerId);
  }

  async resolveInvitation(code: string, cancellation?: ReadCancellation): Promise<ResolvedInvitation> {
    if (!isInvitationCode(code)) { throw new GameFailure('VALIDATION_ERROR', '邀请短码无效。'); }
    const body: string = await this.http.request('/api/questions/v1/invitations/' + code, 'GET', '',
      this.session.generation, cancellation, '', false);
    return decodeInvitation(body, code);
  }

  async milestones(cancellation?: ReadCancellation): Promise<MilestoneCalendar> {
    const generation = this.session.requireSession();
    const owner = this.session.playerId;
    const body = await this.http.request('/api/questions/v1/me/milestones?recurrence=1', 'GET', '', generation, cancellation);
    return decodeMilestones(body, owner);
  }

  async wearableConfig(assignment: string, cancellation?: ReadCancellation): Promise<WearCompanionConfig> {
    const generation = this.session.requireSession();
    const owner = this.session.playerId;
    const suffix = '?milestoneTypes=1&recurrence=1' + (assignment ? '&assignmentId=' + encodeURIComponent(assignment) : '');
    const body = await this.http.request('/api/questions/v1/me/wearable' + suffix, 'GET', '', generation, cancellation);
    return decodeWearConfig(body, owner);
  }

  private wearAction(key: string, claimId: string, action: 'trigger' | 'presented',
    cancellation?: ReadCancellation): Promise<string> {
    if (!/^[A-Za-z0-9_-]{1,40}$/.test(key) || !/^[A-Za-z0-9_-]{16,64}$/.test(claimId)) {
      throw new GameFailure('VALIDATION_ERROR', '觉醒活动标识无效。');
    }
    return this.http.request('/api/questions/v1/me/wearable/' + key + '/' + action, 'POST',
      JSON.stringify({ claimId }), this.session.requireSession(), cancellation);
  }

  async triggerWearable(target: WearAwakening, claimId: string, cancellation?: ReadCancellation): Promise<HomeLetter> {
    const body = await this.wearAction(target.key, claimId, 'trigger', cancellation);
    const letter = decodeDirectLetter(body, target.letterId);
    if (letter.template !== 'immersive' || letter.triggerMode !== 'direct') {
      throw new GameFailure('CONTRACT_ERROR', '穿戴服务返回了无效的信件。');
    }
    return letter;
  }

  async confirmWearable(key: string, claimId: string): Promise<void> {
    validateWearReceipt(await this.wearAction(key, claimId, 'presented'), key);
  }

  async getHomeLetter(id: string, cancellation?: ReadCancellation): Promise<HomeLetter> {
    if (!isHomeLetterId(id) || id === 'global') { throw new GameFailure('NOT_FOUND', '首页信不可用。', 404); }
    const body: string = await this.http.request('/api/questions/v1/home-letters/' + id, 'GET', '',
      this.session.requireSession(), cancellation);
    return decodeDirectLetter(body, id);
  }

  async globalHomeLetters(cancellation?: ReadCancellation): Promise<HomeLetter[]> {
    const body: string = await this.http.request('/api/questions/v1/home-letters/global', 'GET', '',
      this.session.requireSession(), cancellation);
    return decodeGlobalLetters(body);
  }

  async acknowledgeHomeLetter(id: string, command: HomeLetterAckCommand): Promise<HomeLetterAckResult> {
    const generation: number = this.session.requireSession();
    const requestId: string = command.requestId;
    const action = command.action;
    if (!isHomeLetterId(id) || (action !== 'cta' && action !== 'dismiss') || requestId.trim().length === 0 ||
      requestId.length > 100) {
      throw new GameFailure('VALIDATION_ERROR', '首页信回执格式不正确。');
    }
    const sent: HomeLetterAckCommand = { action, requestId };
    const body: string = await this.http.request(`/api/questions/v1/home-letters/${encodeURIComponent(id)}/ack`,
      'POST', JSON.stringify(sent), generation);
    return decodeHomeLetterAck(body, id, sent);
  }

  async rewards(cancellation?: ReadCancellation): Promise<GameReward[]> {
    const generation: number = this.session.requireSession();
    const playerId: string = this.session.playerId;
    const body: string = await this.http.request('/api/questions/v1/rewards', 'GET', '', generation, cancellation);
    return decodeRewards(body, playerId);
  }

  async readNotification(id: string): Promise<string> {
    const generation: number = this.session.requireSession();
    return decodeNotificationReceipt(await this.http.request(`/api/questions/v1/notifications/${encodeURIComponent(id)}/read`,
      'POST', '{}', generation));
  }

  async readNotifications(ids: string[]): Promise<Map<string, string>> {
    const generation: number = this.session.requireSession();
    const body: string = await this.http.request('/api/questions/v1/notifications/read-all', 'POST',
      JSON.stringify({ ids }), generation);
    return decodeNotificationReceipts(body, ids);
  }

  async answerAssignment(id: string, sessionLevelId: string, rawAnswer: string,
    requestId: string): Promise<GameplayAnswerResult> {
    const generation = this.session.requireSession();
    this.validateAnswerIdentity(id, sessionLevelId, requestId);
    if (rawAnswer.trim().length === 0 || rawAnswer.trim().length > 4000) {
      throw new GameFailure('VALIDATION_ERROR', '请填写有效答案后再提交。');
    }
    const command: string = JSON.stringify({ sessionLevelId, answer: rawAnswer, requestId });
    return this.postAnswer(id, sessionLevelId, command, generation);
  }

  async startMinigameAttempt(id: string, sessionLevelId: string, requestId: string,
    cancellation?: ReadCancellation): Promise<GameplayMinigameStartResult> {
    const generation = this.session.requireSession();
    this.validateAnswerIdentity(id, sessionLevelId, requestId);
    const body: string = await this.http.request('/api/questions/v1/assignments/' + encodeURIComponent(id) +
      '/minigame/start', 'POST', JSON.stringify({ sessionLevelId, requestId }), generation, cancellation);
    this.session.assertCurrent(generation);
    return decodeMinigameStart(body);
  }

  async answerMinigameAssignment(id: string, sessionLevelId: string, minigame: GameplayMinigameSubmitInput,
    requestId: string, cancellation?: ReadCancellation): Promise<GameplayAnswerResult> {
    const generation = this.session.requireSession();
    this.validateAnswerIdentity(id, sessionLevelId, requestId);
    if (!isMinigameSubmitInput(minigame)) {
      throw new GameFailure('VALIDATION_ERROR', '小游戏提交内容无效，请重新开始挑战。');
    }
    return this.postAnswer(id, sessionLevelId, JSON.stringify({ sessionLevelId, requestId, minigame }), generation,
      true, cancellation);
  }

  private validateAnswerIdentity(id: string, sessionLevelId: string, requestId: string): void {
    if (id.length === 0 || sessionLevelId.trim().length === 0 || sessionLevelId.trim().length > 30 ||
      requestId.trim().length === 0 || requestId.trim().length > 100) {
      throw new GameFailure('VALIDATION_ERROR', '请填写有效答案后再提交。');
    }
  }

  private async postAnswer(id: string, sessionLevelId: string, command: string, generation: number,
    minigame: boolean = false, cancellation?: ReadCancellation): Promise<GameplayAnswerResult> {
    const body: string = await this.http.request('/api/questions/v1/assignments/' + encodeURIComponent(id) +
      '/answers', 'POST', command, generation, cancellation);
    this.session.assertCurrent(generation);
    if (cancellation?.cancelled) { throw new GameFailure('CANCELLED', '小游戏提交已取消。'); }
    const result: GameplayAnswerResult = decodeGameplayAnswer(body);
    const level = result.assignment.levels.find((item: GameplayLevel) => item.id === sessionLevelId.trim());
    if (result.assignment.detail.id !== id || result.assignment.detail.player !== this.session.playerId ||
      result.player.id !== this.session.playerId || level === undefined ||
      (minigame && result.assignment.detail.status !== 'cancelled' && level.question?.kind !== 'minigame')) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回的答题身份或关卡不一致。');
    }
    this.profile.acceptAnswerPlayer(result.player);
    return result;
  }

  private resetSession(): void {
    this.session.reset();
    this.profile.invalidate();
  }

  suspendSession(): void {
    this.push?.invalidate();
    this.resetSession();
  }

  attachPush(device: PushDevice): void {
    if (this.push === null) { this.push = new PushRegistration(device); }
  }

  async syncPush(force: boolean): Promise<PushStatus> {
    if (this.push === null || this.session.token.length === 0 || this.session.changingPassword) { return 'unknown'; }
    const generation: number = this.session.generation;
    const status: PushStatus = await this.push.sync(this.http.pushBinding(), force, this.session.playerId);
    return generation === this.session.generation ? status : 'unknown';
  }

  async matchesPushProfile(profileId: string): Promise<boolean> {
    if (this.push === null || this.session.token.length === 0) { return false; }
    const generation: number = this.session.generation;
    const matches: boolean = await this.push.matchesProfile(profileId, this.session.playerId);
    return generation === this.session.generation && matches;
  }

  private removePush(): void {
    if (this.push !== null) {
      // 平台解绑和其重试独立于本地凭据删除。
      void this.push.remove(this.http.pushBinding(), this.session.playerId).catch(() => {});
    }
  }

  retryPushRemoval(): void {
    if (this.push !== null && this.session.token.length === 0) {
      void this.push.retryRemoval(this.http.pushBinding()).catch(() => {});
    }
  }

  async logout(): Promise<void> {
    this.removePush();
    this.resetSession();
    await this.session.clearCredential();
  }
}
