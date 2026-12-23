import { MilestoneCalendar } from 'wear_common';
import { DateFormat, validCalendar } from './MilestoneBook';
import { validWidgetMilestone, WidgetMilestone, widgetMilestone } from './WidgetMilestone';
import { assignmentKind } from './AssignmentState';
import { AssignmentSummary, avatarMimeType, Player } from './Models';
import { passportRemainingXp, PassportSummary, playerExperiencePercent, summarizePassport } from './PassportSummary';
import { ProgressAttempt, ProgressWatch, ProgressWatchDetail } from './ProgressWatch';

export type WidgetKind = 'journey' | 'passport' | 'companion' | 'milestone';
export const WIDGET_AVATAR_MAX_BYTES: number = 2 * 1024 * 1024;
type WidgetJourneyState = 'active' | 'ready' | 'reward' | 'inbox' | 'complete' | 'idle';
type WidgetResult = 'correct' | 'incorrect' | 'none';

export class WidgetJourney {
  state: WidgetJourneyState = 'idle';
  assignmentId: string = '';
  title: string = '';
  solved: number = 0;
  total: number = 0;
  endsAt: number = 0;
  pending: number = 0;
  unread: number = 0;
}

export class WidgetPassport {
  name: string = '';
  level: number = 0;
  experience: number = 0;
  nextLevel: number | null = null;
  remainingXp: number = 0;
  solved: number | null = null;
  sessions: number | null = null;
  collected: number | null = null;
  complete: boolean = false;
  avatarKey?: string = '';
}

export class WidgetCompanion {
  watchId: string = '';
  playerName: string = '';
  title: string = '';
  position: number = 0;
  total: number = 0;
  result: WidgetResult = 'none';
  lastPosition: number = 0;
  lastAt: number = 0;
  expiresAt: number = 0;
}

export class WidgetSnapshot {
  readonly owner: string;
  readonly demo: boolean;
  readonly journey: WidgetJourney;
  readonly passport: WidgetPassport;
  readonly companion: WidgetCompanion | null;
  readonly datesOnly?: boolean;
  readonly milestones?: MilestoneCalendar;

  constructor(owner: string, demo: boolean, journey: WidgetJourney, passport: WidgetPassport,
    companion: WidgetCompanion | null, milestones?: MilestoneCalendar, datesOnly: boolean = false) {
    this.owner = owner;
    this.demo = demo;
    this.journey = journey;
    this.passport = passport;
    this.companion = companion;
    if (datesOnly) { this.datesOnly = true; }
    if (milestones !== undefined) { this.milestones = milestones; }
  }
}

export type WidgetClearMode = 'hide' | 'expired' | 'restore';

export function clearedSnapshot(previous: WidgetSnapshot | null, mode: WidgetClearMode): WidgetSnapshot | null {
  if (mode === 'hide' || !previous?.milestones?.items.length || (mode === 'restore' && !previous.datesOnly)) {
    return null;
  }
  const passport = new WidgetPassport();
  passport.name = '纪念日';
  return new WidgetSnapshot(previous.owner, previous.demo, new WidgetJourney(), passport, null, previous.milestones, true);
}

/** The renderer receives only its own slice. Each IPC update replaces the whole payload. */
export class WidgetPayload {
  wide: boolean = false;
  demo: boolean = false;
  journey: WidgetJourney | null = null;
  passport: WidgetPassport | null = null;
  companion: WidgetCompanion | null = null;
  milestone?: WidgetMilestone;
}

function hasFields(value: Object, fields: string[]): boolean {
  const keys: string[] = Object.keys(value);
  return keys.length === fields.length && fields.every((field: string) => keys.includes(field));
}

function validCount(value: number): boolean {
  return Number.isSafeInteger(value) && value >= 0;
}

function validDisplayText(value: string): boolean {
  return typeof value === 'string' && displayText(value, '') === value;
}

/** The persisted and IPC formats reject unrecognized fields even when the required fields are present. */
function validWidgetJourney(journey: WidgetJourney): boolean {
  if (!journey || !hasFields(journey,
    ['state', 'assignmentId', 'title', 'solved', 'total', 'endsAt', 'pending', 'unread'])) { return false; }
  const focus: boolean = journey.state === 'active' || journey.state === 'ready';
  const reminder: boolean = journey.state === 'reward' || journey.state === 'inbox';
  return (focus ? widgetTargetId(journey.assignmentId) && journey.title.length > 0 :
    (reminder || journey.state === 'complete' || journey.state === 'idle') &&
    journey.assignmentId === '' && journey.title === '' && journey.endsAt === 0) &&
    validDisplayText(journey.title) && validCount(journey.solved) && validCount(journey.total) &&
    journey.solved <= journey.total && validCount(journey.endsAt) && validCount(journey.pending) &&
    validCount(journey.unread);
}

function validWidgetPassport(passport: WidgetPassport): boolean {
  if (!passport) { return false; }
  const fields: string[] = ['name', 'level', 'experience', 'nextLevel', 'remainingXp', 'solved', 'sessions',
    'collected', 'complete'];
  if (passport.avatarKey !== undefined) { fields.push('avatarKey'); }
  return hasFields(passport, fields) &&
    (passport.avatarKey === undefined || passport.avatarKey === '' || widgetAvatarKey(passport.avatarKey)) &&
    validDisplayText(passport.name) && passport.name.length > 0 && validCount(passport.level) &&
    validCount(passport.experience) && passport.experience <= 100 && validCount(passport.remainingXp) &&
    (passport.nextLevel === null || validCount(passport.nextLevel)) &&
    (passport.solved === null || validCount(passport.solved)) &&
    (passport.sessions === null || validCount(passport.sessions)) &&
    (passport.collected === null || validCount(passport.collected)) && typeof passport.complete === 'boolean';
}

function validWidgetCompanion(companion: WidgetCompanion): boolean {
  return !!companion && hasFields(companion,
    ['watchId', 'playerName', 'title', 'position', 'total', 'result', 'lastPosition', 'lastAt', 'expiresAt']) &&
    widgetTargetId(companion.watchId, true) && validDisplayText(companion.playerName) && validDisplayText(companion.title) &&
    validCount(companion.position) && validCount(companion.total) &&
    (companion.result === 'correct' || companion.result === 'incorrect' || companion.result === 'none') &&
    validCount(companion.lastPosition) && validCount(companion.lastAt) &&
    validCount(companion.expiresAt) && companion.expiresAt > 0;
}

export function validWidgetSnapshot(snapshot: WidgetSnapshot): boolean {
  if (!snapshot) { return false; }
  const fields: string[] = ['owner', 'demo', 'journey', 'passport', 'companion'];
  if (snapshot.datesOnly !== undefined) {
    if (snapshot.datesOnly !== true || !snapshot.milestones || snapshot.companion !== null) { return false; }
    fields.push('datesOnly');
  }
  if (snapshot.milestones !== undefined) { fields.push('milestones'); }
  return hasFields(snapshot, fields) && (snapshot.milestones === undefined || validCalendar(snapshot.milestones)) &&
    typeof snapshot.owner === 'string' && typeof snapshot.demo === 'boolean' &&
    validWidgetJourney(snapshot.journey) && validWidgetPassport(snapshot.passport) &&
    (snapshot.companion === null || validWidgetCompanion(snapshot.companion));
}

export function readWidgetPayload(serialized: string, kind: WidgetKind): WidgetPayload {
  if (serialized.length === 0 || serialized.length > 4096) { return new WidgetPayload(); }
  try {
    const payload: WidgetPayload = JSON.parse(serialized) as WidgetPayload;
    const fields: string[] = ['wide', 'demo', 'journey', 'passport', 'companion'];
    if (payload.milestone !== undefined) { fields.push('milestone'); }
    if (hasFields(payload, fields) &&
      (payload.milestone === undefined || (kind === 'milestone' && validWidgetMilestone(payload.milestone))) &&
      typeof payload.wide === 'boolean' && typeof payload.demo === 'boolean' &&
      (payload.journey === null || (kind === 'journey' && validWidgetJourney(payload.journey))) &&
      (payload.passport === null || (kind === 'passport' && validWidgetPassport(payload.passport))) &&
      (payload.companion === null || (kind === 'companion' && validWidgetCompanion(payload.companion)))) { return payload; }
  } catch {
    // The host can create a preview before it supplies a binding.
  }
  return new WidgetPayload();
}

export function widgetTargetId(value: Object | undefined, watch: boolean = false): boolean {
  if (typeof value !== 'string') { return false; }
  const pattern: RegExp = watch ? /^[a-z0-9]{15}$/ : /^[A-Za-z0-9_-]{1,100}$/;
  return value.match(pattern)?.[0] === value;
}

export function widgetAvatarKey(value: Object | undefined): boolean {
  return typeof value === 'string' && value.match(/^av_[0-9a-f]{32}$/)?.[0] === value;
}

export function validWidgetAvatarData(data: ArrayBuffer): boolean {
  return data.byteLength > 0 && data.byteLength <= WIDGET_AVATAR_MAX_BYTES && avatarMimeType(data).length > 0;
}

export function widgetFormId(value: Object | undefined): string {
  const id: string = typeof value === 'number' && Number.isSafeInteger(value) ? value.toString() :
    (typeof value === 'string' ? value : '');
  return id.length > 0 && id.match(/^[1-9][0-9]{0,18}$/)?.[0] === id ? id : '';
}

function displayText(value: string, fallback: string): string {
  const clean: string = value.replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/g, ' ')
    .replace(/\s+/g, ' ').trim();
  if (clean.length === 0 || /(?:[a-z][a-z0-9+.-]*:\/\/|www\.)/i.test(clean)) { return fallback; }
  return Array.from(clean).slice(0, 60).join('');
}

function time(value: string): number {
  const parsed: number = Date.parse(value);
  return Number.isFinite(parsed) ? Math.max(0, parsed) : 0;
}

export function widgetAttemptTime(timestamp: number): string {
  const date: Date = new Date(timestamp);
  if (timestamp <= 0 || !Number.isFinite(date.getTime())) { return ''; }
  const month: string = (date.getMonth() + 1).toString().padStart(2, '0');
  const day: string = date.getDate().toString().padStart(2, '0');
  const hour: string = date.getHours().toString().padStart(2, '0');
  const minute: string = date.getMinutes().toString().padStart(2, '0');
  return `${month}-${day} ${hour}:${minute}`;
}

function allCompleted(assignments: AssignmentSummary[] | null): boolean {
  const assigned: AssignmentSummary[] = assignments?.filter((item: AssignmentSummary) => item.status !== 'cancelled') ?? [];
  return assigned.length > 0 && assigned.every((item: AssignmentSummary) => item.status === 'completed');
}

function reminders(pending: number, unread: number, complete: boolean): WidgetJourney {
  const journey: WidgetJourney = new WidgetJourney();
  journey.pending = pending;
  journey.unread = unread;
  if (pending > 0) { journey.state = 'reward'; }
  else if (unread > 0) { journey.state = 'inbox'; }
  else if (complete) { journey.state = 'complete'; }
  return journey;
}

export function deriveWidgetJourney(assignments: AssignmentSummary[] | null, rank: number,
  pending: number, unread: number, now: number, completeList: boolean = true): WidgetJourney {
  const journey: WidgetJourney = reminders(pending, unread, completeList && allCompleted(assignments));
  let active: AssignmentSummary | undefined;
  let ready: AssignmentSummary | undefined;
  let waiting: AssignmentSummary | undefined;
  for (const item of assignments ?? []) {
    if (!widgetTargetId(item.id)) { continue; }
    const kind: string = assignmentKind(item, rank, now);
    if (kind === 'active') { active = item; break; }
    if (kind === 'ready' && ready === undefined) { ready = item; }
    if (kind === 'waiting' && waiting === undefined && rank >= item.minLevel &&
      (item.maxLevel === null || rank <= item.maxLevel)) { waiting = item; }
  }
  const focus: AssignmentSummary | undefined = active ?? ready ?? waiting;
  if (focus !== undefined) {
    journey.state = active === undefined ? 'ready' : 'active';
    journey.assignmentId = focus.id;
    journey.title = displayText(focus.title, '当前场次');
    journey.solved = focus.completedLevels;
    journey.total = focus.totalLevels;
    journey.endsAt = time(focus.endsAt);
  }
  return journey;
}

export function deriveWidgetPassport(player: Player, assignments: AssignmentSummary[] | null,
  collected: number | null, avatarKey: string = ''): WidgetPassport {
  const passport: WidgetPassport = new WidgetPassport();
  const stats: PassportSummary = summarizePassport(assignments, collected);
  passport.name = displayText(player.displayName, '星旅人');
  passport.level = player.level.order;
  passport.nextLevel = player.nextLevel?.order ?? null;
  passport.remainingXp = passportRemainingXp(player);
  passport.experience = playerExperiencePercent(player, 'rounded');
  passport.solved = stats.solved;
  passport.sessions = stats.sessions;
  passport.collected = stats.rewards;
  passport.complete = allCompleted(assignments);
  passport.avatarKey = player.avatar.length > 0 && widgetAvatarKey(avatarKey) ? avatarKey : '';
  return passport;
}

export function eligibleWidgetWatch(watch: ProgressWatch, now: number): boolean {
  return widgetTargetId(watch.id, true) && watch.subscribed && time(watch.expiresAt) > now;
}

export function deriveWidgetCompanion(detail: ProgressWatchDetail, now: number): WidgetCompanion | null {
  const watch: ProgressWatch = detail.watch;
  if (!eligibleWidgetWatch(watch, now)) { return null; }
  const companion: WidgetCompanion = new WidgetCompanion();
  const last: ProgressAttempt | undefined = detail.recent[0];
  companion.watchId = watch.id;
  companion.playerName = displayText(watch.playerName, '同行者');
  companion.title = displayText(watch.title, '同行场次');
  companion.total = detail.total;
  // The most recent judged question is the focus of the card, even after play advances.
  companion.position = last?.position ?? (detail.currentPosition > 0 ? detail.currentPosition : detail.solved);
  companion.lastPosition = last?.position ?? 0;
  companion.lastAt = time(last?.submittedAt ?? '');
  if (last?.result === 'correct' || last?.result === 'incorrect') { companion.result = last.result; }
  companion.expiresAt = time(watch.expiresAt);
  return companion;
}

export function widgetPayload(kind: WidgetKind, wide: boolean, snapshot: WidgetSnapshot | null,
  now: number, selected: string = '', format: DateFormat = wide ? 'wide' : 'square'): WidgetPayload {
  const payload: WidgetPayload = new WidgetPayload();
  payload.wide = wide;
  if (snapshot === null || (snapshot.datesOnly && kind !== 'milestone')) { return payload; }
  payload.demo = snapshot.demo;
  switch (kind) {
    case 'journey':
      payload.journey = currentWidgetJourney(snapshot.journey, now);
      break;
    case 'passport':
      const passport: WidgetPassport = snapshot.passport;
      payload.passport = {
        name: passport.name, level: passport.level, experience: passport.experience,
        nextLevel: passport.nextLevel, remainingXp: passport.remainingXp, solved: passport.solved,
        sessions: passport.sessions, collected: passport.collected, complete: passport.complete,
        avatarKey: passport.avatarKey ?? ''
      };
      break;
    case 'milestone':
      if (snapshot.milestones) { payload.milestone = widgetMilestone(snapshot.milestones, selected, now, format); }
      break;
    case 'companion':
      if (snapshot.companion !== null && snapshot.companion.expiresAt > now) { payload.companion = snapshot.companion; }
      break;
  }
  return payload;
}

export function currentWidgetJourney(journey: WidgetJourney | null, now: number): WidgetJourney | null {
  if (journey !== null && journey.endsAt > 0 && journey.endsAt <= now) {
    return reminders(journey.pending, journey.unread, false);
  }
  return journey;
}

export function widgetIntent(kind: WidgetKind, payload: WidgetPayload, now: number): string {
  switch (kind) {
    case 'journey':
      const journey: WidgetJourney | null = currentWidgetJourney(payload.journey, now);
      if (journey === null) { return 'login'; }
      if (journey.assignmentId.length > 0) { return 'assignment:' + journey.assignmentId; }
      if (journey.state === 'reward') { return 'rewards'; }
      return journey.state === 'inbox' ? 'inbox' : 'journey';
    case 'passport':
      return payload.passport === null ? 'login' : 'passport';
    case 'milestone':
      return 'milestone';
    case 'companion':
      return payload.companion === null || payload.companion.expiresAt <= now ? 'journey' :
        'progress:' + payload.companion.watchId;
  }
}
