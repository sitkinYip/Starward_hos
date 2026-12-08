import { GAMEPLAY_TITLE_CLEARANCE, GAMEPLAY_TITLE_MIN_TOP } from '../GameplayChrome';
import { GameplayPageInputs } from './GameplayPageInputs';

export function safeBottom(inputs: GameplayPageInputs): number {
  return inputs.keyboardVisible ? 0 : Math.max(0, inputs.bottomClearance - 24);
}

export function foregroundTopInset(inputs: GameplayPageInputs): number {
  return Math.max(0, inputs.statusInset - inputs.viewportTop);
}

export function titleTopInset(inputs: GameplayPageInputs): number {
  return Math.max(0, Math.max(GAMEPLAY_TITLE_MIN_TOP, inputs.statusInset) - inputs.viewportTop);
}

export function readingTopInset(inputs: GameplayPageInputs, titlePresent: boolean): number {
  return titleTopInset(inputs) + (titlePresent ? GAMEPLAY_TITLE_CLEARANCE : 0);
}

export function readingGutter(viewportWidth: number, safeInset: number): number {
  return Math.max(viewportWidth <= 620 ? 14 : 20, safeInset);
}

export function readingSidePadding(inputs: GameplayPageInputs): Padding {
  return { left: readingGutter(inputs.viewportWidth, inputs.leftInset),
    right: readingGutter(inputs.viewportWidth, inputs.rightInset) };
}

export function composerInset(inputs: GameplayPageInputs): number {
  return inputs.keyboardVisible ? 8 : Math.max(18, safeBottom(inputs));
}

export function dockBottomMargin(inputs: GameplayPageInputs, verticalPadding: number): number {
  return Math.max(0, composerInset(inputs) - verticalPadding);
}

export function composerClearance(inputs: GameplayPageInputs, visible: boolean, height: number,
  verticalPadding: number): number {
  if (!visible) { return safeBottom(inputs) + 12; }
  return dockBottomMargin(inputs, verticalPadding) + height + 10;
}

export function destinationBottomInset(bgmInset: number): number { return 14 + bgmInset; }

export function attentionInset(bgmInset: number): number { return Math.max(18, bgmInset + 8); }

export interface GameplayFloatingClearance {
  destination: boolean;
  destinationHeight: number;
  attention: boolean;
  attentionReserved: boolean;
  attentionHeight: number;
}

export function bgmLayoutBottomInset(bgmInset: number, floating: GameplayFloatingClearance): number {
  if (floating.destination) { return destinationBottomInset(bgmInset) + floating.destinationHeight + 10; }
  if (floating.attention) { return attentionInset(bgmInset) + floating.attentionHeight + 10; }
  return bgmInset;
}

export function scrollBottomClearance(bgmInset: number, floatingControl: number,
  floating: GameplayFloatingClearance): number {
  const baseline: number = bgmInset + floatingControl + 12;
  if (floating.destination) { return baseline + floating.destinationHeight + 14; }
  if (floating.attention || floating.attentionReserved) {
    return baseline + attentionInset(bgmInset) + floating.attentionHeight - bgmInset;
  }
  return baseline;
}

export function clueDialogWidth(inputs: GameplayPageInputs): number {
  return Math.min(680, inputs.viewportWidth - inputs.leftInset - inputs.rightInset - 40);
}

export function clueDialogHeight(inputs: GameplayPageInputs): number {
  return inputs.viewportHeight - foregroundTopInset(inputs) - Math.max(24, inputs.bottomClearance) - 24;
}

export interface GameplayScrollPort {
  offset: () => number;
  scrollTo: (offset: number, animated: boolean) => void;
}

interface GameplayFeedbackPosition {
  revision: number;
  owner: string;
  contentTop: number;
  height: number;
}

export interface GameplayFeedbackState {
  levelId: string;
  revision: number;
  owner: string;
  danger: boolean;
  visible: boolean;
  canScroll: boolean;
  viewportTop: number;
  viewportBottom: number;
  reducedMotion: boolean;
}

@ObservedV2
export class GameplayScrollCoordinator {
  @Trace titleHidden: boolean = false;
  @Trace questionContentWidth: number = 0;
  @Trace composerRevealOwner: string = '';
  @Trace private swiperSettledOwner: string = '';
  @Trace private positionPending: boolean = false;
  private positionOwner: string = '';
  private positionTimer: number = -1;
  private lastScrollOffset: number = 0;
  private scrollMomentum: number = 0;
  private consumedFeedbackRevision: number = 0;
  private feedbackPosition: GameplayFeedbackPosition | null = null;
  private nativeScroller: Scroller | undefined = undefined;
  private readonly port: GameplayScrollPort;

  constructor(port?: GameplayScrollPort) {
    this.port = port ?? {
      offset: () => this.scroller.currentOffset()?.yOffset ?? 0,
      scrollTo: (offset: number, animated: boolean) => {
        this.scroller.scrollTo({ xOffset: 0, yOffset: offset, animation: animated });
      }
    };
  }

  get scroller(): Scroller {
    if (this.nativeScroller === undefined) { this.nativeScroller = new Scroller(); }
    return this.nativeScroller;
  }

  private scrollOffset(): number {
    const offset: number = this.port.offset();
    return Number.isFinite(offset) ? Math.max(0, offset) : 0;
  }

  syncTitle(focused: boolean, keyboardVisible: boolean): void {
    const offset: number = this.scrollOffset();
    const delta: number = offset - this.lastScrollOffset;
    this.lastScrollOffset = offset;
    if (offset <= 16 || focused || keyboardVisible || this.positionPending) {
      this.revealTitle();
      return;
    }
    if (Math.abs(delta) < 0.05) { return; }
    this.scrollMomentum = Math.sign(delta) === Math.sign(this.scrollMomentum) ? this.scrollMomentum + delta : delta;
    if (this.scrollMomentum <= -6) {
      this.revealTitle();
    } else if (offset >= 56 && this.scrollMomentum >= 10) {
      this.titleHidden = true;
      this.scrollMomentum = 0;
    }
  }

  revealTitle(): void {
    this.titleHidden = false;
    this.scrollMomentum = 0;
  }

  trackQuestionPosition(owner: string): boolean {
    if (owner === this.positionOwner) { return false; }
    this.composerRevealOwner = this.positionOwner.length > 0 ? owner : '';
    this.positionOwner = owner;
    this.swiperSettledOwner = '';
    this.positionPending = owner.length > 0;
    this.revealTitle();
    return true;
  }

  questionSwiperSettled(id: string, readableId: string, owner: string): void {
    if (id === readableId) { this.swiperSettledOwner = owner; }
  }

  questionPositionReady(owner: string, hasSwiper: boolean, viewportHeight: number, interactionReady: boolean): boolean {
    return this.positionPending && viewportHeight > 0 && interactionReady &&
      (!hasSwiper || this.swiperSettledOwner === owner);
  }

  scheduleQuestionPosition(ready: () => boolean, currentOwner: () => string): void {
    if (this.positionTimer !== -1 || !ready()) { return; }
    this.positionTimer = setTimeout(() => {
      this.positionTimer = -1;
      if (!ready() || this.positionOwner !== currentOwner()) { return; }
      this.positionPending = false;
      this.lastScrollOffset = 0;
      if (this.scrollOffset() > 0) { this.port.scrollTo(0, false); }
    }, 0);
  }

  startFeedback(revision: number): void { this.consumedFeedbackRevision = revision; }

  measureNewFeedback(levelId: string, revision: number, area: Area, state: GameplayFeedbackState): void {
    if (levelId !== state.levelId || revision !== state.revision ||
      revision <= this.consumedFeedbackRevision || !state.danger) { return; }
    const top: number = Number(area.globalPosition.y);
    const height: number = Number(area.height);
    if (!Number.isFinite(top) || !Number.isFinite(height) || height <= 0) { return; }
    this.feedbackPosition = { revision, owner: state.owner, contentTop: top + this.scrollOffset(), height };
    this.revealNewFeedback(state);
  }

  revealNewFeedback(state: GameplayFeedbackState): void {
    const feedback: GameplayFeedbackPosition | null = this.feedbackPosition;
    if (feedback === null) { return; }
    if (feedback.owner.length === 0 || feedback.owner !== state.owner ||
      feedback.revision !== state.revision || !state.visible || !state.danger) {
      this.feedbackPosition = null;
      return;
    }
    if (!state.canScroll || state.viewportBottom <= state.viewportTop) { return; }
    const top: number = feedback.contentTop - this.scrollOffset();
    const bottom: number = top + feedback.height;
    this.consumedFeedbackRevision = feedback.revision;
    this.feedbackPosition = null;
    if (top >= state.viewportTop && bottom <= state.viewportBottom) { return; }
    const alignment: number = top < state.viewportTop || feedback.height > state.viewportBottom - state.viewportTop ?
      state.viewportTop : state.viewportBottom - feedback.height;
    this.port.scrollTo(Math.max(0, feedback.contentTop - alignment), !state.reducedMotion);
  }

  resetForDisappear(): void {
    clearTimeout(this.positionTimer);
    this.positionTimer = -1;
    this.positionPending = false;
    this.swiperSettledOwner = '';
    this.feedbackPosition = null;
  }
}
