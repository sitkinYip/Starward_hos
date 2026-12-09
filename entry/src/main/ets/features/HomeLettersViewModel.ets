import { GameRepository } from '../business/GameRepository';
import { canAcknowledgeHomeLetter, HomeLetter, HomeLetterAckCommand, HomeLetterAction,
  pendingHomeLetters } from '../business/HomeLetter';
import { isPlayerSessionFailure, isTransientReadFailure } from '../business/Models';
import { createRequestIdentity } from '../platform/network/RequestIdentity';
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
  @Trace private eligible: boolean = false;
  private queued: HomeLetter[] = [];
  private readonly seen: Set<string> = new Set();
  private readonly receipts: Map<string, PendingHomeLetterAck> = new Map();
  private readonly repository: GameRepository;
  private readonly rejectSession: (error: Object) => void;
  private readonly nextRequestId: () => string;

  constructor(repository: GameRepository, rejectSession: (error: Object) => void,
    nextRequestId: () => string = createRequestIdentity) {
    this.repository = repository;
    this.rejectSession = rejectSession;
    this.nextRequestId = nextRequestId;
  }

  bindOwner(owner: string): void {
    if (owner === this.owner) { return; }
    this.eligible = false;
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
    this.eligible = eligible;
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
    this.closing = true;
    if (this.repository.acknowledgeHomeLetter !== undefined) {
      const receipt: PendingHomeLetterAck = new PendingHomeLetterAck(action, this.nextRequestId());
      this.receipts.set(letter.id, receipt);
      void this.send(letter.id, receipt);
    }
    return true;
  }

  finishPresentation(presentationId: number): void {
    if (this.current === null || presentationId !== this.presentationId) { return; }
    this.current = null;
    this.closing = false;
    this.advance();
  }

  private advance(): void {
    if (!this.eligible || this.owner.length === 0 || this.current !== null || this.queued.length === 0) { return; }
    const letter: HomeLetter = this.queued[0];
    this.queued = this.queued.slice(1);
    this.seen.add(letter.id);
    this.queueIndex = this.seen.size;
    this.queueTotal = this.queueIndex + this.queued.length;
    this.presentationId++;
    this.current = letter;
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
