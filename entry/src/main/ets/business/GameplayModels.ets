import { AssignmentDetail, ExtraDisplay, Player } from './Models';

// Platform-independent gameplay projection of backend/contracts/game.ts.
// URLs and effects are data boundaries; decoding them does not implement media or clue playback.
export class GameplayContentBlock {
  text: string = '';
  hint: string = '';
  imageUrl: string = '';
  imageUrls: string[] = [];
  videoUrl: string = '';
}

export class GameplayOption {
  key: string = '';
  text: string = '';
  imageUrl: string = '';
  videoUrl: string = '';
}

export type GameplayMinigameMode = 'play' | 'replay';
export type GameplayMinigameOutcome = 'passed' | 'failed';
export type GameplayMinigameJudgeMode = 'result' | 'score' | 'answer';
export type GameplayMinigameOrientation = 'any' | 'portrait' | 'landscape';
export type GameplayMinigameStats = Record<string, string | number>;

export class GameplayMinigameConfig {
  entryUrl: string = '';
  slug: string = '';
  versionHash: string = '';
  judgeMode: GameplayMinigameJudgeMode = 'result';
  minScore: number | null = null;
  bgmPolicy: 'pause_host' | 'keep_host' = 'pause_host';
  orientation: GameplayMinigameOrientation = 'any';
  allowReplay: boolean = false;
  actionLabel: string = '';
  gameConfigJson: string = '{}';
}

export class GameplayMinigameSubmissionMeta {
  outcome: GameplayMinigameOutcome = 'failed';
  score: number | null = null;
  summary: string = '';
  durationMs: number | null = null;
  stats: GameplayMinigameStats | null = null;
}

export class GameplayMinigameStartResult {
  mode: GameplayMinigameMode = 'play';
  attemptToken: string | null = null;
  startedAt: string = '';
  expiresAt: string | null = null;
  serverTime: string = '';
}

export interface GameplayMinigamePayload {
  outcome: GameplayMinigameOutcome;
  score?: number;
  answer?: string;
  summary?: string;
  durationMs?: number;
  stats?: GameplayMinigameStats;
}

export interface GameplayMinigameSubmitInput extends GameplayMinigamePayload {
  attemptToken: string;
}

export class GameplayQuestion {
  id: string = '';
  kind: string = '';
  title: string = '';
  placeholder: string = '';
  content: GameplayContentBlock[] = [];
  options: GameplayOption[] = [];
  minigame: GameplayMinigameConfig | null = null;
}

export class GameplayPresentation {
  backgroundMode: string | undefined = undefined;
  hideTitle: boolean | undefined = undefined;
  bgmMode: string | undefined = undefined;
  bgmUrl: string | undefined = undefined;
  backgroundUrl: string | undefined = undefined;
  completionStyle: string | undefined = undefined;
}

export class GameplayLevel {
  id: string = '';
  position: number = 0;
  xp: number = 0;
  autoNext: boolean = false;
  completedAt: string = '';
  wrongCount: number = 0;
  cooldownUntil: string = '';
  locked: boolean = false;
  presentationOverride: GameplayPresentation = new GameplayPresentation();
  question: GameplayQuestion | null = null;
  lastAnswer: string = '';
  hasPenalty: boolean = false;
  lastSubmissionMeta: GameplayMinigameSubmissionMeta | null = null;
  extraDisplay: ExtraDisplay[] = [];
}

export class GameplayEffect {
  type: string = 'clue';
  clueId: string = '';
  autoPlay: boolean | undefined = undefined;
}

export class GameplayClueContent {
  title: string = '';
  text: string = '';
  url: string = '';
  imageUrls: string[] = [];
  buttonText: string = '';
  description: string | undefined = undefined;
  tips: string | undefined = undefined;
}

export class GameplayClue {
  trigger: string = '';
  id: string = '';
  source: string = 'session';
  definitionId: string = '';
  question: string = '';
  sessionLevel: string = '';
  kind: string = '';
  position: number = 0;
  narrative: string = '';
  autoPlay: boolean = false;
  content: GameplayClueContent = new GameplayClueContent();
  unlockedAt: string = '';
}

export class GameplayCompletionTarget {
  kind: string = '';
  id: string = '';
  url: string = '';
}

export class GameplaySnapshot {
  detail: AssignmentDetail = new AssignmentDetail();
  presentation: GameplayPresentation = new GameplayPresentation();
  completionTarget: GameplayCompletionTarget | null = null;
  levels: GameplayLevel[] = [];
  clues: GameplayClue[] = [];
  transitionEffects: GameplayEffect[] = [];
  transitionEffectsProvided: boolean = false;
}

export class GameplayAnswerResult {
  result: string = '';
  rejectedReason: string = '';
  nextAttemptToken: string = '';
  xpDelta: number = 0;
  rewardIds: string[] = [];
  effects: GameplayEffect[] = [];
  effectsProvided: boolean = false;
  assignment: GameplaySnapshot = new GameplaySnapshot();
  player: Player = new Player();
}
