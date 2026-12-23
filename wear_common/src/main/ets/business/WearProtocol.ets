import { validDayRules } from './Milestone';
import { WearP2pPacket, WearSyncProfile, validProfile, validSceneIcons, validTiming,
  wearHaloColor, wearIcon, wearText } from './WearCompanionModels';

export type WearPeerRole = 'phone' | 'watch';

function positive(value: Object): boolean {
  return typeof value === 'number' && Number.isSafeInteger(value) && value > 0;
}

function validPacket(data: Record<string, Object>, sender: WearPeerRole): boolean {
  const size: number = Object.keys(data).length;
  if (data['v'] !== 1 || !wearText(data['scope'], 64) || !/^[a-zA-Z0-9_-]+$/.test(data['scope'] as string)) {
    return false;
  }
  const key: Object = data['key'];
  if (sender === 'watch') {
    if (data['type'] === 'watch_annual_ready') { return size === 4 && positive(data['ts']); }
    if (data['type'] === 'watch_profile_ready') {
      return size === 4 && (data['ts'] === 0 || positive(data['ts']));
    }
    if (data['type'] === 'watch_profile_ack') {
      return size === 5 && positive(data['ts']) && positive(data['revision']);
    }
    if (data['type'] === 'watch_calendar' || data['type'] === 'watch_day_rules') { return size === 3; }
    if (data['type'] === 'watch_artwork') { return size === 4 && data['iconSet'] === 2; }
    if (data['type'] === 'watch_capabilities') {
      return size === 4 && data['finaleHalo'] === true;
    }
    if (data['type'] === 'watch_worn_ack') {
      return size === 5 && wearText(key, 40) && (data['source'] === 'tap' || data['source'] === 'auto');
    }
    if (data['type'] !== 'watch_state') { return false; }
    if (size === 4) { return data['finaleIcons'] === true; }
    // Accept the former watch layout on receive for existing paired builds.
    return typeof data['worn'] === 'boolean' &&
      wearText(data['pendingKey'], 40, true) && (size === 5 || (size === 6 && data['finaleIcons'] === true));
  }
  switch (data['type']) {
    case 'hello':
      return size === 4 && Number.isSafeInteger(data['ts']) && (data['ts'] as number) > 0;
    case 'sync_profile':
      const profile = data as Object as WearSyncProfile;
      const numbered = data['ts'] !== undefined || data['revision'] !== undefined;
      if (numbered && (!positive(data['ts']) || !positive(data['revision']))) { return false; }
      return validProfile(profile) && (profile.timing === undefined || validTiming(profile.timing)) &&
        (profile.icons === undefined || validSceneIcons(profile.icons)) &&
        (profile.countdown === undefined || (profile.countdown === true && !!profile.milestoneDate)) &&
        (profile.dayRules === undefined || (!!profile.milestoneDate && validDayRules(profile.dayRules))) &&
        size === 10 + (profile.repeat ? 1 : 0) + (numbered ? 2 : 0) + (profile.countdown ? 1 : 0) + (profile.dayRules ? 1 : 0) +
          (profile.timing ? 1 : 0) + (profile.icons ? 1 : 0);
    case 'arm_awakening':
    case 'ack_awakening':
      return size === 4 && wearText(key, 40);
    case 'pulse_xp':
      return size === 4 && Number.isSafeInteger(data['delta']) && (data['delta'] as number) > 0;
    case 'enter_finale':
      const extras = (wearIcon(data['icon']) ? 1 : 0) + (wearHaloColor(data['haloColor']) ? 1 : 0);
      return wearText(data['line'], 16) && size === 4 + extras;
    case 'exit_finale':
      return size === 3;
    default:
      return false;
  }
}

export function decodeWearPacket(text: string, sender: WearPeerRole): WearP2pPacket | null {
  try {
    if (!text || text.length >= 4096 || encodeURIComponent(text).replace(/%[0-9A-F]{2}/g, 'x').length >= 4096) {
      return null;
    }
    const data = JSON.parse(text) as Record<string, Object>;
    if (data === null || typeof data !== 'object' || Array.isArray(data) || !validPacket(data, sender)) { return null; }
    return data as Object as WearP2pPacket;
  } catch { return null; }
}

export function encodeWearPacket(packet: WearP2pPacket, sender: WearPeerRole): string | null {
  const text: string = JSON.stringify(packet);
  return decodeWearPacket(text, sender) === null ? null : text;
}
