import { describe, expect, it } from '@ohos/hypium';
import { NarrativeLetter, NarrativeLetterVariant, NarrativeParagraph } from '../main/ets/business/NarrativeModels';
import { LetterAudioChannel, LetterMusicState } from '../main/ets/platform/media/LetterAudioPlayer';
import { LetterSegment } from '../main/ets/features/narrative/NarrativeLetterPagination';
import { NarrativeLetterClock, NarrativeLetterController } from '../main/ets/features/narrative/letter/NarrativeLetterController';

class LetterTimer {
  readonly id: number;
  readonly callback: () => void;
  due: number;
  readonly interval: number;

  constructor(id: number, callback: () => void, due: number, interval: number) {
    this.id = id;
    this.callback = callback;
    this.due = due;
    this.interval = interval;
  }
}

class ManualLetterClock implements NarrativeLetterClock {
  private time: number = 0;
  private nextId: number = 0;
  private readonly timers: Map<number, LetterTimer> = new Map();

  get pending(): number { return this.timers.size; }

  timeout(callback: () => void, delay: number): number { return this.add(callback, delay, 0); }
  interval(callback: () => void, delay: number): number { return this.add(callback, delay, delay); }
  clearTimeout(timer: number): void { this.timers.delete(timer); }
  clearInterval(timer: number): void { this.timers.delete(timer); }

  private add(callback: () => void, delay: number, interval: number): number {
    const id: number = ++this.nextId;
    this.timers.set(id, new LetterTimer(id, callback, this.time + delay, interval));
    return id;
  }

  advance(ms: number): void {
    const until: number = this.time + ms;
    let next: LetterTimer | undefined = this.nextDue(until);
    while (next !== undefined) {
      this.time = next.due;
      if (next.interval === 0) { this.timers.delete(next.id); }
      else { next.due += next.interval; }
      next.callback();
      next = this.nextDue(until);
    }
    this.time = until;
  }

  private nextDue(until: number): LetterTimer | undefined {
    let next: LetterTimer | undefined;
    for (const timer of this.timers.values()) {
      if (timer.due <= until && (next === undefined || timer.due < next.due)) { next = timer; }
    }
    return next;
  }
}

class RecordingLetterAudio implements LetterAudioChannel {
  changed: (state: LetterMusicState) => void = () => {};
  readonly opened: string[] = [];
  readonly foregroundChanges: boolean[] = [];
  readonly voiceSources: string[] = [];
  voiceCompleted?: () => void;
  closeCount: number = 0;
  private state: LetterMusicState = 'idle';

  open(owner: string, musicUrl: string, _foreground: boolean): void {
    this.opened.push(owner + ':' + musicUrl);
    this.publish(musicUrl.length === 0 ? 'idle' : 'playing');
  }

  setForeground(foreground: boolean): void { this.foregroundChanges.push(foreground); }
  toggleMusic(): void { this.publish(this.state === 'playing' ? 'paused' : 'playing'); }

  playVoice(source: string, completed: () => void): void {
    this.voiceSources.push(source);
    this.voiceCompleted = completed;
  }

  close(): void {
    this.closeCount++;
    this.voiceCompleted = undefined;
    this.publish('idle');
  }

  private publish(state: LetterMusicState): void {
    this.state = state;
    this.changed(state);
  }
}

class LetterHarness {
  readonly clock: ManualLetterClock = new ManualLetterClock();
  readonly audio: RecordingLetterAudio = new RecordingLetterAudio();
  readonly controller: NarrativeLetterController;
  readonly letter: NarrativeLetter = new NarrativeLetter();

  constructor(text: string, reducedMotion: boolean = false) {
    this.controller = new NarrativeLetterController(this.clock, (changed: (state: LetterMusicState) => void) => {
      this.audio.changed = changed;
      return this.audio;
    });
    const paragraph: NarrativeParagraph = new NarrativeParagraph();
    paragraph.content = text;
    paragraph.delayMs = 25;
    this.letter.paragraphs = [paragraph];
    this.letter.typingSpeedMs = 10;
    this.controller.appear(this.letter, 'owner', true, reducedMotion);
  }

  measure(limit: number = 10): void {
    this.controller.resizeBody(40, 40);
    this.controller.paginate(limit, 0, (segment: LetterSegment) => segment.end - segment.start);
  }
}

export default function narrativeLetterControllerTests(): void {
  describe('NarrativeLetterController', () => {
    it('clearsAPartlyTurnedLiteraryLetterBeforeOpeningTheNextStyle', 0, () => {
      const harness: LetterHarness = new LetterHarness('见字如面');
      const variants: NarrativeLetterVariant[] = ['celadon', 'nocturne', 'postmark'];
      for (const variant of variants) {
        harness.letter.variant = variant;
        harness.controller.reset(harness.letter, 'owner', true, false);
        expect(harness.clock.pending).assertEqual(0);
        expect(harness.controller.opened).assertFalse();
        expect(harness.controller.previousPage).assertEqual(-1);
        harness.controller.open();
        harness.measure(2);
        harness.controller.skipTyping();
        expect(harness.controller.pageIndex).assertEqual(0);
        harness.controller.manualTurn(1);
        expect(harness.controller.previousPage).assertEqual(0);
        expect(harness.controller.visibleText(harness.controller.pages[1][0])).assertEqual('如面');
      }
      harness.controller.close();
      expect(harness.clock.pending).assertEqual(0);
    });

    it('opensClosesAndResetsTheEnvelopeAndMusic', 0, () => {
      const h: LetterHarness = new LetterHarness('信件');
      h.letter.mainAudioUrl = '/music.mp3';
      h.controller.setForeground(false);
      h.controller.open();
      expect(h.controller.opened).assertFalse();
      h.controller.setForeground(true);
      h.controller.open();
      h.controller.open();
      expect(h.controller.opened).assertTrue();
      expect(h.audio.opened.join(',')).assertEqual('owner:/music.mp3');
      expect(h.controller.musicState).assertEqual('playing');
      h.controller.toggleMusic();
      expect(h.controller.musicState).assertEqual('paused');
      h.controller.close();
      expect(h.controller.opened).assertFalse();
      expect(h.controller.musicState).assertEqual('idle');
      expect(h.clock.pending).assertEqual(0);
      h.controller.reset(h.letter, '', true, false);
      h.controller.open();
      expect(h.controller.opened).assertFalse();
    });

    it('typesByCodePointAfterTheDelayAndSkipsToFullText', 0, () => {
      const h: LetterHarness = new LetterHarness('🌟信');
      h.controller.open();
      h.measure();
      const segment: LetterSegment = h.controller.pages[0][0];
      h.clock.advance(24);
      expect(h.controller.paragraphIndex).assertEqual(-1);
      h.clock.advance(1);
      expect(h.controller.showCursor(segment)).assertTrue();
      expect(h.controller.visibleText(segment)).assertEqual('');
      h.clock.advance(10);
      expect(h.controller.visibleCharacters).assertEqual(1);
      expect(h.controller.visibleText(segment)).assertEqual('🌟');
      h.controller.skipTyping();
      expect(h.controller.finished).assertTrue();
      expect(h.controller.showCursor(segment)).assertFalse();
      expect(h.controller.visibleText(segment)).assertEqual('🌟信');
      expect(h.clock.pending).assertEqual(0);
    });

    it('turnsBothDirectionsAndHonorsPageAndMotionBoundaries', 0, () => {
      const h: LetterHarness = new LetterHarness('甲乙丙丁');
      h.controller.open();
      h.measure(2);
      h.controller.manualTurn(1);
      expect(h.controller.pageIndex).assertEqual(0);
      h.controller.skipTyping();
      h.controller.manualTurn(-1);
      expect(h.controller.pageIndex).assertEqual(0);
      h.controller.manualTurn(1);
      h.controller.markTurnStarted();
      expect(h.controller.previousPage).assertEqual(0);
      expect(h.controller.turnDirection).assertEqual(1);
      expect(h.controller.turnMotion).assertTrue();
      h.clock.advance(919);
      expect(h.controller.canTurn()).assertFalse();
      h.clock.advance(1);
      h.controller.manualTurn(1);
      expect(h.controller.pageIndex).assertEqual(1);
      h.controller.manualTurn(-1);
      expect(h.controller.previousPage).assertEqual(1);
      expect(h.controller.turnDirection).assertEqual(-1);
      h.clock.advance(920);
      expect(h.controller.pageIndex).assertEqual(0);
      expect(h.controller.previousPage).assertEqual(-1);
      expect(h.controller.turnMotion).assertFalse();
    });

    it('holdsAutomaticTypingAcrossThePageTurn', 0, () => {
      const h: LetterHarness = new LetterHarness('甲乙丙丁');
      h.controller.open();
      h.measure(2);
      h.clock.advance(45);
      expect(h.controller.pageIndex).assertEqual(1);
      expect(h.controller.previousPage).assertEqual(0);
      expect(h.controller.visibleCharacters).assertEqual(2);
      h.clock.advance(920);
      expect(h.controller.previousPage).assertEqual(-1);
      expect(h.controller.visibleCharacters).assertEqual(2);
      h.clock.advance(30);
      expect(h.controller.finished).assertTrue();
      expect(h.clock.pending).assertEqual(0);
    });

    it('showsFullTextAndTurnsDirectlyUnderReducedMotion', 0, () => {
      const h: LetterHarness = new LetterHarness('甲乙丙丁', true);
      h.controller.open();
      h.measure(2);
      expect(h.controller.finished).assertTrue();
      expect(h.controller.visibleText(h.controller.pages[0][0])).assertEqual('甲乙');
      h.controller.manualTurn(1);
      expect(h.controller.pageIndex).assertEqual(1);
      expect(h.controller.previousPage).assertEqual(-1);
      expect(h.clock.pending).assertEqual(0);
      h.controller.setReducedMotion(false);
      h.controller.manualTurn(-1);
      expect(h.clock.pending).assertEqual(1);
      h.controller.setReducedMotion(true);
      expect(h.controller.pageIndex).assertEqual(0);
      expect(h.controller.previousPage).assertEqual(-1);
      expect(h.clock.pending).assertEqual(0);
    });

    it('showsVoiceStatusFromTheParagraphDelayUntilItsCompletion', 0, () => {
      const h: LetterHarness = new LetterHarness('信');
      h.letter.paragraphs[0].audioUrl = '/voice.mp3';
      h.controller.open();
      h.measure();
      h.clock.advance(24);
      expect(h.controller.voicePlaying).assertFalse();
      h.clock.advance(1);
      expect(h.controller.voicePlaying).assertTrue();
      h.clock.advance(30);
      expect(h.controller.finished).assertFalse();
      h.audio.voiceCompleted?.();
      expect(h.controller.voicePlaying).assertFalse();
      h.clock.advance(0);
      expect(h.controller.finished).assertTrue();
    });

    it('clearsVoiceOnCloseAndIgnoresTheClosedReadingsCompletion', 0, () => {
      const h: LetterHarness = new LetterHarness('信');
      h.letter.paragraphs[0].audioUrl = '/voice.mp3';
      h.controller.open();
      h.measure();
      h.clock.advance(25);
      const previousVoice: (() => void) | undefined = h.audio.voiceCompleted;
      h.controller.skipTyping();
      expect(h.controller.voicePlaying).assertTrue();
      h.controller.close();
      expect(h.controller.voicePlaying).assertFalse();
      h.controller.open();
      h.measure();
      h.clock.advance(25);
      previousVoice?.();
      expect(h.controller.voicePlaying).assertTrue();
      h.audio.voiceCompleted?.();
      expect(h.controller.voicePlaying).assertFalse();
    });

    it('keepsCueAndBackgroundLifetimesBoundToTheCurrentAppearance', 0, () => {
      const h: LetterHarness = new LetterHarness('甲乙丙丁');
      h.letter.paragraphs[0].audioUrl = '/voice.mp3';
      h.letter.backgroundImages = ['/one.png', '/two.png'];
      h.controller.open();
      h.measure(2);
      h.clock.advance(45);
      expect(h.audio.voiceSources.join(',')).assertEqual('/voice.mp3');
      expect(h.clock.pending).assertEqual(3);
      const abandonedVoice: (() => void) | undefined = h.audio.voiceCompleted;
      h.controller.setForeground(false);
      expect(h.clock.pending).assertEqual(0);
      h.clock.advance(5000);
      expect(h.controller.backgroundIndex).assertEqual(0);
      h.controller.setForeground(true);
      h.clock.advance(5000);
      expect(h.controller.backgroundIndex).assertEqual(1);
      expect(h.controller.finished).assertFalse();
      h.controller.reset(h.letter, 'second', true, false);
      expect(h.controller.voicePlaying).assertFalse();
      expect(h.clock.pending).assertEqual(0);
      h.controller.open();
      h.measure(2);
      h.clock.advance(45);
      const currentVoice: (() => void) | undefined = h.audio.voiceCompleted;
      abandonedVoice?.();
      expect(h.controller.voicePlaying).assertTrue();
      expect(h.clock.pending).assertEqual(3);
      const closes: number = h.audio.closeCount;
      h.controller.disappear();
      currentVoice?.();
      expect(h.controller.voicePlaying).assertFalse();
      h.clock.advance(10000);
      expect(h.clock.pending).assertEqual(0);
      expect(h.audio.closeCount).assertEqual(closes + 1);
      expect(h.controller.previousPage).assertEqual(-1);
    });
  });
}
