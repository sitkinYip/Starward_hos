import { NarrativeLetter, NarrativeParagraph } from '../../../business/NarrativeModels';
import { LetterAudioChannel, LetterAudioPlayer, LetterMusicState } from '../../../platform/media/LetterAudioPlayer';
import { LetterSegment, letterPageForCursor, paginateLetterRuns } from '../NarrativeLetterPagination';
import { TURN_MS } from './NarrativeLetterPalette';

export function splitCodePoints(text: string): string[] {
  const characters: string[] = [];
  let index: number = 0;
  // ArkJS 的 Array.from(string) 会拆开 UTF-16 代理对。
  while (index < text.length) {
    const code: number = text.codePointAt(index) ?? 0;
    const width: number = code > 0xFFFF ? 2 : 1;
    characters.push(text.slice(index, index + width));
    index += width;
  }
  return characters;
}

export interface NarrativeLetterClock {
  timeout(callback: () => void, delay: number): number;
  interval(callback: () => void, delay: number): number;
  clearTimeout(timer: number): void;
  clearInterval(timer: number): void;
}

class SystemLetterClock implements NarrativeLetterClock {
  timeout(callback: () => void, delay: number): number { return setTimeout(callback, delay); }
  interval(callback: () => void, delay: number): number { return setInterval(callback, delay); }
  clearTimeout(timer: number): void { clearTimeout(timer); }
  clearInterval(timer: number): void { clearInterval(timer); }
}

export type CreateNarrativeLetterAudio = (changed: (state: LetterMusicState) => void) => LetterAudioChannel;

@ObservedV2
export class NarrativeLetterController {
  @Trace opened: boolean = false;
  @Trace finished: boolean = false;
  @Trace pageIndex: number = 0;
  @Trace previousPage: number = -1;
  @Trace turnDirection: number = 1;
  @Trace turnMotion: boolean = false;
  @Trace paragraphIndex: number = -1;
  @Trace visibleCharacters: number = 0;
  @Trace caretVisible: boolean = true;
  @Trace backgroundIndex: number = 0;
  @Trace musicState: LetterMusicState = 'idle';
  @Trace bodyWidth: number = 0;
  @Trace bodyHeight: number = 0;
  @Trace pages: LetterSegment[][] = [];
  private owner: string = '';
  private letter: NarrativeLetter = new NarrativeLetter();
  private mounted: boolean = false;
  private foreground: boolean = false;
  private reducedMotion: boolean = true;
  private readingGeneration: number = 0;
  private characterRuns: string[][] = [];
  private typingTimer: number = -1;
  private turningTimer: number = -1;
  private backgroundTimer: number = -1;
  private caretTimer: number = -1;
  private voicePending: boolean = false;
  private readonly clock: NarrativeLetterClock;
  private readonly audio: LetterAudioChannel;

  constructor(clock: NarrativeLetterClock = new SystemLetterClock(),
    createAudio: CreateNarrativeLetterAudio = (changed: (state: LetterMusicState) => void) => new LetterAudioPlayer(changed)) {
    this.clock = clock;
    this.audio = createAudio((state: LetterMusicState) => { this.musicState = state; });
  }

  appear(letter: NarrativeLetter, owner: string, foreground: boolean, reducedMotion: boolean): void {
    this.configure(letter, owner, foreground, reducedMotion);
    this.mounted = true;
    this.prepareLetter();
  }

  reset(letter: NarrativeLetter, owner: string, foreground: boolean, reducedMotion: boolean): void {
    this.configure(letter, owner, foreground, reducedMotion);
    this.close();
  }

  private configure(letter: NarrativeLetter, owner: string, foreground: boolean, reducedMotion: boolean): void {
    this.letter = letter;
    this.owner = owner;
    this.foreground = foreground;
    this.reducedMotion = reducedMotion;
  }

  disappear(): void {
    this.mounted = false;
    this.readingGeneration++;
    this.stopTimers();
    this.audio.close();
    this.voicePending = false;
  }

  setForeground(foreground: boolean): void {
    this.foreground = foreground;
    this.audio.setForeground(foreground);
    if (foreground) {
      this.scheduleTyping();
      this.scheduleBackground();
    } else {
      this.stopTimers();
    }
    this.syncCaret();
  }

  setReducedMotion(reducedMotion: boolean): void {
    this.reducedMotion = reducedMotion;
    if (reducedMotion) {
      this.stopTurn();
      if (this.opened) { this.skipTyping(); }
    }
    this.syncCaret();
  }

  private stopTurn(): void {
    this.clock.clearTimeout(this.turningTimer);
    this.turningTimer = -1;
    this.previousPage = -1;
    this.turnMotion = false;
  }

  private stopTimers(): void {
    this.clock.clearTimeout(this.typingTimer);
    this.clock.clearInterval(this.backgroundTimer);
    this.clock.clearInterval(this.caretTimer);
    this.typingTimer = -1;
    this.backgroundTimer = -1;
    this.caretTimer = -1;
    this.stopTurn();
  }

  private prepareLetter(): void {
    this.characterRuns = this.letter.paragraphs.map((paragraph: NarrativeParagraph) =>
      splitCodePoints(paragraph.content));
    this.pages = [this.characterRuns.map((characters: string[], index: number) =>
      new LetterSegment(index, 0, characters.length))];
  }

  open(): void {
    if (!this.mounted || !this.foreground || this.owner.length === 0 || this.opened) { return; }
    this.opened = true;
    this.audio.open(this.owner, this.letter.mainAudioUrl, this.foreground);
    this.scheduleBackground();
    if (this.reducedMotion) { this.skipTyping(); }
    else { this.syncCaret(); }
  }

  close(): void {
    this.opened = false;
    this.readingGeneration++;
    this.stopTimers();
    this.audio.close();
    this.voicePending = false;
    this.pageIndex = 0;
    this.paragraphIndex = -1;
    this.visibleCharacters = 0;
    this.backgroundIndex = 0;
    this.finished = false;
    this.bodyWidth = 0;
    this.bodyHeight = 0;
    this.syncCaret();
    this.prepareLetter();
  }

  toggleMusic(): void { this.audio.toggleMusic(); }

  private scheduleBackground(): void {
    if (!this.mounted || !this.opened || !this.foreground || this.letter.backgroundImages.length < 2 ||
      this.backgroundTimer !== -1) { return; }
    this.backgroundTimer = this.clock.interval(() => {
      if (this.mounted && this.opened && this.foreground && this.letter.backgroundImages.length > 1) {
        this.backgroundIndex = (this.backgroundIndex + 1) % this.letter.backgroundImages.length;
      }
    }, 5000);
  }

  private syncCaret(): void {
    if (!this.mounted || !this.opened || this.finished || !this.foreground || this.reducedMotion) {
      this.clock.clearInterval(this.caretTimer);
      this.caretTimer = -1;
      this.caretVisible = true;
    } else if (this.caretTimer === -1) {
      // 闪烁时保留插入光标占位。
      this.caretTimer = this.clock.interval(() => { this.caretVisible = !this.caretVisible; }, 450);
    }
  }

  private scheduleTyping(): void {
    if (!this.mounted || !this.opened || this.bodyWidth <= 0 || this.bodyHeight <= 0 || !this.foreground ||
      this.finished || this.previousPage >= 0 || this.typingTimer !== -1) { return; }
    const currentChars: string[] | undefined = this.characterRuns[this.paragraphIndex];
    const typing: boolean = currentChars !== undefined && this.visibleCharacters < currentChars.length;
    if (!typing && this.voicePending) { return; }
    const nextParagraph: NarrativeParagraph | undefined = this.letter.paragraphs[this.paragraphIndex + 1];
    const duration: number = typing ? this.letter.typingSpeedMs : (nextParagraph?.delayMs ?? 0);
    this.typingTimer = this.clock.timeout(() => {
      this.typingTimer = -1;
      if (!this.mounted || !this.opened || !this.foreground || this.finished || this.previousPage >= 0) { return; }
      if (typing) {
        this.visibleCharacters++;
      } else if (nextParagraph !== undefined) {
        this.paragraphIndex++;
        this.visibleCharacters = 0;
        this.startVoice(nextParagraph.audioUrl);
      } else {
        this.finished = true;
        this.syncCaret();
      }
      if (!this.finished) {
        const active: number = this.activePage();
        if (active > this.pageIndex) { this.turn(active); }
        this.scheduleTyping();
      }
    }, duration);
  }

  private startVoice(source: string): void {
    if (source.length === 0) { return; }
    const generation: number = this.readingGeneration;
    this.voicePending = true;
    this.audio.playVoice(source, () => {
      if (this.readingGeneration !== generation) { return; }
      this.voicePending = false;
      this.scheduleTyping();
    });
  }

  skipTyping(): void {
    this.clock.clearTimeout(this.typingTimer);
    this.typingTimer = -1;
    this.finished = true;
    this.syncCaret();
  }

  private activePage(): number {
    return letterPageForCursor(this.pages, this.paragraphIndex, this.visibleCharacters);
  }

  canTurn(): boolean {
    return this.mounted && this.opened && this.finished && this.pages.length > 1 &&
      this.previousPage < 0 && this.foreground;
  }

  manualTurn(direction: number): void {
    if (this.canTurn()) { this.turn(this.pageIndex + direction); }
  }

  markTurnStarted(): void {
    if (this.previousPage >= 0 && !this.reducedMotion) { this.turnMotion = true; }
  }

  private turn(index: number): void {
    if (index < 0 || index >= this.pages.length || index === this.pageIndex) { return; }
    const from: number = this.pageIndex;
    this.pageIndex = index;
    if (this.reducedMotion) { return; }
    this.turnDirection = index > from ? 1 : -1;
    this.previousPage = from;
    this.turnMotion = false;
    this.turningTimer = this.clock.timeout(() => {
      this.turningTimer = -1;
      this.previousPage = -1;
      this.turnMotion = false;
      this.scheduleTyping();
    }, TURN_MS);
  }

  resizeBody(width: number, height: number): boolean {
    if (width <= 0 || height <= 0 || !Number.isFinite(width) || !Number.isFinite(height) ||
      (Math.abs(this.bodyWidth - width) < 0.5 && Math.abs(this.bodyHeight - height) < 0.5)) { return false; }
    this.bodyWidth = width;
    this.bodyHeight = height;
    return true;
  }

  paginate(limit: number, gap: number, measure: (segment: LetterSegment) => number): void {
    const pages: LetterSegment[][] = paginateLetterRuns(this.characterRuns, limit, gap, measure);
    this.pages = pages;
    this.pageIndex = this.finished ? Math.min(this.pageIndex, pages.length - 1) : Math.max(0, this.activePage());
    this.scheduleTyping();
  }

  segmentText(segment: LetterSegment): string {
    return this.characterRuns[segment.paragraph].slice(segment.start, segment.end).join('');
  }

  visibleText(segment: LetterSegment): string {
    const characters: string[] = this.characterRuns[segment.paragraph] ?? [];
    const end: number = this.finished || segment.paragraph < this.paragraphIndex ? segment.end :
      segment.paragraph === this.paragraphIndex ? Math.min(segment.end, this.visibleCharacters) : segment.start;
    return characters.slice(segment.start, Math.max(segment.start, end)).join('');
  }

  showCursor(segment: LetterSegment): boolean {
    return !this.finished && segment.paragraph === this.paragraphIndex &&
      this.visibleCharacters >= segment.start && this.visibleCharacters <= segment.end;
  }
}
