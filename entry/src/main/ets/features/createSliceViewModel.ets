import { HttpsGameRepository } from '../data/HttpsGameRepository';
import { MockGameRepository } from '../data/MockGameRepository';
import { GameRepository } from '../business/GameRepository';
import { GameplayAnswerResult, GameplayMinigameStartResult, GameplayMinigameSubmitInput,
  GameplaySnapshot } from '../business/GameplayModels';
import { GameNotification } from '../business/GameNotification';
import { GameReward } from '../business/GameReward';
import { NarrativeContent } from '../business/NarrativeModels';
import { MailboxArchiveCategory, MailboxArchivePage, MailboxClueDetail } from '../business/StarLetters';
import { AssignmentDetail, AssignmentSummary, AvatarImage, AvatarUpload, GameFailure, Player } from '../business/models';
import { AppEnvironment } from '../platform/AppEnvironment';
import { AssetCredentialStore } from '../platform/AssetCredentialStore';
import { HttpTransport, NativeHttpTransport } from '../platform/HttpTransport';
import { ProductionTransport } from '../platform/ProductionTransport';
import { SliceViewModel } from './SliceViewModel';

// An invalid packaged configuration is different from an absent one: it must
// never fall back to successful demo authentication.
class UnavailableRepository implements GameRepository {
  readonly mode: string = 'unavailable';
  private readonly reason: string;

  constructor(reason: string) {
    this.reason = reason;
  }

  async restoreSession(): Promise<Player | null> { return null; }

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
    // This repository never holds a credential or private state.
  }
}

export function createSliceViewModel(): SliceViewModel {
  if (AppEnvironment.configurationError.length > 0) {
    const unavailable: SliceViewModel = new SliceViewModel(new UnavailableRepository(AppEnvironment.configurationError));
    unavailable.error = AppEnvironment.configurationError;
    unavailable.errorCode = 'CONFIG_ERROR';
    return unavailable;
  }
  if (AppEnvironment.endpoint.length === 0) {
    return new SliceViewModel(new MockGameRepository());
  }
  const native: NativeHttpTransport = new NativeHttpTransport(AppEnvironment.caData, AppEnvironment.timeoutMs);
  const transport: HttpTransport = AppEnvironment.production ?
    new ProductionTransport(native, AppEnvironment.productionReadOnly) : native;
  return new SliceViewModel(new HttpsGameRepository(AppEnvironment.endpoint, transport,
    AppEnvironment.probeTls, new AssetCredentialStore(AppEnvironment.endpoint, AppEnvironment.caData)));
}
