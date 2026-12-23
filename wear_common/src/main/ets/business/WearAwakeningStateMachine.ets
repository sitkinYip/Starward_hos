import { WearP2pPacket, WearSource, validAutoSeconds, wearText } from './WearCompanionModels';

export type AwakeningStage = 'idle' | 'armed_waiting_wear' | 'worn_ready_to_sync' | 'synced';

export class WearHistory {
  completed: string[] = [];
  pendingKey: string = '';
  source: WearSource = 'tap';
}

export class WearAwakeningStateMachine {
  readonly scope: string;
  readonly history: WearHistory;
  stage: AwakeningStage = 'idle';
  key: string = '';
  dueAt: number = 0;
  private worn: boolean = false;

  constructor(scope: string, history: WearHistory = new WearHistory()) {
    this.scope = scope;
    this.history = history;
    if (history.pendingKey && !history.completed.includes(history.pendingKey)) {
      this.key = history.pendingKey;
      this.stage = 'worn_ready_to_sync';
    }
  }

  arm(key: string): void {
    if (key === this.key || !wearText(key, 40, true)) { return; }
    this.key = key;
    this.dueAt = 0;
    this.worn = false;
    this.history.pendingKey = '';
    this.stage = !key ? 'idle' : this.history.completed.includes(key) ? 'synced' : 'armed_waiting_wear';
  }

  detect(worn: boolean, now: number, seconds: number = 8): boolean {
    if (this.stage !== 'armed_waiting_wear' && this.stage !== 'worn_ready_to_sync') { return false; }
    this.worn = worn;
    if (this.history.pendingKey) { return false; }
    if (!worn) {
      this.stage = 'armed_waiting_wear';
      this.dueAt = 0;
      return false;
    }
    if (this.stage !== 'armed_waiting_wear') { return false; }
    this.stage = 'worn_ready_to_sync';
    this.reschedule(now, seconds);
    return true;
  }

  // Updating the delay never fabricates a new wear event or replays its haptics.
  reschedule(now: number, seconds: number): void {
    if (this.stage !== 'worn_ready_to_sync' || !this.worn || this.history.pendingKey) { return; }
    const delay = validAutoSeconds(seconds) ? seconds : 8;
    this.dueAt = delay ? now + delay * 1000 : 0;
  }

  // Caller commits history before handing the event to the transport.
  trigger(source: WearSource, now: number): WearP2pPacket | null {
    if (this.stage !== 'worn_ready_to_sync' || !this.worn || this.history.pendingKey ||
      (source === 'auto' && (!this.dueAt || now < this.dueAt))) { return null; }
    this.history.pendingKey = this.key;
    this.history.source = source;
    this.dueAt = 0;
    return this.pending();
  }

  pending(): WearP2pPacket | null {
    return this.history.pendingKey ? WearP2pPacket.keyed(this.scope, 'watch_worn_ack',
      this.history.pendingKey, this.history.source) : null;
  }

  hello(): WearP2pPacket[] {
    const state = new WearP2pPacket(this.scope, 'watch_state');
    // Only advertise presentation support. Pending events travel separately.
    state.finaleIcons = true;
    const pending = this.pending();
    return pending ? [state, pending] : [state];
  }

  acknowledge(packet: WearP2pPacket): boolean {
    if (packet.type !== 'ack_awakening' || packet.scope !== this.scope ||
      !this.history.pendingKey || this.history.pendingKey !== packet.key) { return false; }
    this.history.completed.push(this.history.pendingKey);
    this.history.pendingKey = '';
    this.stage = 'synced';
    return true;
  }
}
