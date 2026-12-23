import { common } from '@kit.AbilityKit';
import { accessibility } from '@kit.AccessibilityKit';
import { WatchProfileReceiver, WearAwakeningStateMachine, WearDisplay, WearP2pPacket, WearSyncProfile, WearTransport, nextMilestoneTick,
  WearFinale, WearSceneIcons, WearTone, wearDisplay } from 'wear_common';
import { WearEngineBridge } from 'wear_common/src/main/ets/platform/WearEngineBridge';
import { LocalWearDetector } from './platform/LocalWearDetector';
import { WatchHaptics } from './platform/WatchHaptics';
import { WatchStore } from './platform/WatchStore';

export interface WatchPreview {
  scene: string;
  rank: string;
  radar: string;
  line: string;
  icon: string;
  haloColor: string;
  tone: WearTone;
  emptyDate: boolean;
  futureDate: boolean;
  still: boolean;
}

@ObservedV2
export class WatchViewModel {
  @Trace view = new WearDisplay();
  @Trace reduced: boolean = true;
  @Trace intensity: number = 0.86;
  @Trace active: boolean = false;
  private detector = new LocalWearDetector();
  private haptics = new WatchHaptics();
  private store?: WatchStore;
  private bridge?: WearTransport;
  private profile = new WearSyncProfile();
  private receiver = new WatchProfileReceiver();
  private state = new WearAwakeningStateMachine('');
  private radar: boolean = false;
  private finale = new WearFinale();
  private xp: number = 0;
  private auto: number = -1;
  private pulse: number = -1;
  private midnight: number = -1;
  private retry: number = -1;
  private preview: boolean = false;
  private epoch: number = 0;
  private readonly motion = (reduced: boolean): void => { this.reduced = reduced; };

  start(context: common.Context, demo?: WatchPreview): void {
    if (this.active) { this.stop(); }
    this.active = true;
    this.preview = demo !== undefined;
    try {
      this.reduced = accessibility.isAnimationReduceEnabledSync();
      accessibility.onAnimationReduceStateChange(this.motion);
    } catch { this.reduced = true; }
    if (demo) {
      this.showDemo(demo);
      return;
    }
    this.receiver = new WatchProfileReceiver();
    this.store = new WatchStore(context);
    const snapshot = this.store.load();
    this.profile = snapshot.profile;
    this.state = snapshot.state;
    this.bridge = new WearEngineBridge(context, 'watch');
    this.listen();
    this.refreshDay();
    void this.connect();
  }

  stop(): void {
    this.active = false;
    this.epoch++;
    this.bridge?.close();
    this.bridge = undefined;
    this.store = undefined;
    this.detector.stop();
    this.haptics.stop();
    clearTimeout(this.retry);
    clearTimeout(this.auto);
    clearTimeout(this.pulse);
    clearTimeout(this.midnight);
    this.xp = 0;
    this.finale = new WearFinale();
    this.radar = false;
    try { accessibility.offAnimationReduceStateChange(this.motion); } catch {}
  }

  private async connect(): Promise<void> {
    if (!this.active || !this.bridge) { return; }
    const epoch = ++this.epoch;
    try {
      const name = await this.bridge.connect((packet: WearP2pPacket) => {
        if (epoch === this.epoch) { this.receive(packet); }
      }, () => { if (epoch === this.epoch) { void this.connect(); } }, false, false);
      if (name && epoch === this.epoch) {
        if (this.state.scope) { this.reply(0); }
        return;
      }
    } catch {}
    if (this.epoch === epoch) { this.retry = setTimeout(() => { void this.connect(); }, 15000); }
  }

  private refreshDay(): void {
    clearTimeout(this.midnight);
    this.render();
    if (this.active) { this.midnight = setTimeout(() => this.refreshDay(), nextMilestoneTick(Date.now())); }
  }

  private render(): void {
    const view = wearDisplay(this.profile, this.state, Date.now(), this.radar, this.xp, this.finale);
    if (this.active && view.scene !== this.view.scene) {
      this.haptics.stop();
      if (view.scene === 'finale' && this.profile.timing?.vibration !== false) { this.haptics.play('finale'); }
    }
    this.view = view;
  }

  private save(): boolean { return this.preview || this.store?.save(this.profile, this.state) === true; }

  private reply(session?: number): void {
    if (session !== undefined) {
      const ready = this.receiver.ready(this.state.scope, session);
      // Keep the four-field readiness reply for older phones with strict decoders.
      if (session > 0) {
        const annual = new WearP2pPacket(this.state.scope, 'watch_annual_ready');
        annual.ts = session;
        void this.bridge?.send(annual);
      }
      void this.bridge?.send(ready);
    }
    if (!this.save()) { return; }
    for (const packet of this.state.hello()) { void this.bridge?.send(packet); }
    // Older phones require the original watch_state field count.
    void this.bridge?.send(WearP2pPacket.capabilities(this.state.scope));
    void this.bridge?.send(WearP2pPacket.artwork(this.state.scope));
    void this.bridge?.send(new WearP2pPacket(this.state.scope, 'watch_calendar'));
    void this.bridge?.send(new WearP2pPacket(this.state.scope, 'watch_day_rules'));
  }

  private applyProfile(packet: WearP2pPacket): boolean {
    if (this.state.scope !== packet.scope) {
      this.state.arm('');
      this.save();
      this.state = new WearAwakeningStateMachine(packet.scope, this.store?.history(packet.scope));
      this.finale = new WearFinale();
      this.radar = false;
      this.xp = 0;
    }
    const delay = packet.timing?.autoSeconds ?? 8;
    if (delay !== (this.profile.timing?.autoSeconds ?? 8)) {
      this.state.reschedule(Date.now(), delay);
      this.scheduleAuto();
    }
    if (packet.timing?.vibration === false) { this.haptics.stop(); }
    this.profile = packet as Object as WearSyncProfile;
    if (this.state.key !== this.profile.awakeningKey) { this.state.arm(''); }
    if (!this.profile.radarLabel) { this.radar = false; }
    if (!this.profile.rankName && !this.profile.displayName && !this.profile.awakeningKey) {
      this.finale = new WearFinale();
      this.xp = 0;
    }
    const saved = this.save();
    this.listen();
    this.render();
    return saved;
  }

  private receive(packet: WearP2pPacket): void {
    if (packet.type === 'sync_profile') {
      const receipt = this.receiver.receive(packet, () => this.applyProfile(packet));
      if (receipt) { void this.bridge?.send(receipt); }
      return;
    }
    if (packet.scope !== this.state.scope) { return; }
    switch (packet.type) {
      case 'hello':
        this.reply(packet.ts);
        return;
      case 'arm_awakening':
        if (!packet.key || packet.key !== this.profile.awakeningKey) { return; }
        this.state.arm(packet.key);
        this.save();
        this.listen();
        break;
      case 'ack_awakening':
        if (!this.state.acknowledge(packet)) { return; }
        this.save();
        this.listen();
        break;
      case 'enter_finale':
        this.xp = 0;
        this.finale = new WearFinale(packet.line, packet.icon, packet.haloColor);
        break;
      case 'exit_finale':
        this.finale = new WearFinale();
        break;
      case 'pulse_xp':
        if (!['home', 'radar', 'pulse'].includes(this.view.scene)) { return; }
        this.xp = packet.delta ?? 0;
        clearTimeout(this.pulse);
        this.pulse = setTimeout(() => { this.xp = 0; this.render(); }, this.profile.timing?.pulseMs ?? 1800);
        this.render();
        if (this.profile.timing?.vibration !== false) { this.haptics.play('pulse'); }
        return;
      default:
        return;
    }
    this.render();
  }

  private listen(): void {
    if (!this.state.dueAt) { clearTimeout(this.auto); }
    if (this.state.stage === 'armed_waiting_wear' && !this.preview) {
      this.detector.start((worn: boolean) => this.detect(worn));
    } else if (this.state.stage !== 'worn_ready_to_sync' || this.state.history.pendingKey) {
      this.detector.stop();
    }
  }

  private scheduleAuto(): void {
    clearTimeout(this.auto);
    if (!this.state.dueAt) { return; }
    const remaining = this.state.dueAt - Date.now();
    this.auto = setTimeout(() => {
      if (Date.now() < this.state.dueAt) { this.scheduleAuto(); }
      else { this.trigger(true); }
    }, Math.max(0, remaining));
  }

  private detect(worn: boolean): void {
    if (!this.active) { return; }
    const delay = this.profile.timing?.autoSeconds ?? 8;
    if (this.state.detect(worn, Date.now(), delay)) {
      this.render();
      if (this.profile.timing?.vibration !== false) { this.haptics.play('awakening'); }
      this.scheduleAuto();
    } else if (!worn) {
      clearTimeout(this.auto);
      this.render();
    }
  }

  private trigger(auto: boolean): void {
    if (!this.active) { return; }
    const packet = this.state.trigger(auto ? 'auto' : 'tap', Date.now());
    if (!packet) { return; }
    this.listen();
    this.render();
    if (this.save()) { void this.bridge?.send(packet); }
  }

  tap(): void {
    if (this.view.scene === 'ready') { this.trigger(false); }
    else if (this.view.scene === 'pending') { this.reply(); }
    else if (this.view.scene === 'waiting' && this.preview) { this.detect(true); }
    else if (this.profile.radarLabel && (this.view.scene === 'home' || this.view.scene === 'radar')) {
      this.radar = !this.radar;
      this.render();
    }
  }

  crown(degree: number): void {
    if (this.view.scene === 'home' && degree !== 0) { this.tap(); }
    else if (this.view.scene === 'radar') {
      this.intensity = Math.max(0.38, Math.min(1, this.intensity + degree * 0.025));
    }
  }

  // The debug emulator uses the same packet handlers with no connection to the paired phone or its stored data.
  private showDemo(demo: WatchPreview): void {
    const scene = demo.scene;
    this.state = new WearAwakeningStateMachine('demo');
    const profile = new WearSyncProfile();
    profile.rankName = demo.rank;
    if (demo.still) { this.reduced = true; }
    if (!demo.emptyDate) {
      profile.milestoneDate = new Date(Date.now() + 8 * 3600000 + (demo.futureDate ? 30 : -519) * 86400000).toISOString().slice(0, 10);
    }
    if (demo.futureDate) { profile.countdown = true; }
    profile.radarLabel = demo.radar;
    profile.radarTone = demo.tone;
    if (demo.icon && scene !== 'finale') {
      const icons = new WearSceneIcons();
      icons.home = demo.icon;
      icons.radar = demo.icon;
      icons.waiting = demo.icon;
      icons.pulse = demo.icon;
      profile.icons = icons;
    }
    profile.awakeningKey = 'preview';
    this.receive(WearP2pPacket.profile('demo', profile));
    if (scene === 'waiting' || scene === 'ready' || scene === 'pending') {
      this.receive(WearP2pPacket.keyed('demo', 'arm_awakening', 'preview'));
      if (scene !== 'waiting') { this.detect(true); }
      if (scene === 'pending') { this.tap(); }
    } else if (scene === 'pulse') {
      const pulse = new WearP2pPacket('demo', 'pulse_xp');
      pulse.delta = 150;
      this.receive(pulse);
    } else if (scene === 'finale') {
      const finale = new WearP2pPacket('demo', 'enter_finale');
      finale.line = demo.line;
      if (demo.icon) { finale.icon = demo.icon; }
      if (demo.haloColor) { finale.haloColor = demo.haloColor; }
      this.receive(finale);
    } else if (scene === 'radar') { this.tap(); }
  }
}
