import { parseInternalJourneyLink } from './InternalLinks';

export type HomeLetterTemplate = 'welcome' | 'invitation' | 'announcement' | 'immersive';
export type HomeLetterThemeMode = 'auto' | 'dark' | 'light';
export type HomeLetterHeroType = 'none' | 'image' | 'video' | 'lottie';
export type HomeLetterAction = 'cta' | 'dismiss';
export type HomeLetterLinkKind = 'none' | 'internal' | 'external' | 'invalid';
export type HomeLetterScope = 'lobby' | 'global';
export type HomeLetterTrigger = 'auto' | 'direct';

export interface ResolvedInvitation {
  account: string;
  assignmentId: string;
  letterId: string;
}

export function isInvitationCode(code: string): boolean {
  return /^[A-Za-z0-9_-]{6,32}$/.test(code);
}

export class HomeLetter {
  id: string = '';
  deliveryScope: HomeLetterScope = 'lobby';
  triggerMode: HomeLetterTrigger = 'auto';
  bgmUrl: string = '';
  bgmLoop: boolean = false;
  heroMuted: boolean = true;
  template: HomeLetterTemplate = 'welcome';
  hideTitle: boolean = false;
  themeMode: HomeLetterThemeMode = 'auto';
  badgeText: string = '';
  title: string = '';
  subtitle: string = '';
  heroType: HomeLetterHeroType = 'none';
  heroUrl: string = '';
  heroPosterUrl: string = '';
  heroLoop: boolean = false;
  content: string = '';
  buttonText: string = '';
  actionUrl: string = '';
  dismissible: boolean = true;
}

export interface HomeLetterAckCommand {
  readonly action: HomeLetterAction;
  readonly requestId: string;
}

export class HomeLetterAckResult {
  id: string = '';
  letterId: string = '';
  viewCount: number = 0;
  lastViewedAt: string = '';
  lastAction: HomeLetterAction = 'cta';
  lastRequestId: string = '';
}

export const HOME_LETTER_LIMIT: number = 3;

export function isHomeLetterId(id: string): boolean {
  return /^[A-Za-z0-9_-]{1,100}$/.test(id);
}

export function homeLetterLinkKind(href: string): HomeLetterLinkKind {
  if (href.length === 0) { return 'none'; }
  if (/[\s\\\u0000-\u001f\u007f]/.test(href)) { return 'invalid'; }
  if (href.startsWith('/')) {
    return /^\/(?:\/|%2f|%5c)/i.test(href) || parseInternalJourneyLink(href).kind === 'invalid' ? 'invalid' : 'internal';
  }
  return /^https?:\/\/[^/?#@]+(?:[/?#]|$)/i.test(href) ? 'external' : 'invalid';
}

export function pendingHomeLetters(items: HomeLetter[], seen: Set<string>): HomeLetter[] {
  const queued: HomeLetter[] = [];
  const queuedIds: Set<string> = new Set(seen);
  const remaining: number = HOME_LETTER_LIMIT - seen.size;
  for (const letter of items) {
    if (queued.length >= remaining) { break; }
    if (letter.triggerMode === 'direct' || queuedIds.has(letter.id)) { continue; }
    queued.push(letter);
    queuedIds.add(letter.id);
  }
  return queued;
}

export function canAcknowledgeHomeLetter(letter: HomeLetter, action: HomeLetterAction): boolean {
  return action === 'cta' || (action === 'dismiss' && letter.dismissible);
}

export function homeLetterAccessibleTitle(title: string, index: number, total: number): string {
  return total > 1 ? `${title}，第 ${index} 封，共 ${total} 封` : title;
}

export function showsHomeLetterAction(letter: HomeLetter): boolean {
  return letter.template !== 'immersive' || !letter.dismissible ||
    letter.buttonText.trim().length > 0 || letter.actionUrl.trim().length > 0;
}

export function hasHomeLetterMessage(letter: HomeLetter): boolean {
  return letter.template !== 'immersive' || !letter.hideTitle || letter.badgeText.trim().length > 0 ||
    letter.subtitle.trim().length > 0 || letter.content.trim().length > 0;
}

export function isPureHomeLetterLottie(letter: HomeLetter): boolean {
  return !hasHomeLetterMessage(letter) && letter.heroType === 'lottie' && letter.heroUrl.trim().length > 0;
}

export function showsHomeLetterHero(letter: HomeLetter, animationFailed: boolean, posterAvailable: boolean): boolean {
  if ((letter.template === 'announcement' && letter.heroType !== 'lottie') || letter.heroType === 'none') { return false; }
  if (letter.heroType === 'image') { return posterAvailable; }
  return letter.heroType === 'video' || !animationFailed || posterAvailable;
}
