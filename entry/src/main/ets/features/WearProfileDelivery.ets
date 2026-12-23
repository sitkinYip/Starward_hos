import { WearP2pPacket } from 'wear_common';

export type WearSyncPhase = 'idle' | 'sending' | 'waiting' | 'sent' | 'retry' | 'confirmed' | 'failed';

const ACK_WAIT = 4000;
const RETRY_DELAYS: number[] = [2000, 6000];

// One current envelope, one timer. A transport success cannot confirm a disk write.
// Replacing the target invalidates all previous attempts, including unresolved promises.
@ObservedV2
export class WearProfileDelivery {
  @Trace phase: WearSyncPhase = 'idle';
  private session: number = 0;
  private revision: number = 0;
  private capable: boolean = false;
  annual: boolean = false;
  private target?: WearP2pPacket;
  private timer: number = -1;
  private attempt: number = 0;
  private generation: number = 0;
  private readonly send: (packet: WearP2pPacket) => Promise<boolean>;
  private readonly schedule: (run: () => void, delay: number) => number;

  constructor(send: (packet: WearP2pPacket) => Promise<boolean>,
    schedule: (run: () => void, delay: number) => number = (run, delay) => setTimeout(run, delay)) {
    this.send = send;
    this.schedule = schedule;
  }

  stop(): void {
    this.cancel();
    this.target = undefined;
    this.capable = false;
    this.annual = false;
    this.phase = 'idle';
  }

  private cancel(): void {
    clearTimeout(this.timer);
    this.timer = -1;
    this.generation++;
  }

  private later(delay: number, run: () => void): void {
    this.cancel();
    const generation = this.generation;
    this.timer = this.schedule(() => {
      if (generation === this.generation) { run(); }
    }, delay);
  }

  begin(scope: string): WearP2pPacket {
    this.stop();
    this.session = Math.max(this.session + 1, Date.now());
    this.revision = 0;
    const hello = new WearP2pPacket(scope, 'hello');
    hello.ts = this.session;
    this.target = hello;
    this.phase = 'sending';
    return hello;
  }

  sentHello(hello: WearP2pPacket): void {
    if (this.target !== hello) { return; }
    this.phase = 'waiting';
    // Probe once more if the capability reply was lost. Older watches
    // can apply the base packet but cannot prove that the write succeeded.
    this.later(ACK_WAIT, () => {
      this.later(ACK_WAIT, () => { this.phase = 'sent'; });
      void this.send(hello).catch(() => {});
    });
  }

  ready(packet: WearP2pPacket): boolean {
    const annual = packet.type === 'watch_annual_ready';
    if (!this.target || (packet.type !== 'watch_profile_ready' && !annual) ||
      packet.scope !== this.target.scope || packet.ts !== this.session) { return false; }
    if (this.capable && (!annual || this.annual)) { return false; }
    this.annual = annual;
    this.capable = true;
    return true;
  }

  acknowledge(packet: WearP2pPacket): void {
    if (!this.capable || !this.target || packet.type !== 'watch_profile_ack' ||
      this.target.type !== 'sync_profile' || packet.scope !== this.target.scope ||
      packet.ts !== this.session || packet.revision !== this.revision) { return; }
    this.cancel();
    this.phase = 'confirmed';
  }

  update(packet: WearP2pPacket, coalesce: boolean = false): void {
    if (!this.target || this.target.scope !== packet.scope) { return; }
    this.cancel();
    this.attempt = 0;
    if (this.capable) {
      packet.ts = this.session;
      packet.revision = ++this.revision;
    }
    this.target = packet;
    this.phase = 'sending';
    if (coalesce) { this.later(180, () => { void this.transmit(packet); }); }
    else { void this.transmit(packet); }
  }

  private retry(packet: WearP2pPacket): void {
    this.cancel();
    if (this.attempt >= RETRY_DELAYS.length) { this.phase = 'failed'; return; }
    this.phase = 'retry';
    const wait = RETRY_DELAYS[this.attempt++];
    this.later(wait, () => { void this.transmit(packet); });
  }

  private async transmit(packet: WearP2pPacket): Promise<void> {
    this.phase = 'sending';
    this.later(ACK_WAIT, () => this.retry(packet));
    const generation = this.generation;
    let sent = false;
    try { sent = await this.send(packet); } catch { sent = false; }
    if (generation !== this.generation) { return; }
    if (!sent) { this.retry(packet); return; }
    if (this.capable) { this.phase = 'waiting'; }
    else { this.cancel(); this.phase = 'sent'; }
  }
}
