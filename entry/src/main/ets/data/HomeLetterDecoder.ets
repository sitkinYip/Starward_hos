import { HOME_LETTER_LIMIT, HomeLetter, HomeLetterAckCommand, HomeLetterAckResult, HomeLetterAction,
  hasHomeLetterMessage, HomeLetterHeroType, HomeLetterTemplate, HomeLetterThemeMode, isHomeLetterId,
  HomeLetterScope, HomeLetterTrigger, ResolvedInvitation } from '../business/HomeLetter';
import { GameFailure } from '../business/Models';
import { JsonReader } from './JsonReader';

function contractFailure(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '服务返回了不兼容的首页信数据。');
}

const reader: JsonReader = new JsonReader(contractFailure);
const templates: HomeLetterTemplate[] = ['welcome', 'invitation', 'announcement', 'immersive'];
export const HOME_LETTER_TEMPLATES: string = templates.join(',');

function decodeLetter(value: Object): HomeLetter {
  const source: Record<string, Object> = reader.record(value);
  const letter: HomeLetter = new HomeLetter();
  letter.id = reader.text(source['id'], true);
  if (!isHomeLetterId(letter.id)) { throw contractFailure(); }
  letter.template = reader.oneOf(source['template'], templates) as HomeLetterTemplate;
  letter.hideTitle = reader.optionalBool(source['hideTitle']) === true && letter.template === 'immersive';
  letter.themeMode = reader.oneOf(source['themeMode'], ['auto', 'dark', 'light']) as HomeLetterThemeMode;
  letter.badgeText = reader.text(source['badgeText'], false, 32);
  letter.title = reader.text(source['title'], true, 80);
  if (letter.title.trim().length === 0) { throw contractFailure(); }
  letter.subtitle = reader.text(source['subtitle'], false, 160);
  letter.heroType = reader.oneOf(source['heroType'], ['none', 'image', 'video', 'lottie']) as HomeLetterHeroType;
  letter.heroUrl = reader.text(source['heroUrl'], letter.heroType !== 'none', 2000);
  letter.heroPosterUrl = reader.text(source['heroPosterUrl'], false, 2000);
  letter.heroLoop = reader.bool(source['heroLoop']);
  letter.deliveryScope = reader.oneOf(source['deliveryScope'] ?? 'lobby', ['lobby', 'global']) as HomeLetterScope;
  letter.triggerMode = reader.oneOf(source['triggerMode'] ?? 'auto', ['auto', 'direct']) as HomeLetterTrigger;
  letter.bgmUrl = reader.text(source['bgmUrl'] ?? '', false, 2000);
  letter.bgmLoop = letter.bgmUrl.length > 0 && (reader.optionalBool(source['bgmLoop']) ?? true);
  letter.heroMuted = letter.bgmUrl.length > 0 || (reader.optionalBool(source['heroMuted']) ?? letter.template === 'immersive');
  letter.content = reader.text(source['content'], false, 16000);
  letter.buttonText = reader.text(source['buttonText'], false, 40);
  letter.actionUrl = reader.text(source['actionUrl'], false, 2000);
  letter.dismissible = reader.bool(source['dismissible']);
  if (!hasHomeLetterMessage(letter) && (letter.heroType === 'none' || !letter.heroUrl.trim())) { throw contractFailure(); }
  return letter;
}

export function decodeInvitation(body: string, code: string): ResolvedInvitation {
  const source: Record<string, Object> = reader.parse(body);
  const account: string = reader.text(source['account'], false, 32);
  const assignmentId: string = reader.text(source['assignmentId'], false, 100);
  const letterId: string = reader.text(source['letterId'] ?? '', false, 100);
  if (reader.text(source['code'], true) !== code || (account && !/^[a-z0-9][a-z0-9._-]{2,31}$/.test(account)) ||
    (assignmentId && !isHomeLetterId(assignmentId)) || (letterId && !isHomeLetterId(letterId))) {
    throw contractFailure();
  }
  return { account, assignmentId, letterId };
}

export function decodeDirectLetter(body: string, id: string): HomeLetter {
  const letter: HomeLetter = decodeLetter(reader.parse(body));
  if (letter.id !== id) { throw contractFailure(); }
  return letter;
}

export function decodeGlobalLetters(body: string): HomeLetter[] {
  const source: Record<string, Object> = reader.parse(body);
  reader.array(source['items']);
  return decodeHomeLetters(source).filter((item: HomeLetter) => item.deliveryScope === 'global');
}

export function decodeHomeLetters(value: Object | undefined): HomeLetter[] {
  const letters: HomeLetter[] = [];
  if (value === undefined) { return letters; }
  let items: Object[];
  try {
    items = reader.array(reader.record(value)['items']);
  } catch {
    return letters;
  }
  for (const item of items) {
    try {
      const letter: HomeLetter = decodeLetter(item);
      if (letter.triggerMode === 'direct') { continue; }
      if (letters.some((queued: HomeLetter) => queued.id === letter.id)) { continue; }
      letters.push(letter);
      if (letters.length === HOME_LETTER_LIMIT) { break; }
    } catch {
      // 首页信是可选段，坏信不阻断其他有效信件或首页数据。
    }
  }
  return letters;
}

export function decodeHomeLetterAck(body: string, id: string, command: HomeLetterAckCommand): HomeLetterAckResult {
  const source: Record<string, Object> = reader.parse(body);
  const receipt: HomeLetterAckResult = new HomeLetterAckResult();
  receipt.id = reader.text(source['id'], true);
  receipt.letterId = reader.text(source['letterId'], true);
  receipt.viewCount = reader.integer(source['viewCount'], Number.MAX_SAFE_INTEGER, 1);
  receipt.lastViewedAt = reader.date(source['lastViewedAt'], true);
  receipt.lastAction = reader.oneOf(source['lastAction'], ['cta', 'dismiss']) as HomeLetterAction;
  receipt.lastRequestId = reader.text(source['lastRequestId'], true, 100);
  if (receipt.letterId !== id || receipt.lastAction !== command.action || receipt.lastRequestId !== command.requestId) {
    throw contractFailure();
  }
  return receipt;
}
