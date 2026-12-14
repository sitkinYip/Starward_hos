import { AssignmentDetail, AssignmentSummary, ExtraDisplay, GameFailure, Player, Rank } from '../business/Models';
import { GameNotification } from '../business/GameNotification';
import { GameReward } from '../business/GameReward';
import { LobbyFeed } from '../business/LobbyFeed';
import { PROGRESS_EVENT_KINDS, ProgressAttempt, ProgressWatch, ProgressWatchDetail, ProgressWatchList } from '../business/ProgressWatch';
import { JsonReader } from './JsonReader';
import { decodeHomeLetters } from './HomeLetterDecoder';
import { decodeArchiveDate } from './ArchiveDateDecoder';

export class LoginResult {
  token: string = '';
  playerId: string = '';
}

export class PasswordResult {
  token: string = '';
  player: Player = new Player();
}

function contractFailure(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '服务返回了不兼容的数据，请更新应用或联系管理员。');
}

export const dtoReader: JsonReader = new JsonReader(contractFailure, Infinity);

function decodeRank(value: Object): Rank {
  const source: Record<string, Object> = dtoReader.record(value);
  const rank: Rank = new Rank();
  rank.id = dtoReader.text(source['id'], true);
  rank.order = dtoReader.integer(source['order']);
  rank.name = dtoReader.text(source['name']);
  rank.minTotalXp = dtoReader.integer(source['minTotalXp']);
  return rank;
}

export function decodeExtraDisplay(value: Object): ExtraDisplay[] {
  // Match the formal Web extra.schema.ts optional-namespace compatibility:
  // isolate malformed historical extensions while keeping required DTO fields strict.
  const result: ExtraDisplay[] = [];
  if (!Array.isArray(value)) {
    return result;
  }
  const values: Object[] = value as Object[];
  const seen: string[] = [];
  for (let i: number = 0; i < Math.min(values.length, 100); i++) {
    const item: Object = values[i];
    if (item === null || typeof item !== 'object' || Array.isArray(item)) {
      continue;
    }
    const source: Record<string, Object> = item as Record<string, Object>;
    const key: Object = source['key'];
    const label: Object = source['label'];
    const text: Object = source['text'];
    if (typeof key !== 'string' || key.length > 60 || typeof label !== 'string' || label.length > 100 ||
      typeof text !== 'string' || text.length > 4000 || seen.indexOf(key as string) !== -1) {
      continue;
    }
    const display: ExtraDisplay = new ExtraDisplay();
    display.key = key as string;
    display.label = label as string;
    display.text = text as string;
    result.push(display);
    seen.push(display.key);
  }
  return result;
}

export function decodePlayerRecord(source: Record<string, Object>): Player {
  const player: Player = new Player();
  player.id = dtoReader.text(source['id'], true);
  player.account = dtoReader.text(source['account'], true);
  player.displayName = dtoReader.text(source['displayName']);
  player.avatar = dtoReader.text(source['avatar']);
  player.mustChangePassword = dtoReader.bool(source['mustChangePassword']);
  player.totalXp = dtoReader.integer(source['totalXp']);
  player.level = decodeRank(source['level']);
  const next: Object = source['nextLevel'];
  player.nextLevel = next === null ? null : decodeRank(next);
  player.extraDisplay = decodeExtraDisplay(source['extraDisplay']);
  return player;
}

function fillSummary(target: AssignmentSummary, source: Record<string, Object>): void {
  target.id = dtoReader.text(source['id'], true);
  target.player = dtoReader.text(source['player'], true);
  target.session = dtoReader.text(source['session'], true);
  target.status = dtoReader.text(source['status'], true);
  if (target.status !== 'assigned' && target.status !== 'active' &&
    target.status !== 'completed' && target.status !== 'cancelled') {
    throw contractFailure();
  }
  target.order = dtoReader.integer(source['order']);
  target.startsAt = dtoReader.date(source['startsAt']);
  target.endsAt = dtoReader.date(source['endsAt']);
  target.startedAt = dtoReader.date(source['startedAt']);
  target.completedAt = dtoReader.date(source['completedAt']);
  target.previousAssignment = dtoReader.text(source['previousAssignment']);
  target.title = dtoReader.text(source['title']);
  target.description = dtoReader.text(source['description']);
  target.minLevel = dtoReader.integer(source['minLevel']);
  target.maxLevel = source['maxLevel'] === null ? null : dtoReader.integer(source['maxLevel']);
  target.completedLevels = dtoReader.integer(source['completedLevels']);
  target.totalLevels = dtoReader.integer(source['totalLevels']);
  if (target.completedLevels > target.totalLevels) {
    throw contractFailure();
  }
}

export function decodeLogin(body: string): LoginResult {
  const source: Record<string, Object> = dtoReader.parse(body);
  const result: LoginResult = new LoginResult();
  result.token = dtoReader.text(source['token'], true);
  result.playerId = dtoReader.text(dtoReader.record(source['record'])['id'], true);
  return result;
}

export function decodePlayer(body: string): Player {
  return decodePlayerRecord(dtoReader.parse(body));
}

export function decodePassword(body: string): PasswordResult {
  const source: Record<string, Object> = dtoReader.parse(body);
  const result: PasswordResult = new PasswordResult();
  result.token = dtoReader.text(source['token'], true);
  result.player = decodePlayerRecord(dtoReader.record(source['player']));
  return result;
}

export function decodeFileToken(body: string): string {
  return dtoReader.text(dtoReader.parse(body)['token'], true);
}

export function decodeAssignments(body: string): AssignmentSummary[] {
  return decodeAssignmentItems(dtoReader.parse(body)['items']);
}

function decodeAssignmentItems(items: Object): AssignmentSummary[] {
  const values: Object[] = dtoReader.array(items);
  const result: AssignmentSummary[] = [];
  for (let i: number = 0; i < values.length; i++) {
    const summary: AssignmentSummary = new AssignmentSummary();
    fillSummary(summary, dtoReader.record(values[i]));
    result.push(summary);
  }
  return result;
}

export function decodeNotifications(body: string): GameNotification[] {
  return decodeNotificationItems(dtoReader.parse(body)['items']);
}

function decodeNotificationItems(items: Object): GameNotification[] {
  const values: Object[] = dtoReader.array(items);
  const ids: Set<string> = new Set<string>();
  return values.map((value: Object) => {
    const note: Record<string, Object> = dtoReader.record(value);
    const id: string = dtoReader.text(note['id'], true);
    if (ids.has(id)) { throw contractFailure(); }
    ids.add(id);
    return new GameNotification(id, dtoReader.text(note['title']), dtoReader.text(note['content']),
      dtoReader.text(note['popupTitle']), dtoReader.text(note['buttonText']), dtoReader.date(note['sentAt'], true),
      dtoReader.date(note['readAt']), dtoReader.text(note['assignmentId']));
  });
}

export function decodeRewards(body: string, playerId: string): GameReward[] {
  return decodeRewardItems(dtoReader.parse(body)['items'], playerId);
}

function decodeRewardItems(items: Object, playerId: string): GameReward[] {
  const values: Object[] = dtoReader.array(items);
  const ids: Set<string> = new Set<string>();
  return values.map((value: Object) => {
    const source: Record<string, Object> = dtoReader.record(value);
    const reward: GameReward = new GameReward();
    reward.id = dtoReader.text(source['id'], true);
    reward.player = dtoReader.text(source['player'], true);
    if (reward.player !== playerId) {
      throw new GameFailure('REWARDS_SCOPE_MISMATCH', '收藏与当前账号不一致，请重试。');
    }
    if (ids.has(reward.id)) { throw contractFailure(); }
    ids.add(reward.id);
    reward.assignment = dtoReader.text(source['assignment']);
    reward.quantity = dtoReader.integer(source['quantity']);
    const status: string = dtoReader.text(source['status']);
    if (status !== 'available' && status !== 'redeemed' && status !== 'voided') { throw contractFailure(); }
    reward.status = status;
    const claimDetails: string = dtoReader.text(source['claimDetails']);
    reward.claimDetails = status === 'available' ? claimDetails : '';
    reward.redeemedAt = dtoReader.date(source['redeemedAt']);
    reward.dateDisplay = decodeArchiveDate(source['dateDisplay']);
    reward.created = dtoReader.date(source['created'], true);
    const snapshot: Record<string, Object> = dtoReader.record(source['snapshot']);
    reward.snapshot.id = dtoReader.text(snapshot['id'], true);
    reward.snapshot.name = dtoReader.text(snapshot['name'], true);
    reward.snapshot.image = dtoReader.text(snapshot['image']);
    reward.snapshot.description = dtoReader.text(snapshot['description']);
    const method: string = dtoReader.text(snapshot['claimMethod']);
    if (method !== 'staff' && method !== 'location' && method !== 'locker') { throw contractFailure(); }
    reward.snapshot.claimMethod = method;
    reward.snapshot.publicInstructions = dtoReader.text(snapshot['publicInstructions']);
    return reward;
  });
}

export function decodeNotificationReceipt(body: string): string {
  return dtoReader.date(dtoReader.parse(body)['readAt'], true);
}

export function decodeLobbyFeed(body: string, playerId: string): LobbyFeed {
  const source: Record<string, Object> = dtoReader.parse(body);
  const result: LobbyFeed = new LobbyFeed();
  result.assignments = decodeAssignmentItems(dtoReader.record(source['assignments'])['items']);
  if (result.assignments.some((item: AssignmentSummary) => item.player !== playerId)) { throw contractFailure(); }
  result.rewards = decodeRewardItems(dtoReader.record(source['rewards'])['items'], playerId);
  result.notifications = decodeNotificationItems(dtoReader.record(source['notifications'])['items']);
  result.homeLetters = decodeHomeLetters(source['homeLetters']);
  return result;
}

export function decodeNotificationReceipts(body: string, requested: string[]): Map<string, string> {
  const items: Object = dtoReader.parse(body)['items'];
  const values: Object[] = dtoReader.array(items);
  const allowed: Set<string> = new Set(requested);
  const receipts: Map<string, string> = new Map();
  for (const item of values) {
    const source: Record<string, Object> = dtoReader.record(item);
    const id: string = dtoReader.text(source['id'], true);
    if (!allowed.has(id) || receipts.has(id)) { throw contractFailure(); }
    receipts.set(id, dtoReader.date(source['readAt'], true));
  }
  return receipts;
}

export function decodeAssignment(body: string): AssignmentDetail {
  return decodeAssignmentRecord(dtoReader.parse(body));
}

export function decodeAssignmentRecord(source: Record<string, Object>): AssignmentDetail {
  const detail: AssignmentDetail = new AssignmentDetail();
  fillSummary(detail, source);
  detail.currentIndex = dtoReader.integer(source['currentIndex']);
  detail.serverTime = dtoReader.date(source['serverTime'], true);
  detail.extraDisplay = decodeExtraDisplay(source['extraDisplay']);
  // Legacy start receipts can omit effects, so retain only the pre-entry grant identities here.
  const clues: Object = source['clues'];
  if (clues !== undefined) {
    detail.clueIds = dtoReader.array(clues).map((item: Object) => dtoReader.text(dtoReader.record(item)['id'], true));
  }
  return detail;
}

function decodeProgressWatch(value: Object): ProgressWatch {
  const source: Record<string, Object> = dtoReader.record(value);
  const watch: ProgressWatch = new ProgressWatch();
  watch.id = dtoReader.text(source['id'], true);
  watch.assignmentId = dtoReader.text(source['assignmentId'], true);
  watch.playerName = dtoReader.text(source['playerName'], true);
  watch.title = dtoReader.text(source['title'], true);
  watch.expiresAt = dtoReader.date(source['expiresAt'], true);
  watch.status = dtoReader.text(source['status']);
  watch.revision = dtoReader.integer(source['revision']);
  watch.subscribed = dtoReader.bool(source['subscribed']);
  watch.pushEnabled = dtoReader.bool(source['pushEnabled']);
  const kinds: Object = source['eventKinds'];
  if (!/^[a-z0-9]{15}$/.test(watch.id) || !['assigned', 'active', 'completed'].includes(watch.status) ||
    !Number.isSafeInteger(watch.revision) || watch.revision < 1 || !Array.isArray(kinds)) { throw contractFailure(); }
  for (const kind of kinds as Object[]) {
    if (typeof kind !== 'string' || !PROGRESS_EVENT_KINDS.includes(kind as string) ||
      watch.eventKinds.includes(kind as string)) { throw contractFailure(); }
    watch.eventKinds.push(kind as string);
  }
  if (watch.subscribed !== (watch.eventKinds.length > 0) || (watch.pushEnabled && !watch.subscribed)) {
    throw contractFailure();
  }
  return watch;
}

export function decodeProgressWatchList(body: string): ProgressWatchList {
  const source: Record<string, Object> = dtoReader.parse(body);
  const items: Object[] = dtoReader.array(source['items']);
  const list: ProgressWatchList = new ProgressWatchList();
  list.items = items.map((item: Object) => decodeProgressWatch(item));
  return list;
}

export function decodeProgressWatchDetail(body: string, id: string): ProgressWatchDetail {
  const source: Record<string, Object> = dtoReader.parse(body);
  const detail: ProgressWatchDetail = new ProgressWatchDetail();
  detail.watch = decodeProgressWatch(source['watch']);
  detail.pushAvailable = dtoReader.bool(source['pushAvailable']);
  detail.solved = dtoReader.integer(source['solved']);
  detail.total = dtoReader.integer(source['total']);
  detail.currentPosition = dtoReader.integer(source['currentPosition']);
  detail.completedAt = dtoReader.date(source['completedAt']);
  const recent: Object = source['recent'];
  if (detail.watch.id !== id || detail.solved > detail.total || !Array.isArray(recent) || recent.length > 20) {
    throw contractFailure();
  }
  detail.recent = (recent as Object[]).map((item: Object): ProgressAttempt => {
    const row: Record<string, Object> = dtoReader.record(item);
    const attempt: ProgressAttempt = new ProgressAttempt();
    attempt.id = dtoReader.text(row['id'], true);
    attempt.position = dtoReader.integer(row['position']);
    attempt.result = dtoReader.text(row['result']);
    attempt.submittedAt = dtoReader.date(row['submittedAt'], true);
    if (attempt.position < 1 || !['correct', 'incorrect'].includes(attempt.result)) { throw contractFailure(); }
    const submittedAnswer: Object = row['submittedAnswer'];
    const submittedOptionLabel: Object = row['submittedOptionLabel'];
    if (submittedAnswer !== undefined) {
      if (attempt.result !== 'incorrect' || typeof submittedAnswer !== 'string' ||
        submittedAnswer.length === 0 || submittedAnswer.length > 4000) { throw contractFailure(); }
      attempt.submittedAnswer = submittedAnswer;
    }
    if (submittedOptionLabel !== undefined) {
      if (attempt.submittedAnswer.length === 0 || typeof submittedOptionLabel !== 'string' ||
        submittedOptionLabel.length === 0 || submittedOptionLabel.length > 4000) { throw contractFailure(); }
      attempt.submittedOptionLabel = submittedOptionLabel;
    }
    return attempt;
  });
  return detail;
}

export function decodeApiFailure(body: string, status: number): GameFailure {
  let code: string = status === 401 ? 'UNAUTHORIZED' : 'REQUEST_FAILED';
  let message: string = status === 401 ? '账号或密码不正确' : '请求失败，请检查输入或联系游戏管理员';
  try {
    const source: Record<string, Object> = dtoReader.parse(body);
    const nested: Object = source['error'];
    if (nested !== null && typeof nested === 'object' && !Array.isArray(nested)) {
      const error: Record<string, Object> = dtoReader.record(nested);
      if (typeof error['code'] === 'string') {
        code = error['code'] as string;
      }
      if (typeof error['message'] === 'string') {
        message = error['message'] as string;
      }
    }
    // PocketBase auth failures use a different top-level schema. Keep the localized fallback.
  } catch (error) {
    // Proxies may return non-JSON error bodies; status still determines failure.
  }
  return new GameFailure(code, message, status);
}
