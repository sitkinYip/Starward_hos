import { customDayRules, DayRules, wearText, WearCompanionConfig, WearSceneIcons, WearSyncProfile } from 'wear_common';
import { dateText, localDateId, WatchDateChoice } from './MilestoneBook';

function watchLabel(label: string): string {
  let value = label.trim().slice(0, 8).trim();
  // Do not split an emoji at the watch's eight UTF-16 unit limit.
  if (/[\uD800-\uDBFF]$/.test(value)) { value = value.slice(0, -1).trim(); }
  return wearText(value, 8) ? value : '';
}

function overrideHome(icons: WearSceneIcons | undefined, home: string): WearSceneIcons {
  const result = new WearSceneIcons();
  result.home = home;
  if (icons) {
    result.waiting = icons.waiting;
    result.ready = icons.ready;
    result.pending = icons.pending;
    result.radar = icons.radar;
    result.pulse = icons.pulse;
  }
  return result;
}

export function shouldRefreshWatchCalendar(choice: WatchDateChoice, config: WearCompanionConfig): boolean {
  const entry = choice.entry;
  if (choice.pinned) { return !!entry && !localDateId(entry.id); }
  if (!entry && !config.milestone?.date) { return false; }
  return (entry?.date ?? '') !== (config.milestone?.date ?? '') ||
    entry?.label !== config.milestone?.label || entry?.type !== config.milestone?.type ||
    entry?.repeat !== config.milestone?.repeat;
}

// A fresh calendar can remove or replace the default between two wearable config reads.
// A cached default alone must not replace the server's current projection.
export function applyWatchDate(profile: WearSyncProfile, choice: WatchDateChoice,
  config: WearCompanionConfig, rank: string): void {
  const entry = choice.entry;
  const local = !!entry && localDateId(entry.id);
  const chosen = choice.pinned || choice.current ? entry : config.milestone;
  const type = chosen?.type ?? 'anniversary';
  profile.milestoneDate = chosen?.date ?? '';
  profile.milestoneLabel = watchLabel(chosen?.label ?? '');
  profile.rankName = config.captionMode === 'hidden' ? '' :
    config.captionMode === 'label' || local ? profile.milestoneLabel : rank;
  if (profile.milestoneDate && type === 'countdown') {
    profile.countdown = true;
    if (chosen?.repeat) { profile.repeat = chosen.repeat; }
  }
  if (entry?.look && profile.milestoneDate && entry.date === chosen?.date && entry.label === chosen.label &&
    entry.type === type && entry.repeat === chosen.repeat) {
    const rules = new DayRules(type, entry.look.rules);
    if (!dateText(entry.look).showPrefix) { rules.hidePrefix = true; }
    if (customDayRules(rules, type)) { profile.dayRules = rules; }
  }
  const override = local ? entry?.look?.watchIcon : undefined;
  profile.icons = override === undefined ? config.icons : overrideHome(config.icons, override);
}
