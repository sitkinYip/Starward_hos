import { AnnualRepeat, validRepeat, WearCompanionConfig, WearSceneIcons, WearTone, validCalendarDay, validAutoSeconds, validPulseMs,
  wearIcon, wearText, wearTone } from 'wear_common';
import { GameFailure } from '../business/Models';
import { JsonReader } from './JsonReader';

function invalid(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '穿戴服务返回了不兼容的数据。');
}

const reader: JsonReader = new JsonReader(invalid);

function section(value: Object): Record<string, Object> | undefined {
  if (!value || typeof value !== 'object' || Array.isArray(value)) { return undefined; }
  return value as Record<string, Object>;
}

function identifier(value: Object, max: number): boolean {
  return wearText(value, max) && /^[a-zA-Z0-9_-]+$/.test(value as string);
}

// The outer account and version are mandatory. Unknown additive fields are safe to skip.
export function decodeWearConfig(body: string, owner: string): WearCompanionConfig {
  const source = reader.parse(body);
  if (!owner || source['v'] !== 1 || source['player'] !== owner || typeof source['enabled'] !== 'boolean') {
    throw invalid();
  }
  const config = new WearCompanionConfig();
  config.enabled = source['enabled'] as boolean;
  const refresh = source['refreshSeconds'] as number;
  config.refreshSeconds = Number.isSafeInteger(refresh) && refresh >= 5 && refresh <= 900 ? refresh : 300;
  if (!config.enabled) { return config; }
  const caption = source['captionMode'];
  if (caption === 'hidden' || caption === 'label') { config.captionMode = caption as string; }
  const milestone = section(source['milestone']);
  if (milestone) {
    const date = milestone['date'];
    const label = milestone['label'];
    const kind = milestone['type'] ?? 'anniversary';
    config.milestone = { date: (kind === 'anniversary' || kind === 'countdown') &&
      typeof date === 'string' && validCalendarDay(date) ? date : '',
      type: kind === 'countdown' ? 'countdown' : 'anniversary',
      label: wearText(label, 8) ? label as string : '' };
    if (milestone['repeat'] !== undefined) {
      const repeat = reader.oneOf(milestone['repeat'], ['solar', 'lunar']) as AnnualRepeat;
      if (!validRepeat(config.milestone.date, kind as string, repeat)) { throw invalid(); }
      config.milestone.repeat = repeat;
    }
  }
  const radar = section(source['radar']);
  if (radar && wearText(radar['label'], 8)) {
    config.radar = { tone: wearTone(radar['tone']) ? radar['tone'] as WearTone : 'idle', label: radar['label'] as string };
  }
  const event = section(source['awakening']);
  if (event && identifier(event['key'], 40) && identifier(event['letterId'], 100) &&
    (event['assignmentId'] === '' || identifier(event['assignmentId'], 100))) {
    config.awakening = { key: event['key'] as string, letterId: event['letterId'] as string,
      assignmentId: event['assignmentId'] as string };
  }
  const effects = section(source['effects']);
  const art = effects ? section(effects['icons']) : undefined;
  const icons = new WearSceneIcons();
  icons.home = wearIcon(art?.['home']);
  icons.radar = wearIcon(radar?.['icon']) || wearIcon(art?.['radar']);
  icons.waiting = wearIcon(art?.['waiting']);
  icons.ready = wearIcon(art?.['ready']);
  icons.pending = wearIcon(art?.['pending']);
  icons.pulse = wearIcon(art?.['pulse']);
  if (icons.home || icons.radar || icons.waiting || icons.ready || icons.pending || icons.pulse) {
    config.icons = icons;
  }
  if (effects) {
    const delay = effects['autoSeconds'] as number;
    const length = effects['pulseMs'] as number;
    if (validAutoSeconds(delay)) { config.timing.autoSeconds = delay; }
    if (validPulseMs(length)) { config.timing.pulseMs = length; }
    config.timing.vibration = effects['vibration'] !== false;
    config.pulse = effects['pulse'] !== false;
    config.finale = effects['finale'] !== false;
  }
  return config;
}

export function validateWearReceipt(body: string, key: string): void {
  const source = reader.parse(body);
  if (source['id'] !== key || source['status'] !== 'presented') { throw invalid(); }
}
