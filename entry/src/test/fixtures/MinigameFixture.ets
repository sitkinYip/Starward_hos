import { GameplayMinigameStartResult, GameplayMinigameSubmitInput } from '../../main/ets/business/GameplayModels';
import { GAMEPLAY_CHOICE_JSON, GAMEPLAY_COMPLETED_JSON, GAMEPLAY_CHOICE_QUESTION_JSON } from './GameplayFixture';

export const MINIGAME_ENTRY = 'https://games.sitkin.top/minigames/star-pulse/0123456789/index.html';
export const MINIGAME_CONFIG = '{"entryUrl":"' + MINIGAME_ENTRY + '","slug":"star-pulse",' +
  '"versionHash":"0123456789","judgeMode":"score","minScore":42,"bgmPolicy":"pause_host","orientation":"landscape",' +
  '"allowReplay":true,"actionLabel":"开启星轨","gameConfig":{"stars":[1,2],"mode":"练习"}}';
const QUESTION = GAMEPLAY_CHOICE_QUESTION_JSON.replace('"kind":"choice"', '"kind":"minigame","minigame":' +
  MINIGAME_CONFIG);
export const MINIGAME_ACTIVE = GAMEPLAY_CHOICE_JSON.replace(GAMEPLAY_CHOICE_QUESTION_JSON, QUESTION)
  .replace('"id":"step1"', '"id":"step1","hasPenalty":true');
export const MINIGAME_COMPLETED = GAMEPLAY_COMPLETED_JSON.replace(GAMEPLAY_CHOICE_QUESTION_JSON, QUESTION)
  .replace('"id":"step1"', '"id":"step1","lastSubmissionMeta":{"outcome":"passed","score":66,"summary":"星轨连结",' +
    '"durationMs":12345,"stats":{"星数":6,"评级":"良好"}}');
export const MINIGAME_START = '{"mode":"play","attemptToken":"fake-ticket","startedAt":"2026-12-04T05:00:00Z",' +
  '"expiresAt":"2026-12-04T07:00:00Z","serverTime":"2026-12-04T05:00:01Z"}';
export const MINIGAME_REPLAY = '{"mode":"replay","attemptToken":null,"startedAt":"2026-12-04T05:00:00Z",' +
  '"expiresAt":null,"serverTime":"2026-12-04T05:00:00Z"}';

export function minigameInput(): GameplayMinigameSubmitInput {
  return { attemptToken: 'fake-ticket', outcome: 'passed', score: 66, answer: '星轨',
    summary: '连结', durationMs: 2360 };
}

export function minigameTicket(): GameplayMinigameStartResult {
  const start = new GameplayMinigameStartResult();
  start.attemptToken = 'fake-ticket';
  start.startedAt = new Date().toISOString();
  start.serverTime = start.startedAt;
  start.expiresAt = new Date(Date.now() + 7200000).toISOString();
  return start;
}
