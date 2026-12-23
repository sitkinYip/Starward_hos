import { AnnualRepeat, annualTarget, validRepeat } from './Recurrence';
import { DayRules, Milestone, validCalendarDay } from './Milestone';

export type WearConnectionState = 'unsupported' | 'unauthorized' | 'disconnected' | 'connected';
export type WearTone = 'idle' | 'aurora' | 'amethyst' | 'gold';
export type WearSource = 'tap' | 'auto';
export type WearMessage = 'hello' | 'sync_profile' | 'arm_awakening' | 'pulse_xp' | 'enter_finale' |
  'watch_profile_ready' | 'watch_annual_ready' | 'watch_profile_ack' |
  'exit_finale' | 'ack_awakening' | 'watch_worn_ack' | 'watch_state' | 'watch_capabilities' | 'watch_artwork' | 'watch_calendar' | 'watch_day_rules';

export interface WearAwakening { key: string; letterId: string; assignmentId: string; }
export interface WearRadar { tone: WearTone; label: string; }
export class WearTiming {
  autoSeconds: number = 8;
  pulseMs: number = 1800;
  vibration: boolean = true;
}

export function validAutoSeconds(value: number): boolean {
  return Number.isSafeInteger(value) && (value === 0 || (value >= 3 && value <= 30));
}

export function validPulseMs(value: number): boolean {
  return Number.isSafeInteger(value) && value >= 800 && value <= 4000;
}

export function validTiming(value: WearTiming): boolean {
  return !!value && typeof value === 'object' && !Array.isArray(value) && Object.keys(value).length === 3 &&
    validAutoSeconds(value.autoSeconds) && validPulseMs(value.pulseMs) && typeof value.vibration === 'boolean';
}

export class WearCompanionConfig {
  icons?: WearSceneIcons;
  milestone?: Milestone;
  awakening?: WearAwakening;
  radar?: WearRadar;
  enabled: boolean = true;
  captionMode: string = 'rank';
  timing = new WearTiming();
  pulse: boolean = true;
  finale: boolean = true;
  refreshSeconds: number = 0;
}

export class WearSyncProfile {
  icons?: WearSceneIcons;
  displayName: string = '';
  rankName: string = '';
  milestoneDate: string = '';
  milestoneLabel: string = '';
  countdown?: boolean;
  repeat?: AnnualRepeat;
  dayRules?: DayRules;
  radarTone: WearTone = 'idle';
  radarLabel: string = '';
  awakeningKey: string = '';
  timing?: WearTiming;
}

export function wearText(value: Object | undefined, max: number, empty: boolean = false): boolean {
  if (typeof value !== 'string' || (!empty && !value) || value.length > max || value.trim() !== value ||
    /[\x00-\x1f\x7f\u2028\u2029\u202a-\u202e\u2066-\u2069]/.test(value)) { return false; }
  try { encodeURIComponent(value); return true; } catch { return false; }
}

// Unknown narrative artwork is optional. Never turn the value into a resource path.
const ORIGINAL_ICONS: string[] = ['orbit', 'heart', 'moon', 'rings'];
const EXTRA_ICONS: string[] = ['compass', 'comet', 'planet', 'letter', 'gem', 'bloom'];

export function wearIcon(value: Object | undefined, expanded: boolean = true): string {
  if (typeof value !== 'string') { return ''; }
  return ORIGINAL_ICONS.includes(value) || (expanded && EXTRA_ICONS.includes(value)) ? value : '';
}

export class WearSceneIcons {
  home: string = '';
  radar: string = '';
  waiting: string = '';
  ready: string = '';
  pending: string = '';
  pulse: string = '';
}

export function validSceneIcons(value: WearSceneIcons): boolean {
  if (!value || typeof value !== 'object' || Array.isArray(value) || Object.keys(value).length !== 6) { return false; }
  return [value.home, value.radar, value.waiting, value.ready, value.pending, value.pulse]
    .every((name: string) => name === '' || !!wearIcon(name));
}

export function wearHaloColor(value: Object | undefined): string {
  return typeof value === 'string' && /^#[0-9a-fA-F]{6}$/.test(value) ? value.toUpperCase() : '';
}

export class WearFinale {
  readonly line: string;
  readonly icon: string;
  readonly haloColor: string;

  constructor(line: string = '', icon: string = '', haloColor: string = '') {
    this.line = wearText(line, 16) ? line : '';
    this.icon = this.line ? wearIcon(icon) : '';
    this.haloColor = this.line ? wearHaloColor(haloColor) : '';
  }

  equals(other: WearFinale): boolean {
    return this.line === other.line && this.icon === other.icon && this.haloColor === other.haloColor;
  }
}

export function wearTone(value: Object): boolean {
  return value === 'idle' || value === 'aurora' || value === 'amethyst' || value === 'gold';
}

export function validProfile(profile: WearSyncProfile): boolean {
  return wearText(profile.displayName, 40, true) && wearText(profile.rankName, 24, true) &&
    wearText(profile.milestoneDate, 10, true) && (!profile.milestoneDate || validCalendarDay(profile.milestoneDate)) &&
    validRepeat(profile.milestoneDate, profile.countdown ? 'countdown' : 'anniversary', profile.repeat) &&
    wearText(profile.milestoneLabel, 8, true) && wearTone(profile.radarTone) &&
    wearText(profile.radarLabel, 8, true) && wearText(profile.awakeningKey, 40, true);
}

// The opaque scope is generated on the phone and stable per account. No account, letter or assignment IDs on the wire.
export class WearP2pPacket {
  v: number = 1;
  scope: string;
  type: WearMessage;
  ts?: number;
  revision?: number;
  displayName?: string;
  rankName?: string;
  milestoneDate?: string;
  milestoneLabel?: string;
  countdown?: boolean;
  repeat?: AnnualRepeat;
  dayRules?: DayRules;
  radarTone?: WearTone;
  radarLabel?: string;
  awakeningKey?: string;
  timing?: WearTiming;
  key?: string;
  source?: WearSource;
  delta?: number;
  line?: string;
  icon?: string;
  haloColor?: string;
  finaleIcons?: boolean;
  finaleHalo?: boolean;
  icons?: WearSceneIcons;
  iconSet?: number;
  worn?: boolean;
  pendingKey?: string;

  constructor(scope: string, type: WearMessage) {
    this.scope = scope;
    this.type = type;
  }

  static capabilities(scope: string): WearP2pPacket {
    const packet = new WearP2pPacket(scope, 'watch_capabilities');
    packet.finaleHalo = true;
    return packet;
  }

  static profileReceipt(scope: string, ts: number, revision: number): WearP2pPacket {
    const reply = new WearP2pPacket(scope, 'watch_profile_ack');
    reply.ts = ts;
    reply.revision = revision;
    return reply;
  }

  static artwork(scope: string): WearP2pPacket {
    const packet = new WearP2pPacket(scope, 'watch_artwork');
    packet.iconSet = 2;
    return packet;
  }

  static profile(scope: string, profile: WearSyncProfile, withIcons: boolean = true,
    withCountdown: boolean = true, withRules: boolean = true,
    withAnnual: boolean = true): WearP2pPacket {
    const packet = new WearP2pPacket(scope, 'sync_profile');
    packet.displayName = profile.displayName;
    packet.rankName = profile.rankName;
    const incompatible = profile.dayRules !== undefined && !withRules &&
      profile.dayRules.includeStart !== !profile.countdown;
    packet.milestoneDate = (profile.countdown && !withCountdown) || incompatible ? '' : profile.milestoneDate;
    if (profile.repeat && packet.milestoneDate) {
      if (withAnnual) { packet.repeat = profile.repeat; }
      else { packet.milestoneDate = annualTarget(profile.milestoneDate, profile.repeat, Date.now()); }
    }
    if (profile.countdown && packet.milestoneDate) { packet.countdown = true; }
    if (profile.dayRules && withRules && packet.milestoneDate) { packet.dayRules = profile.dayRules; }
    packet.milestoneLabel = profile.milestoneLabel;
    packet.radarTone = profile.radarTone;
    packet.radarLabel = profile.radarLabel;
    packet.awakeningKey = profile.awakeningKey;
    if (profile.timing) { packet.timing = profile.timing; }
    if (withIcons && profile.icons) { packet.icons = profile.icons; }
    return packet;
  }

  static keyed(scope: string, type: 'arm_awakening' | 'ack_awakening' | 'watch_worn_ack', key: string,
    source?: WearSource): WearP2pPacket {
    const packet = new WearP2pPacket(scope, type);
    packet.key = key;
    packet.source = source;
    return packet;
  }
}
