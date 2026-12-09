import { GameNotification } from './GameNotification';
import { GameReward } from './GameReward';
import { HomeLetter } from './HomeLetter';
import { AssignmentSummary } from './Models';

export class LobbyFeed {
  assignments: AssignmentSummary[] = [];
  rewards: GameReward[] = [];
  notifications: GameNotification[] = [];
  homeLetters: HomeLetter[] = [];
}
