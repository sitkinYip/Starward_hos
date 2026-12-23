import { MilestoneCalendar, WearCompanionConfig, WearAwakening } from 'wear_common';
import { ResolvedInvitation } from '../business/Invitation';
import { GameRepository } from '../business/GameRepository';
import { HomeLetter } from '../business/HomeLetter';
import { GameplayAnswerResult, GameplayMinigameStartResult, GameplayMinigameSubmitInput,
  GameplaySnapshot } from '../business/GameplayModels';
import { GameNotification } from '../business/GameNotification';
import { GameReward } from '../business/GameReward';
import { NarrativeContent } from '../business/NarrativeModels';
import { MailboxArchiveCategory, MailboxArchivePage, MailboxClueDetail } from '../business/StarLetters';
import { AssignmentDetail, AssignmentSummary, AvatarImage, AvatarUpload, GameFailure, Player } from '../business/Models';

/** 打包配置无效时阻止登录和业务请求，避免进入演示环境。 */
export class UnavailableGameRepository implements GameRepository {
  readonly mode: string = 'unavailable';
  private readonly reason: string;

  constructor(reason: string) {
    this.reason = reason;
  }

  async restoreSession(): Promise<Player | null> { return null; }

  async resolveInvitation(code: string): Promise<ResolvedInvitation> { throw new GameFailure('CONFIG_ERROR', this.reason); }
  async milestones(): Promise<MilestoneCalendar> { throw new GameFailure('CONFIG_ERROR', this.reason); }
  async wearableConfig(assignment: string): Promise<WearCompanionConfig> { throw new GameFailure('CONFIG_ERROR', this.reason); }
  async triggerWearable(target: WearAwakening, claimId: string): Promise<HomeLetter> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }
  async confirmWearable(key: string, claimId: string): Promise<void> { throw new GameFailure('CONFIG_ERROR', this.reason); }
  async getHomeLetter(id: string): Promise<HomeLetter> { throw new GameFailure('CONFIG_ERROR', this.reason); }
  async globalHomeLetters(): Promise<HomeLetter[]> { throw new GameFailure('CONFIG_ERROR', this.reason); }

  async login(account: string, password: string): Promise<Player> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async me(): Promise<Player> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async changePassword(oldPassword: string, password: string, confirmation: string): Promise<Player> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async assignments(): Promise<AssignmentSummary[]> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async assignment(id: string): Promise<AssignmentDetail> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async startAssignment(id: string, requestId: string): Promise<GameplaySnapshot> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async gameplay(id: string): Promise<GameplaySnapshot> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async narrative(assignmentId: string, contentId: string): Promise<NarrativeContent> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async mailboxArchive(_category: MailboxArchiveCategory, _cursor: string | null): Promise<MailboxArchivePage> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async mailboxClue(_assignmentId: string): Promise<MailboxClueDetail> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async notifications(): Promise<GameNotification[]> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async rewards(): Promise<GameReward[]> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async readNotification(id: string): Promise<string> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async answerAssignment(id: string, sessionLevelId: string, rawAnswer: string,
    requestId: string): Promise<GameplayAnswerResult> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async startMinigameAttempt(_id: string, _sessionLevelId: string,
    _requestId: string): Promise<GameplayMinigameStartResult> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async answerMinigameAssignment(_id: string, _sessionLevelId: string, _minigame: GameplayMinigameSubmitInput,
    _requestId: string): Promise<GameplayAnswerResult> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async updateProfile(displayName: string, avatar: AvatarUpload | null = null): Promise<Player> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async avatar(forceRefresh: boolean = false): Promise<AvatarImage | null> {
    throw new GameFailure('CONFIG_ERROR', this.reason);
  }

  async logout(): Promise<void> {
    // 无需清理凭据或私有状态。
  }
}
