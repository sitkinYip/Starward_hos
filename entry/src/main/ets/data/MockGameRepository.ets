import { MilestoneCalendar, WearCompanionConfig, WearAwakening } from 'wear_common';
import { ResolvedInvitation } from '../business/Invitation';
import { GameRepository } from '../business/GameRepository';
import { HomeLetter } from '../business/HomeLetter';
import { GameNotification } from '../business/GameNotification';
import { GameReward } from '../business/GameReward';
import { GameplayAnswerResult, GameplayContentBlock, GameplayLevel, GameplayMinigameConfig,
  GameplayMinigameStartResult, GameplayMinigameSubmissionMeta, GameplayMinigameSubmitInput,
  GameplayOption, GameplayQuestion, GameplaySnapshot } from '../business/GameplayModels';
import { isMinigameSubmitInput } from '../business/MinigameProtocol';
import { NarrativeContent } from '../business/NarrativeModels';
import { ReadCancellation } from '../business/ReadCancellation';
import { MailboxArchiveCategory, MailboxArchivePage, MailboxClueDetail } from '../business/StarLetters';
import { AssignmentDetail, AssignmentSummary, AvatarImage, AvatarUpload, GameFailure, Player, Rank,
  validateAvatarUpload, validateDisplayName, validatePasswordChange } from '../business/Models';
import { decodeAssignment } from './DtoDecoder';

export function sampleAssignment(): AssignmentDetail {
  const value: AssignmentDetail = new AssignmentDetail();
  value.id = 'assignment1';
  value.player = 'playeralice';
  value.session = 'session1';
  value.title = '星辰探险';
  value.description = '解开谜题，发现惊喜。';
  value.minLevel = 1;
  value.totalLevels = 2;
  value.serverTime = new Date().toISOString();
  return value;
}

/** Explicit demo-only payload; real gameplay is always decoded from the HTTPS backend. */
export function sampleGameplaySnapshot(detail: AssignmentDetail = sampleAssignment(),
  minigame: GameplayMinigameConfig | null = null): GameplaySnapshot {
  const snapshot: GameplaySnapshot = new GameplaySnapshot();
  snapshot.detail = decodeAssignment(JSON.stringify(detail));
  snapshot.detail.serverTime = new Date().toISOString();
  snapshot.presentation.bgmMode = 'silent';
  snapshot.presentation.completionStyle = 'normal';
  const unlocked: boolean = detail.startedAt.length > 0 && detail.status !== 'cancelled';
  for (let i: number = 0; i < detail.totalLevels; i++) {
    const level: GameplayLevel = new GameplayLevel();
    level.id = 'step' + i;
    level.position = i + 1;
    level.xp = 50;
    if (i < detail.completedLevels) {
      level.completedAt = detail.startedAt || snapshot.detail.serverTime;
    }
    if (unlocked && i <= detail.currentIndex) {
      const question: GameplayQuestion = new GameplayQuestion();
      question.id = 'demo-question-' + i;
      question.kind = i === 0 ? 'text' : 'choice';
      question.title = i === 0 ? '星辰之门' : '守门人的选择';
      question.placeholder = '输入你的答案';
      if (minigame !== null && i === detail.totalLevels - 1) {
        question.kind = 'minigame';
        question.minigame = minigame;
        question.title = '星轨挑战';
      }
      const content: GameplayContentBlock = new GameplayContentBlock();
      content.text = question.kind === 'minigame' ? '这是演示环境中的互动挑战。' :
        i === 0 ? '这是演示环境中的谜题。沿着星光寻找答案。' : '演示谜题：选择为旅人指路的星星。';
      question.content.push(content);
      if (question.kind === 'choice') {
        const moon: GameplayOption = new GameplayOption();
        moon.key = 'A';
        moon.text = '月亮';
        const star: GameplayOption = new GameplayOption();
        star.key = 'B';
        star.text = '北极星';
        question.options = [moon, star];
      }
      level.question = question;
    }
    snapshot.levels.push(level);
  }
  return snapshot;
}

class DemoStartReceipt {
  assignmentId: string = '';
  requestId: string = '';
  rawRequestId: string = '';
}

class DemoAnswerReceipt {
  assignmentId: string = '';
  requestId: string = '';
  rawRequestId: string = '';
  rawLevelId: string = '';
  rawAnswer: string = '';
  minigameJson: string = '';
  result: string = '';
  xpDelta: number = 0;
  nextAttemptToken: string = '';
}

interface DemoMinigameStart {
  levelId: string;
  requestId: string;
  receipt: GameplayMinigameStartResult;
}

interface DemoMinigameTicket {
  assignmentId: string;
  levelId: string;
  expires: number;
}

export class MockGameRepository implements GameRepository {
  readonly mode: string = 'mock';
  delayMs: number;
  nextFailure: GameFailure | null = null;
  calls: string[] = [];
  emptyAssignments: boolean = false;
  fixture: AssignmentDetail = sampleAssignment();
  private generation: number = 0;
  private authenticated: boolean = false;
  private currentPassword: string = 'Starward1234';
  private mustChange: boolean = true;
  private currentDisplayName: string = '远航者';
  private currentAvatar: AvatarImage | null = null;
  private avatarRevision: number = 0;
  private demoTotalXp: number = 0;
  private progressAssignmentId: string = '';
  private demoProgress: GameplayLevel[] = [];
  private startReceipts: DemoStartReceipt[] = [];
  private answerReceipts: DemoAnswerReceipt[] = [];
  private submissionTimes: number[] = [];
  private readonly minigame: GameplayMinigameConfig | null;
  private readonly minigameStarts: Map<string, DemoMinigameStart> = new Map();
  private readonly minigameTickets: Map<string, DemoMinigameTicket> = new Map();
  private ticketSequence: number = 0;

  constructor(delayMs: number = 160, minigame: GameplayMinigameConfig | null = null) {
    this.delayMs = delayMs;
    this.minigame = minigame;
  }

  private player(): Player {
    const player: Player = new Player();
    player.id = 'playeralice';
    player.account = 'alice';
    player.displayName = this.currentDisplayName;
    player.avatar = this.currentAvatar === null ? '' : 'demo-avatar.jpg';
    player.mustChangePassword = this.mustChange;
    player.totalXp = this.demoTotalXp;
    const level: Rank = new Rank();
    level.id = this.demoTotalXp >= 100 ? 'rank2' : 'rank1';
    level.name = this.demoTotalXp >= 100 ? '同行' : '初见';
    level.order = this.demoTotalXp >= 100 ? 2 : 1;
    level.minTotalXp = this.demoTotalXp >= 100 ? 100 : 0;
    player.level = level;
    const next: Rank = new Rank();
    next.id = 'rank2';
    next.name = '同行';
    next.order = 2;
    next.minTotalXp = 100;
    player.nextLevel = this.demoTotalXp >= 100 ? null : next;
    return player;
  }

  private assertCurrent(generation: number): void {
    if (generation !== this.generation) {
      throw new GameFailure('CANCELLED', '账号已切换，本次请求已取消。');
    }
  }

  async resolveInvitation(code: string, cancellation?: ReadCancellation): Promise<ResolvedInvitation> {
    await this.pause('resolveInvitation', this.generation, cancellation);
    throw new GameFailure('INVITATION_NOT_FOUND', '模拟环境未配置邀请卡。', 404);
  }

  async milestones(): Promise<MilestoneCalendar> { return new MilestoneCalendar(); }
  async wearableConfig(assignment: string): Promise<WearCompanionConfig> { return new WearCompanionConfig(); }
  async triggerWearable(target: WearAwakening, claimId: string): Promise<HomeLetter> {
    throw new GameFailure('UNAVAILABLE', '演示环境没有觉醒活动。');
  }
  async confirmWearable(key: string, claimId: string): Promise<void> { throw new GameFailure('UNAVAILABLE', '演示环境没有觉醒活动。'); }
  async getHomeLetter(id: string, cancellation?: ReadCancellation): Promise<HomeLetter> {
    await this.pause('getHomeLetter', this.requireSession(), cancellation);
    throw new GameFailure('NOT_FOUND', '模拟环境未配置首页信。', 404);
  }

  async globalHomeLetters(cancellation?: ReadCancellation): Promise<HomeLetter[]> {
    await this.pause('globalHomeLetters', this.requireSession(), cancellation);
    return [];
  }

  private requireSession(): number {
    if (!this.authenticated) {
      throw new GameFailure('UNAUTHORIZED', '请重新登录。', 401);
    }
    return this.generation;
  }

  private async pause(operation: string, generation: number, cancellation?: ReadCancellation): Promise<void> {
    this.calls.push(operation);
    const failure: GameFailure | null = this.nextFailure;
    this.nextFailure = null;
    await new Promise<void>((resolve: () => void) => {
      setTimeout(resolve, this.delayMs);
    });
    this.assertCurrent(generation);
    if (cancellation?.cancelled) { throw new GameFailure('CANCELLED', '读取已取消。'); }
    if (failure !== null) {
      if (failure.status === 401) {
        void this.logout();
      }
      throw failure;
    }
  }

  async login(account: string, password: string): Promise<Player> {
    void this.logout();
    const generation: number = this.generation;
    await this.pause('login', generation);
    if (account.trim().toLowerCase() !== 'alice' || password !== this.currentPassword) {
      throw new GameFailure('INVALID_CREDENTIALS', '账号或密码不正确', 400);
    }
    this.authenticated = true;
    return this.player();
  }

  async restoreSession(): Promise<Player | null> {
    return null;
  }

  async me(cancellation?: ReadCancellation): Promise<Player> {
    const generation: number = this.requireSession();
    await this.pause('me', generation, cancellation);
    return this.player();
  }

  async changePassword(oldPassword: string, password: string, confirmation: string): Promise<Player> {
    const generation: number = this.requireSession();
    const validation: string = validatePasswordChange(oldPassword, password, confirmation);
    if (validation.length > 0) {
      throw new GameFailure('VALIDATION_ERROR', validation);
    }
    await this.pause('changePassword', generation);
    if (oldPassword !== this.currentPassword) {
      throw new GameFailure('INVALID_PASSWORD', '当前密码不正确，请重新输入。', 400);
    }
    this.currentPassword = password;
    this.mustChange = false;
    this.generation++;
    return this.player();
  }

  private ensureChanged(): void {
    if (this.mustChange) {
      throw new GameFailure('PASSWORD_CHANGE_REQUIRED', '首次登录，请先修改密码', 403);
    }
  }

  async updateProfile(displayName: string, avatar: AvatarUpload | null = null): Promise<Player> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    const validation: string = validateDisplayName(displayName);
    if (validation.length > 0) {
      throw new GameFailure('VALIDATION_ERROR', validation);
    }
    if (avatar !== null) {
      const avatarValidation: string = validateAvatarUpload(avatar);
      if (avatarValidation.length > 0) {
        throw new GameFailure('VALIDATION_ERROR', avatarValidation);
      }
    }
    await this.pause('updateProfile', generation);
    this.currentDisplayName = displayName.trim();
    if (avatar !== null) {
      const image: AvatarImage = new AvatarImage();
      image.data = avatar.data.slice(0);
      image.mimeType = avatar.mimeType;
      this.currentAvatar = image;
      this.avatarRevision++;
    }
    return this.player();
  }

  async avatar(forceRefresh: boolean = false): Promise<AvatarImage | null> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    const revision: number = this.avatarRevision;
    await this.pause(forceRefresh ? 'avatarRefresh' : 'avatar', generation);
    if (revision !== this.avatarRevision) {
      throw new GameFailure('CANCELLED', '头像已更新，本次请求已取消。');
    }
    if (this.currentAvatar === null) {
      return null;
    }
    const result: AvatarImage = new AvatarImage();
    result.data = this.currentAvatar.data.slice(0);
    result.mimeType = this.currentAvatar.mimeType;
    return result;
  }

  async assignments(cancellation?: ReadCancellation): Promise<AssignmentSummary[]> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    await this.pause('assignments', generation);
    if (cancellation?.cancelled) { throw new GameFailure('CANCELLED', '场次读取已取消。'); }
    if (this.emptyAssignments) {
      return [];
    }
    return [decodeAssignment(JSON.stringify(this.fixture))];
  }

  async assignment(id: string): Promise<AssignmentDetail> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    await this.pause('assignment', generation);
    if (id !== this.fixture.id) {
      throw new GameFailure('NOT_FOUND', '这段旅程暂时无法访问。', 404);
    }
    const detail: AssignmentDetail = decodeAssignment(JSON.stringify(this.fixture));
    detail.serverTime = new Date().toISOString();
    return detail;
  }

  async startAssignment(id: string, requestId: string): Promise<GameplaySnapshot> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    if (requestId.trim().length === 0 || requestId.length > 100) {
      throw new GameFailure('VALIDATION_ERROR', '无法确认本次入场请求，请返回后重试。');
    }
    await this.pause('startAssignment', generation);
    if (id !== this.fixture.id) {
      throw new GameFailure('NOT_FOUND', '这段旅程暂时无法访问。', 404);
    }
    const previous: DemoStartReceipt | undefined = this.startReceipts.find((item: DemoStartReceipt) =>
      item.assignmentId === id && item.requestId === requestId.trim());
    if (previous !== undefined) {
      if (previous.rawRequestId !== requestId) {
        throw new GameFailure('IDEMPOTENCY_CONFLICT', '请求标识已用于不同内容', 409);
      }
      return this.demoSnapshot();
    }
    if (this.fixture.status === 'cancelled') {
      throw new GameFailure('ASSIGNMENT_CANCELLED', '场次已取消', 409);
    }
    const now: number = Date.now();
    if (this.fixture.startsAt.length > 0 && Date.parse(this.fixture.startsAt) > now) {
      throw new GameFailure('NOT_STARTED', '场次尚未开放', 409);
    }
    if (this.fixture.endsAt.length > 0 && Date.parse(this.fixture.endsAt) <= now) {
      throw new GameFailure('EXPIRED', '本次场次已结束', 409);
    }
    if (this.fixture.startedAt.length === 0) {
      const order: number = this.player().level.order;
      if (order < this.fixture.minLevel || (this.fixture.maxLevel !== null && order > this.fixture.maxLevel)) {
        throw new GameFailure('LEVEL_NOT_ELIGIBLE', '当前等级不符合参与要求', 409);
      }
      this.fixture.status = 'active';
      this.fixture.startedAt = new Date().toISOString();
      this.ensureDemoProgress();
    }
    const receipt: DemoStartReceipt = new DemoStartReceipt();
    receipt.assignmentId = id;
    receipt.requestId = requestId.trim();
    receipt.rawRequestId = requestId;
    this.startReceipts.push(receipt);
    return this.demoSnapshot();
  }

  async gameplay(id: string, cancellation?: ReadCancellation): Promise<GameplaySnapshot> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    await this.pause('gameplay', generation);
    if (cancellation?.cancelled) { throw new GameFailure('CANCELLED', '场次读取已取消。'); }
    if (id !== this.fixture.id) {
      throw new GameFailure('NOT_FOUND', '这段旅程暂时无法访问。', 404);
    }
    return this.demoSnapshot();
  }

  async narrative(_assignmentId: string, _contentId: string, cancellation?: ReadCancellation): Promise<NarrativeContent> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    await this.pause('narrative', generation);
    if (cancellation?.cancelled) { throw new GameFailure('CANCELLED', '剧情读取已取消。'); }
    throw new GameFailure('NOT_FOUND', '内容尚未解锁', 404);
  }

  async mailboxArchive(category: MailboxArchiveCategory, cursor: string | null,
    cancellation?: ReadCancellation): Promise<MailboxArchivePage> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    await this.pause('mailboxArchive', generation);
    if (cancellation?.cancelled) { throw new GameFailure('CANCELLED', '归档读取已取消。'); }
    if (cursor !== null) { throw new GameFailure('INVALID_CURSOR', '归档游标已失效，请重新加载。', 400); }
    return new MailboxArchivePage(category);
  }

  async mailboxClue(_assignmentId: string, cancellation?: ReadCancellation): Promise<MailboxClueDetail> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    await this.pause('mailboxClue', generation);
    if (cancellation?.cancelled) { throw new GameFailure('CANCELLED', '线索读取已取消。'); }
    throw new GameFailure('NOT_FOUND', '场次线索暂不可查看。', 404);
  }

  private ensureDemoProgress(): void {
    if (this.progressAssignmentId !== this.fixture.id || this.demoProgress.length !== this.fixture.totalLevels) {
      this.demoProgress = sampleGameplaySnapshot(this.fixture, this.minigame).levels;
      this.progressAssignmentId = this.fixture.id;
    }
  }

  private demoSnapshot(): GameplaySnapshot {
    const result: GameplaySnapshot = sampleGameplaySnapshot(this.fixture, this.minigame);
    if (this.progressAssignmentId === this.fixture.id && this.demoProgress.length === result.levels.length) {
      for (let i: number = 0; i < result.levels.length; i++) {
        const source: GameplayLevel = this.demoProgress[i];
        result.levels[i].completedAt = source.completedAt;
        result.levels[i].wrongCount = source.wrongCount;
        result.levels[i].cooldownUntil = source.cooldownUntil;
        result.levels[i].locked = source.locked;
        result.levels[i].lastAnswer = result.levels[i].question === null ? '' : source.lastAnswer;
        result.levels[i].lastSubmissionMeta = result.levels[i].question === null ? null : source.lastSubmissionMeta;
      }
    }
    return result;
  }

  private demoAnswerResult(receipt: DemoAnswerReceipt): GameplayAnswerResult {
    const result: GameplayAnswerResult = new GameplayAnswerResult();
    result.result = receipt.result;
    result.xpDelta = receipt.xpDelta;
    result.nextAttemptToken = receipt.nextAttemptToken;
    result.assignment = this.demoSnapshot();
    result.player = this.player();
    return result;
  }

  private requireDemoAvailability(): void {
    if (this.fixture.status === 'cancelled') {
      throw new GameFailure('ASSIGNMENT_CANCELLED', '本次场次已撤回', 409);
    }
    const now: number = Date.now();
    if (this.fixture.startsAt.length > 0 && now < Date.parse(this.fixture.startsAt)) {
      throw new GameFailure('NOT_STARTED', '场次尚未开放', 409);
    }
    if (this.fixture.endsAt.length > 0 && now >= Date.parse(this.fixture.endsAt)) {
      throw new GameFailure('EXPIRED', '本次场次已结束', 409);
    }
    if (this.fixture.startedAt.length === 0) {
      throw new GameFailure('NOT_STARTED', '请先进入场次', 409);
    }
  }

  async notifications(_cancellation?: ReadCancellation): Promise<GameNotification[]> {
    return [];
  }

  async rewards(cancellation?: ReadCancellation): Promise<GameReward[]> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    await this.pause('rewards', generation);
    if (cancellation?.cancelled) { throw new GameFailure('CANCELLED', '收藏读取已取消。'); }
    return [];
  }

  async readNotification(_id: string): Promise<string> {
    throw new GameFailure('NOT_FOUND', '通知不存在', 404);
  }

  async answerAssignment(id: string, sessionLevelId: string, rawAnswer: string,
    requestId: string): Promise<GameplayAnswerResult> {
    return this.demoAnswer(id, sessionLevelId, rawAnswer, requestId, null);
  }

  async startMinigameAttempt(id: string, sessionLevelId: string, requestId: string,
    cancellation?: ReadCancellation): Promise<GameplayMinigameStartResult> {
    const generation: number = this.requireSession();
    this.ensureChanged();
    this.validateDemoCommand(sessionLevelId, requestId);
    await this.pause('startMinigameAttempt', generation, cancellation);
    this.requireDemoAssignment(id);
    this.requireDemoAvailability();
    const key = `${id}:${requestId.trim()}`;
    const previous = this.minigameStarts.get(key);
    if (previous !== undefined) {
      if (previous.levelId !== sessionLevelId || previous.requestId !== requestId) {
        throw new GameFailure('IDEMPOTENCY_CONFLICT', '请求标识已用于不同内容', 409);
      }
      return previous.receipt;
    }
    const index = this.demoLevelIndex(sessionLevelId);
    const level = this.demoProgress[index];
    const config = this.demoMinigameConfig(index);
    const receipt = new GameplayMinigameStartResult();
    const now = Date.now();
    receipt.serverTime = new Date(now).toISOString();
    receipt.startedAt = receipt.serverTime;
    if (level.completedAt.length > 0) {
      if (!config.allowReplay) { throw new GameFailure('ALREADY_COMPLETED', '本关已完成。', 409); }
      receipt.mode = 'replay';
    } else {
      this.requireDemoLevel(index, now);
      const expires = now + 7200000;
      receipt.attemptToken = this.issueDemoTicket(id, level.id, expires);
      receipt.expiresAt = new Date(expires).toISOString();
    }
    this.minigameStarts.set(key, { levelId: sessionLevelId, requestId, receipt });
    return receipt;
  }

  async answerMinigameAssignment(id: string, sessionLevelId: string, minigame: GameplayMinigameSubmitInput,
    requestId: string, cancellation?: ReadCancellation): Promise<GameplayAnswerResult> {
    return this.demoAnswer(id, sessionLevelId, '', requestId, minigame, cancellation);
  }

  private validateDemoCommand(sessionLevelId: string, requestId: string): void {
    if (sessionLevelId.trim().length === 0 || sessionLevelId.trim().length > 30 ||
      requestId.trim().length === 0 || requestId.trim().length > 100) {
      throw new GameFailure('VALIDATION_ERROR', '请填写有效答案后再提交。');
    }
  }

  private requireDemoAssignment(id: string): void {
    if (id !== this.fixture.id) {
      throw new GameFailure('NOT_FOUND', '这段旅程暂时无法访问。', 404);
    }
  }

  private demoLevelIndex(sessionLevelId: string): number {
    this.ensureDemoProgress();
    const index = this.demoProgress.findIndex((level: GameplayLevel) => level.id === sessionLevelId.trim());
    if (index < 0) { throw new GameFailure('NOT_FOUND', '关卡不存在', 404); }
    return index;
  }

  private requireDemoLevel(index: number, now: number): void {
    const progress = this.demoProgress[index];
    if (this.demoProgress.findIndex((level: GameplayLevel) => level.completedAt.length === 0) !== index) {
      throw new GameFailure('PREVIOUS_LEVEL_REQUIRED', '请先完成前一关', 409);
    }
    if (progress.locked) { throw new GameFailure('LOCKED', '本关已锁定，请联系工作人员', 409); }
    if (Date.parse(progress.cooldownUntil) > now) { throw new GameFailure('COOLDOWN', '请等待冷却结束', 409); }
  }

  private demoMinigameConfig(index: number): GameplayMinigameConfig {
    if (this.minigame === null || index !== this.demoProgress.length - 1) {
      throw new GameFailure('INVALID_INPUT', '该关卡不是小游戏。', 400);
    }
    return this.minigame;
  }

  private issueDemoTicket(assignmentId: string, levelId: string, expires: number): string {
    const token = `demo-minigame-${this.generation}-${++this.ticketSequence}`;
    this.minigameTickets.set(token, { assignmentId, levelId, expires });
    return token;
  }

  private judgeDemoMinigame(id: string, index: number, input: GameplayMinigameSubmitInput,
    now: number, receipt: DemoAnswerReceipt): boolean {
    const config = this.demoMinigameConfig(index);
    const level = this.demoProgress[index];
    const ticket = this.minigameTickets.get(input.attemptToken);
    if (ticket === undefined || ticket.assignmentId !== id || ticket.levelId !== level.id || ticket.expires <= now) {
      throw new GameFailure('INVALID_ATTEMPT', '挑战票据已失效，请重新开始。', 409);
    }
    const passed = input.outcome === 'passed' &&
      (config.judgeMode === 'result' || (config.judgeMode === 'score' && input.score !== undefined &&
        config.minScore !== null && input.score >= config.minScore) ||
        (config.judgeMode === 'answer' && input.answer?.trim() === '星辰大海'));
    this.minigameTickets.delete(input.attemptToken);
    const meta = new GameplayMinigameSubmissionMeta();
    meta.outcome = input.outcome;
    meta.score = input.score ?? null;
    meta.summary = input.summary?.trim() ?? '';
    meta.durationMs = input.durationMs ?? null;
    meta.stats = input.stats ?? null;
    level.lastSubmissionMeta = meta;
    if (!passed) { receipt.nextAttemptToken = this.issueDemoTicket(id, level.id, now + 7200000); }
    return passed;
  }

  private async demoAnswer(id: string, sessionLevelId: string, rawAnswer: string, requestId: string,
    minigame: GameplayMinigameSubmitInput | null, cancellation?: ReadCancellation): Promise<GameplayAnswerResult> {
    const generation = this.requireSession();
    this.ensureChanged();
    this.validateDemoCommand(sessionLevelId, requestId);
    if (minigame === null ? rawAnswer.trim().length === 0 || rawAnswer.trim().length > 4000 :
      !isMinigameSubmitInput(minigame)) {
      throw new GameFailure('VALIDATION_ERROR', minigame === null ? '请填写有效答案后再提交。' : '小游戏提交内容无效。');
    }
    await this.pause(minigame === null ? 'answerAssignment' : 'answerMinigameAssignment', generation, cancellation);
    this.requireDemoAssignment(id);
    const minigameJson = minigame === null ? '' : JSON.stringify(minigame);
    const previous: DemoAnswerReceipt | undefined = this.answerReceipts.find((item: DemoAnswerReceipt) =>
      item.assignmentId === id && item.requestId === requestId.trim());
    if (previous !== undefined) {
      if (previous.rawLevelId !== sessionLevelId || previous.rawAnswer !== rawAnswer ||
        previous.rawRequestId !== requestId || previous.minigameJson !== minigameJson) {
        throw new GameFailure('IDEMPOTENCY_CONFLICT', '请求标识已用于不同内容', 409);
      }
      return this.demoAnswerResult(previous);
    }
    this.requireDemoAvailability();
    const index = this.demoLevelIndex(sessionLevelId);
    if ((minigame !== null) !== (this.minigame !== null && index === this.demoProgress.length - 1)) {
      throw new GameFailure('INVALID_INPUT', '提交方式与题型不符。', 400);
    }
    const progress: GameplayLevel = this.demoProgress[index];
    const receipt: DemoAnswerReceipt = new DemoAnswerReceipt();
    receipt.assignmentId = id;
    receipt.requestId = requestId.trim();
    receipt.rawRequestId = requestId;
    receipt.rawLevelId = sessionLevelId;
    receipt.rawAnswer = rawAnswer;
    receipt.minigameJson = minigameJson;
    if (progress.completedAt.length > 0) {
      receipt.result = 'already_completed';
    } else {
      const now: number = Date.now();
      this.requireDemoLevel(index, now);
      this.submissionTimes = this.submissionTimes.filter((time: number) => time > now - 60000);
      if (this.submissionTimes.length >= 30) {
        throw new GameFailure('RATE_LIMITED', '提交过于频繁，请稍后再试', 429);
      }
      const answer: string = minigame === null ? rawAnswer.trim() : minigame.summary || minigame.outcome;
      if (minigame === null && index > 0 && answer !== 'A' && answer !== 'B') {
        throw new GameFailure('INVALID_INPUT', '请选择有效选项', 400);
      }
      // 这些答案只用于内存演示场次。
      const correct: boolean = minigame === null ? (index === 0 ? answer === '星辰大海' : answer === 'B') :
        this.judgeDemoMinigame(id, index, minigame, now, receipt);
      receipt.result = correct ? 'correct' : 'incorrect';
      progress.lastAnswer = answer;
      this.submissionTimes.push(now);
      if (correct) {
        progress.completedAt = new Date(now).toISOString();
        progress.cooldownUntil = '';
        progress.locked = false;
        receipt.xpDelta = progress.xp;
        this.demoTotalXp += receipt.xpDelta;
        this.fixture.completedLevels = this.demoProgress.filter((level: GameplayLevel) =>
          level.completedAt.length > 0).length;
        const next: number = this.demoProgress.findIndex((level: GameplayLevel) => level.completedAt.length === 0);
        this.fixture.currentIndex = next < 0 ? Math.max(0, this.demoProgress.length - 1) : next;
        if (next < 0) {
          this.fixture.status = 'completed';
          this.fixture.completedAt = new Date(now).toISOString();
        }
      } else if (minigame === null && index > 0) {
        // The demo has no configured penalty policy. Real cooldown/lock facts
        // are supplied by the isolated backend, never inferred by the UI.
        progress.wrongCount++;
      }
    }
    this.answerReceipts.push(receipt);
    return this.demoAnswerResult(receipt);
  }

  async logout(): Promise<void> {
    this.generation++;
    this.authenticated = false;
    this.minigameStarts.clear();
    this.minigameTickets.clear();
  }
}
