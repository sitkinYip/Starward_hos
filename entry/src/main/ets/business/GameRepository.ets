import { MilestoneCalendar, WearCompanionConfig, WearAwakening } from 'wear_common';
import { ResolvedInvitation } from './Invitation';
import { AssignmentDetail, AssignmentSummary, AvatarImage, AvatarUpload, GameFailure, Player } from './Models';
import { GameplayAnswerResult, GameplayMinigameStartResult, GameplayMinigameSubmitInput,
  GameplaySnapshot } from './GameplayModels';
import { NarrativeContent } from './NarrativeModels';
import { ReadCancellation } from './ReadCancellation';
import { GameNotification } from './GameNotification';
import { GameReward } from './GameReward';
import { PushDevice, PushStatus } from './PushRegistration';
import { JourneyPushSubscription, PushSubscriptionCommand } from './PushSubscription';
import { LobbyFeed } from './LobbyFeed';
import { HomeLetter, HomeLetterAckCommand, HomeLetterAckResult } from './HomeLetter';
import { ProgressWatchCommand, ProgressWatchDetail, ProgressWatchList } from './ProgressWatch';
import { MailboxArchiveCategory, MailboxArchivePage, MailboxClueDetail } from './StarLetters';

export interface GameRepository {
  readonly mode: string;
  login(account: string, password: string): Promise<Player>;
  restoreSession(cancellation?: ReadCancellation): Promise<Player | null>;
  me(cancellation?: ReadCancellation): Promise<Player>;
  changePassword(oldPassword: string, password: string, confirmation: string): Promise<Player>;
  updateProfile(displayName: string, avatar?: AvatarUpload | null): Promise<Player>;
  avatar(forceRefresh?: boolean): Promise<AvatarImage | null>;
  assignments(cancellation?: ReadCancellation): Promise<AssignmentSummary[]>;
  assignment(id: string): Promise<AssignmentDetail>;
  startAssignment(id: string, requestId: string): Promise<GameplaySnapshot>;
  gameplay(id: string, cancellation?: ReadCancellation): Promise<GameplaySnapshot>;
  narrative(assignmentId: string, contentId: string, cancellation?: ReadCancellation): Promise<NarrativeContent>;
  mailboxArchive(category: MailboxArchiveCategory, cursor: string | null,
    cancellation?: ReadCancellation): Promise<MailboxArchivePage>;
  mailboxClue(assignmentId: string, cancellation?: ReadCancellation): Promise<MailboxClueDetail>;
  rewards(cancellation?: ReadCancellation): Promise<GameReward[]>;
  notifications(cancellation?: ReadCancellation): Promise<GameNotification[]>;
  home?(cancellation?: ReadCancellation): Promise<LobbyFeed>;
  resolveInvitation(code: string, cancellation?: ReadCancellation): Promise<ResolvedInvitation>;
  milestones(cancellation?: ReadCancellation): Promise<MilestoneCalendar>;
  wearableConfig(assignment: string, cancellation?: ReadCancellation): Promise<WearCompanionConfig>;
  triggerWearable(target: WearAwakening, claimId: string, cancellation?: ReadCancellation): Promise<HomeLetter>;
  confirmWearable(key: string, claimId: string): Promise<void>;
  getHomeLetter(id: string, cancellation?: ReadCancellation): Promise<HomeLetter>;
  globalHomeLetters(cancellation?: ReadCancellation): Promise<HomeLetter[]>;
  acknowledgeHomeLetter?(id: string, command: HomeLetterAckCommand): Promise<HomeLetterAckResult>;
  readNotification(id: string): Promise<string>;
  readNotifications?(ids: string[]): Promise<Map<string, string>>;
  answerAssignment(id: string, sessionLevelId: string, rawAnswer: string, requestId: string): Promise<GameplayAnswerResult>;
  startMinigameAttempt(id: string, sessionLevelId: string, requestId: string,
    cancellation?: ReadCancellation): Promise<GameplayMinigameStartResult>;
  answerMinigameAssignment(id: string, sessionLevelId: string, minigame: GameplayMinigameSubmitInput,
    requestId: string, cancellation?: ReadCancellation): Promise<GameplayAnswerResult>;
  suspendSession?(): void;
  observeSessionLoss?(listener: (failure: GameFailure) => void): void;
  attachPush?(device: PushDevice): void;
  syncPush?(force: boolean): Promise<PushStatus>;
  matchesPushProfile?(profileId: string): Promise<boolean>;
  retryPushRemoval?(): void;
  journeyPushSubscription?(cancellation?: ReadCancellation): Promise<JourneyPushSubscription>;
  updateJourneyPushSubscription?(command: PushSubscriptionCommand): Promise<JourneyPushSubscription>;
  progressWatches?(cancellation?: ReadCancellation): Promise<ProgressWatchList>;
  progressWatch?(id: string, cancellation?: ReadCancellation): Promise<ProgressWatchDetail>;
  updateProgressWatch?(id: string, command: ProgressWatchCommand): Promise<ProgressWatchDetail>;
  logout(): Promise<void>;
}
