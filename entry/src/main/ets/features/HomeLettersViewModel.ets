import { GameRepository } from '../business/GameRepository';
import { canAcknowledgeHomeLetter, HomeLetter, HomeLetterAckCommand, HomeLetterAction,
  pendingHomeLetters } from '../business/HomeLetter';
import { isPlayerSessionFailure, isTransientReadFailure } from '../business/Models';
import { HomeLetterLottieCache } from '../platform/media/HomeLetterLottieCache';
import { createRequestIdentity } from '../platform/network/RequestIdentity';
import { HomeLetterMotion, letterMotionSource } from './HomeLetterMotion';
import { AccountScoped } from './session/AccountScoped';

class PendingHomeLetterAck {
  readonly command: HomeLetterAckCommand;
  sending: boolean = false;

  constructor(action: HomeLetterAction, requestId: string) {
    this.command = { action, requestId };
  }
}

@ObservedV2
export class HomeLettersViewModel implements AccountScoped {
  @Trace owner: string = '';
  @Trace current: HomeLetter | null = null;
  @Trace presentationId: number = 0;
  @Trace queueIndex: number = 0;
  @Trace queueTotal: number = 0;
  @Trace closing: boolean = false;
  @Trace motion: HomeLetterMotion = new HomeLetterMotion();
  @Trace private eligible: boolean = false;
  private covered: boolean = false;
  private readonly cache: HomeLetterLottieCache;
  private queued: HomeLetter[] = [];
  private readonly seen: Set<string> = new Set();
  private readonly receipts: Map<string, PendingHomeLetterAck> = new Map();
  private readonly repository: GameRepository;
  private readonly rejectSession: (error: Object) => void;
  private readonly nextRequestId: () => string;

  constructor(repository: GameRepository, rejectSession: (error: Object) => void,
    nextRequestId: () => string = createRequestIdentity, cache: HomeLetterLottieCache = new HomeLetterLottieCache()) {
    this.repository = repository;
    this.rejectSession = rejectSession;
    this.nextRequestId = nextRequestId;
    this.cache = cache;
  }

  bindOwner(owner: string): void {
    if (owner === this.owner) { return; }
    this.eligible = false;
    this.covered = false;
    this.resetMotion();
    this.cache.clear();
    this.queued = [];
    this.seen.clear();
    this.receipts.clear();
    this.current = null;
    this.closing = false;
    this.queueIndex = 0;
    this.queueTotal = 0;
    this.owner = owner;
  }

  setEligible(eligible: boolean): void {
    if (eligible === this.eligible) { return; }
    this.eligible = eligible;
    if (!eligible) { this.covered = false; this.resetMotion(); this.cache.cancelExcept(); return; }
    this.advance();
  }

  setMediaCovered(presentationId: number, covered: boolean): void {
    if (!this.isCurrent(presentationId) || this.covered === covered) { return; }
    this.covered = covered;
    if (covered) { this.resetMotion(); this.cache.cancelExcept(); return; }
    this.advance();
  }

  acceptHomeEntries(letters: HomeLetter[]): void {
    if (this.owner.length === 0) { return; }
    this.queued = pendingHomeLetters(letters, this.seen);
    this.advance();
    this.receipts.forEach((receipt: PendingHomeLetterAck, id: string) => { void this.send(id, receipt); });
  }

  isCurrent(presentationId: number): boolean {
    return this.eligible && this.owner.length > 0 && this.current !== null && this.presentationId === presentationId &&
      !this.closing;
  }

  acknowledge(presentationId: number, action: HomeLetterAction): boolean {
    const letter: HomeLetter | null = this.current;
    if (!this.isCurrent(presentationId) || letter === null || !canAcknowledgeHomeLetter(letter, action)) {
      return false;
    }
    this.beginClose();
    if (this.repository.acknowledgeHomeLetter !== undefined) {
      const receipt: PendingHomeLetterAck = new PendingHomeLetterAck(action, this.nextRequestId());
      this.receipts.set(letter.id, receipt);
      void this.send(letter.id, receipt);
    }
    return true;
  }

  closeButton(presentationId: number): boolean {
    const letter: HomeLetter | null = this.current;
    if (!this.isCurrent(presentationId) || !letter || this.covered) { return false; }
    if (letter.dismissible) { return this.acknowledge(presentationId, 'dismiss'); }
    if (!this.motion.canSkip(letter)) { return false; }
    // 强制信跳过等待仅结束本次本地展示，不生成 requestId 或服务端回执。
    this.beginClose();
    return true;
  }

  private beginClose(): void {
    this.closing = true;
    this.motion.dispose();
    const next: string = this.nextMotion();
    this.cache.cancelExcept(next === this.motion.source ? '' : next);
  }

  finishPresentation(presentationId: number): void {
    if (this.current === null || presentationId !== this.presentationId) { return; }
    this.current = null;
    this.closing = false;
    this.covered = false;
    this.resetMotion();
    this.advance();
  }

  private resetMotion(): void {
    if (!this.motion.letterId) { return; }
    this.motion.dispose();
    this.motion = new HomeLetterMotion();
  }

  private nextMotion(): string {
    for (const letter of this.queued) {
      const source: string = letterMotionSource(letter);
      if (source) { return source; }
    }
    return '';
  }

  private warmNext(): void {
    const next: string = this.nextMotion();
    this.cache.cancelExcept(this.motion.source, next);
    if (next && next !== this.motion.source) { void this.cache.prepare(next); }
  }

  private advance(): void {
    if (!this.eligible || this.covered || !this.owner || this.closing) { return; }
    const letter: HomeLetter | undefined = this.current ?? this.queued[0];
    if (!letter) { this.resetMotion(); this.cache.clear(); return; }
    const source: string = letterMotionSource(letter);
    if (this.motion.letterId === letter.id && this.motion.source === source) {
      if (this.current) { this.warmNext(); }
      return;
    }
    this.motion.dispose();
    const motion: HomeLetterMotion = new HomeLetterMotion(letter);
    this.motion = motion;
    const resuming: boolean = this.current !== null;
    if (source) { this.cache.cancelExcept(source); }
    motion.prepare(this.cache, resuming, () => {
      if (motion !== this.motion || !this.eligible || this.covered || this.closing) { return; }
      if (!this.current) {
        // 静默期的同一封信可能已被首页轮询刷新，展示最新快照。
        this.current = this.queued[0];
        this.queued = this.queued.slice(1);
        this.seen.add(letter.id);
        this.queueIndex = this.seen.size;
        this.queueTotal = this.queueIndex + this.queued.length;
        this.presentationId++;
      }
      this.warmNext();
    });
    if (resuming && motion.delayed) { this.warmNext(); }
  }

  private async send(id: string, receipt: PendingHomeLetterAck): Promise<void> {
    if (receipt.sending || this.repository.acknowledgeHomeLetter === undefined) { return; }
    receipt.sending = true;
    try {
      await this.repository.acknowledgeHomeLetter(id, receipt.command);
      if (this.receipts.get(id) === receipt) { this.receipts.delete(id); }
    } catch (error) {
      if (this.receipts.get(id) !== receipt) { return; }
      if (!isTransientReadFailure(error as Object)) {
        this.receipts.delete(id);
        if (isPlayerSessionFailure(error as Object)) { this.rejectSession(error as Object); }
      }
    } finally {
      receipt.sending = false;
    }
  }
}
