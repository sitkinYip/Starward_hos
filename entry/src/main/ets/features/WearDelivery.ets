import { WearAccountStore, WearAwakening, WearP2pPacket } from 'wear_common';
import { GameRepository } from '../business/GameRepository';
import { GameFailure, isPlayerSessionFailure } from '../business/Models';
import { ReadCancellation } from '../business/ReadCancellation';
import { HomeLettersViewModel } from './HomeLettersViewModel';

// A delivery is bound to exactly one signed-in player and one foreground lifetime.
export class WearDelivery {
  private readonly repository: GameRepository;
  private readonly letters: HomeLettersViewModel;
  private readonly store: WearAccountStore;
  private readonly scope: string;
  private readonly owner: string;
  private readonly ack: (key: string) => void;
  private readonly reject: (error: Object) => void;
  private readonly feedback: (message: string) => void;
  private target?: WearAwakening;
  private reading?: ReadCancellation;
  private pending: boolean = false;
  private active: boolean = true;
  private sending: boolean = false;
  private expiry: number = -1;

  constructor(repository: GameRepository, letters: HomeLettersViewModel, store: WearAccountStore,
    owner: string, scope: string, ack: (key: string) => void, reject: (error: Object) => void,
    feedback: (message: string) => void) {
    this.repository = repository;
    this.letters = letters;
    this.store = store;
    this.owner = owner;
    this.scope = scope;
    this.ack = ack;
    this.reject = reject;
    this.feedback = feedback;
  }

  select(target?: WearAwakening): void {
    if (JSON.stringify(this.target) === JSON.stringify(target)) { return; }
    this.cancel();
    this.target = target;
  }

  private cancel(): void {
    clearTimeout(this.expiry);
    this.reading?.cancel();
    this.reading = undefined;
    if (this.pending && this.target) { this.letters.cancelWearLetter(this.target.letterId); }
    this.pending = false;
  }

  close(): void {
    this.active = false;
    this.cancel();
    this.target = undefined;
  }

  // Outbox entries are stored under this account's random local scope. Only the
  // per-activation claim is sent to the server, never the scope or a device ID.
  async flush(): Promise<void> {
    if (!this.active || this.sending) { return; }
    this.sending = true;
    try {
      for (const key of this.store.pending(this.scope)) {
        if (!this.active || this.letters.owner !== this.owner) { return; }
        try {
          await this.repository.confirmWearable(key, this.store.claim(this.scope, key));
        } catch (error) {
          if (!this.active) { return; }
          if (isPlayerSessionFailure(error as Object)) { this.reject(error as Object); return; }
          // A withdrawn or replaced claim is terminal. A transport failure is retryable.
          if (!(error instanceof GameFailure && error.status === 404 && error.code === 'WEARABLE_CLOSED')) {
            this.feedback('展示记录暂未同步，将在下次连接时重试');
            return;
          }
        }
        if (!this.active) { return; }
        this.store.confirm(this.scope, key);
      }
    } catch { this.feedback('无法保存同步状态'); }
    finally { this.sending = false; }
  }

  displayed(id: string): void {
    const target = this.target;
    if (!this.active || this.owner !== this.letters.owner || !this.pending || !target || target.letterId !== id) { return; }
    try {
      this.store.complete(this.scope, target.key);
      this.pending = false;
      clearTimeout(this.expiry);
      this.ack(target.key);
      void this.flush();
    } catch { this.feedback('无法保存同步状态'); }
  }

  async receive(packet: WearP2pPacket): Promise<void> {
    const target = this.target;
    if (!this.active || !target || packet.scope !== this.scope || packet.type !== 'watch_worn_ack' ||
      target.key !== packet.key || this.owner !== this.letters.owner) { return; }
    if (this.reading || this.pending) { return; }
    const read = new ReadCancellation();
    this.reading = read;
    try {
      if (this.store.completed(this.scope, target.key)) {
        this.ack(target.key);
        void this.flush();
        return;
      }
      const claim = this.store.claim(this.scope, target.key);
      const started = Date.now();
      const letter = await this.repository.triggerWearable(target, claim, read);
      if (this.reading !== read || this.letters.owner !== this.owner) { return; }
      if (letter.id !== target.letterId || letter.template !== 'immersive' || letter.triggerMode !== 'direct') { return; }
      // Do not keep an unshown letter queued beyond its server reservation.
      const remaining = 90000 - (Date.now() - started);
      if (remaining <= 0) { return; }
      this.pending = true;
      this.expiry = setTimeout(() => this.cancel(), remaining);
      if (this.letters.immersiveVisible(letter.id)) { this.displayed(letter.id); return; }
      this.letters.presentDirect(letter, target.assignmentId, true);
    } catch (error) {
      if (this.reading !== read) { return; }
      if (isPlayerSessionFailure(error as Object)) { this.reject(error as Object); }
      else if (error instanceof GameFailure && error.status === 409) { this.feedback('此活动正在另一端打开'); }
      else { this.feedback('暂时无法读取信件，请重新同步'); }
    } finally {
      if (this.reading === read) { this.reading = undefined; }
    }
  }
}
