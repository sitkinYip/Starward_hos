import { GameRepository } from '../business/GameRepository';
import { ReadCancellation } from '../business/ReadCancellation';
import { canAcknowledgeHomeLetter, HomeLetter, HomeLetterAckCommand, HomeLetterAction,
  pendingHomeLetters } from '../business/HomeLetter';
import { GameFailure, isPlayerSessionFailure, isTransientReadFailure } from '../business/Models';
import { HomeLetterLottieCache } from '../platform/media/HomeLetterLottieCache';
import { createRequestIdentity } from '../platform/network/RequestIdentity';
import { HomeLetterMotion, letterMotionSource } from './HomeLetterMotion';
import { AccountScoped } from './session/AccountScoped';

interface DirectLetter {
  letter: HomeLetter;
  assignment: string;
  wear?: boolean;
}

export type LetterDelivery = 'direct' | 'global' | 'lobby' | 'none';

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
  private direct: DirectLetter[] = [];
  private directSeen: Set<string> = new Set();
  private directRead?: ReadCancellation;
  private globalRead?: ReadCancellation;
  private pollTimer: number = -1;
  private polling: boolean = false;
  private lobby: boolean = true;
  @Trace private directCurrent: boolean = false;
  private followUp: string = '';
  private pendingAssignment: string = '';
  onPresentationSettled: (assignmentId: string) => void = () => {};
  onImmersiveVisible: (id: string) => void = () => {};
  private visibleCover: number = -1;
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
    this.cancelDirect();
    this.setGlobalPolling(false);
    this.direct = [];
    this.directSeen.clear();
    this.directCurrent = false;
    this.followUp = '';
    this.pendingAssignment = '';
    this.seen.clear();
    this.receipts.clear();
    this.current = null;
    this.closing = false;
    this.queueIndex = 0;
    this.queueTotal = 0;
    this.owner = owner;
  }

  setEligible(eligible: boolean, lobby: boolean = true): void {
    if (eligible === this.eligible && this.lobby === lobby) { return; }
    this.lobby = lobby;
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
    this.queued = letters.filter((letter: HomeLetter) => !this.directSeen.has(letter.id));
    this.advance();
    this.receipts.forEach((receipt: PendingHomeLetterAck, id: string) => { void this.send(id, receipt); });
  }

  private automaticCandidates(): HomeLetter[] {
    // 保留大厅候选供返回时使用，只有当前页面能展示的信才参与三封上限计算。
    const available = this.lobby ? this.queued : this.queued.filter((item: HomeLetter) => item.deliveryScope === 'global');
    return pendingHomeLetters(available, this.seen);
  }

  private nextLetter(): HomeLetter | undefined {
    return this.direct[0]?.letter ?? this.automaticCandidates()[0];
  }

  nextScope(): LetterDelivery {
    if (this.current) { return this.directCurrent ? 'direct' : this.current.deliveryScope; }
    if (this.direct.length > 0) { return 'direct'; }
    return this.nextLetter()?.deliveryScope ?? 'none';
  }

  setGlobalPolling(enabled: boolean): void {
    const poll: boolean = enabled && this.owner.length > 0;
    if (poll === this.polling) { return; }
    this.polling = poll;
    if (this.pollTimer >= 0) { clearTimeout(this.pollTimer); this.pollTimer = -1; }
    this.globalRead?.cancel();
    this.globalRead = undefined;
    if (poll) { void this.pollGlobal(); }
  }

  private async pollGlobal(): Promise<void> {
    if (!this.polling || this.globalRead) { return; }
    const read: ReadCancellation = new ReadCancellation();
    this.globalRead = read;
    try {
      const items: HomeLetter[] = await this.repository.globalHomeLetters(read);
      if (this.globalRead === read) {
        this.acceptHomeEntries(items.filter((item: HomeLetter) => item.deliveryScope === 'global'));
      }
    } catch (error) {
      if (this.globalRead === read && isPlayerSessionFailure(error as Object)) { this.rejectSession(error as Object); }
    } finally {
      if (this.globalRead === read) {
        this.globalRead = undefined;
        this.pollTimer = setTimeout(() => { void this.pollGlobal(); }, 8000);
      }
    }
  }

  cancelDirect(): void {
    this.directRead?.cancel();
    this.directRead = undefined;
    this.pendingAssignment = '';
  }

  async requestDirect(id: string, assignment: string, feedback: (message: string) => void,
    source: 'invite' | 'push'): Promise<void> {
    if (!this.owner) { return; }
    this.cancelDirect();
    if (this.current?.id === id) {
      if (assignment && !this.closing) { this.followUp = assignment; }
      return;
    }
    const read: ReadCancellation = new ReadCancellation();
    this.directRead = read;
    if (!this.current) { this.resetMotion(); }
    try {
      const letter: HomeLetter = await this.repository.getHomeLetter(id, read);
      if (this.directRead === read) { this.presentDirect(letter, assignment); }
    } catch (error) {
      if (this.directRead !== read) { return; }
      if (error instanceof GameFailure && error.status === 404) {
        this.pendingAssignment = assignment;
        if (!assignment && source === 'invite') { feedback('这封信已读完或暂未开放'); }
      } else if (isPlayerSessionFailure(error as Object)) {
        this.rejectSession(error as Object);
      } else {
        feedback('暂时无法读取信件，请联网后重试');
      }
    } finally {
      if (this.directRead === read) { this.directRead = undefined; this.advance(); }
    }
  }

  immersiveVisible(id: string): boolean {
    return this.current?.id === id && this.current.template === 'immersive' && this.isCurrent(this.visibleCover);
  }

  coverAppeared(presentationId: number): void {
    if (!this.isCurrent(presentationId) || this.current?.template !== 'immersive') { return; }
    this.visibleCover = presentationId;
    this.onImmersiveVisible(this.current.id);
  }

  cancelWearLetter(id: string): void {
    if (!id || !this.direct.some((item: DirectLetter) => item.wear && item.letter.id === id)) { return; }
    this.direct = this.direct.filter((item: DirectLetter) => item.letter.id !== id);
    this.directSeen.delete(id);
    if (!this.current) { this.resetMotion(); this.advance(); }
  }

  presentDirect(letter: HomeLetter, assignment: string, wear: boolean = false): void {
    if (!this.owner || this.current?.id === letter.id) { return; }
    const queued: DirectLetter | undefined = this.direct.find((item: DirectLetter) => item.letter.id === letter.id);
    if (queued) {
      if (!wear) { queued.wear = false; }
      if (assignment && (!wear || !queued.assignment)) { queued.assignment = assignment; }
      return;
    }
    this.directSeen.add(letter.id);
    this.queued = this.queued.filter((item: HomeLetter) => item.id !== letter.id);
    this.direct.unshift({ letter, assignment, wear });
    this.advance();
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
    if (this.closing && !this.current.actionUrl && this.followUp) { this.pendingAssignment = this.followUp; }
    this.followUp = '';
    this.directCurrent = false;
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
    const direct: HomeLetter[] = this.direct.map((item: DirectLetter) => item.letter);
    for (const letter of direct.concat(this.automaticCandidates())) {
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
    if (!this.current && this.directRead) { return; }
    if (!this.current && this.pendingAssignment) {
      const target: string = this.pendingAssignment;
      this.pendingAssignment = '';
      this.onPresentationSettled(target);
      return;
    }
    const letter: HomeLetter | undefined = this.current ?? this.nextLetter();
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
        const next: HomeLetter | undefined = this.nextLetter();
        if (!next || next.id !== letter.id) { return; }
        this.current = next;
        const direct: DirectLetter | undefined = this.direct.shift();
        this.directCurrent = direct !== undefined;
        this.followUp = direct?.assignment ?? '';
        if (direct) {
          this.queueIndex = 1;
          this.queueTotal = 1;
        } else {
          this.seen.add(next.id);
          this.queueIndex = this.seen.size;
          this.queueTotal = this.queueIndex + this.automaticCandidates().length;
        }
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
