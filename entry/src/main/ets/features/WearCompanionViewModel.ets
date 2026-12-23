import { BusinessError } from '@kit.BasicServicesKit';
import { WatchDateChoice } from '../business/MilestoneBook';
import { applyWatchDate, shouldRefreshWatchCalendar } from '../business/WearDate';
import { WearProfileDelivery } from './WearProfileDelivery';
import { WearAccountStore, WearAccess, WearCompanionConfig, WearConnectionState, WearP2pPacket, WearSyncProfile,
  WearFinale, WearTransport, wearIcon, wearText } from 'wear_common';
import { AssignmentDetail, GameFailure, isPlayerSessionFailure, Player } from '../business/Models';
import { NarrativeContent } from '../business/NarrativeModels';
import { GameRepository } from '../business/GameRepository';
import { ReadCancellation } from '../business/ReadCancellation';
import { WearDelivery } from './WearDelivery';
import { AccountScoped } from './session/AccountScoped';
import { HomeLettersViewModel } from './HomeLettersViewModel';

const PERMISSION_NOTICE = '请允许“发现和连接附近的设备”，以便同步到手表。';

function shortText(text: string, max: number): string {
  const value = text.trim().slice(0, max).trim();
  return wearText(value, max) ? value : '';
}

function connectionError(error: Error): string {
  if (['请只连接一台目标设备', '请先安装手表端赴星之约', '请打开手表端赴星之约', '应用签名不可用'].includes(error.message)) {
    return error.message;
  }
  switch ((error as BusinessError).code) {
    case 1008500004: return '当前版本尚未开通穿戴服务';
    case 1008500008: return '请先登录华为账号';
    case 1008500006: return '请先打开运动健康并确认隐私设置';
    default: return '请在运动健康中连接手表后重试';
  }
}

@ObservedV2
export class WearCompanionViewModel implements AccountScoped {
  @Trace state: WearConnectionState = 'unsupported';
  @Trace enabled: boolean = false;
  @Trace busy: boolean = false;
  @Trace device: string = '';
  @Trace error: string = '';
  private access?: WearAccess;
  private store?: WearAccountStore;
  private bridge?: WearTransport;
  private owner: string = '';
  private scope: string = '';
  private active: boolean = false;
  private epoch: number = 0;
  private profile = new WearSyncProfile();
  private delivery?: WearDelivery;
  private loading?: ReadCancellation;
  private refreshTimer: number = -1;
  private peer: number = 0;
  private assignment: string = '';
  private rank: string = '';
  private name: string = '';
  @Trace private config?: WearCompanionConfig;
  @Trace private reconnecting: boolean = false;
  readonly transfer = new WearProfileDelivery((packet: WearP2pPacket) => this.sendCurrent(packet));
  private retryTimer: number = -1;
  private retries: number = 0;
  @Trace private changedDuringSync: boolean = false;
  private linkChanged: boolean = false;
  private finale = new WearFinale();
  private supportsIcons: boolean = false;
  private supportsArtwork: boolean = false;
  private supportsCalendar: boolean = false;
  private supportsDayRules: boolean = false;
  dateSource: () => WatchDateChoice = () => ({ pinned: false, current: false });
  private readonly refreshDates: (manual: boolean) => Promise<void>;
  private supportsHalo: boolean = false;
  private sentFinale = new WearFinale();
  private readonly repository: GameRepository;
  private readonly letters: HomeLettersViewModel;
  private readonly reject: (error: Object) => void;

  constructor(repository: GameRepository, letters: HomeLettersViewModel, reject: (error: Object) => void,
    refreshDates: (manual: boolean) => Promise<void> = () => Promise.resolve()) {
    this.refreshDates = refreshDates;
    this.repository = repository;
    this.letters = letters;
    this.reject = reject;
    letters.onImmersiveVisible = (id: string) => this.delivery?.displayed(id);
  }

  get syncStatus(): string {
    if (!this.enabled) { return this.state === 'unauthorized' ? '待授权' : '联动未开启'; }
    if (this.config?.enabled === false) { return '后台已停用'; }
    if (this.reconnecting) { return '等待重连'; }
    if (this.changedDuringSync) { return '同步中'; }
    if (!this.device) { return this.busy ? '连接中' : '待连接'; }
    switch (this.transfer.phase) {
      case 'confirmed': return '已同步';
      case 'retry': return '等待自动重试';
      case 'failed': return '同步失败';
      case 'sent': return '手表尚未确认';
      case 'waiting': return '等待手表确认';
      default: return '同步中';
    }
  }

  private async sendCurrent(packet: WearP2pPacket): Promise<boolean> {
    if (!this.active || !this.enabled || !this.device || packet.scope !== this.scope || !this.bridge) { return false; }
    if (!this.access?.authorized()) { this.permissionRequired(); return false; }
    return this.bridge.send(packet);
  }

  attach(access: WearAccess, store: WearAccountStore, bridge: WearTransport): void {
    this.access = access;
    this.store = store;
    this.bridge = bridge;
    this.restore();
  }

  bindOwner(owner: string): void {
    if (owner === this.owner) { return; }
    this.disconnect(true);
    this.owner = owner;
    this.scope = '';
    this.profile = new WearSyncProfile();
    this.assignment = '';
    this.rank = '';
    this.name = '';
    this.finale = new WearFinale();
    this.enabled = false;
    this.error = '';
    this.restore();
  }

  private restore(): void {
    if (!this.access?.available() || !this.store) { this.state = 'unsupported'; return; }
    const authorized = this.access.authorized();
    this.state = authorized ? 'disconnected' : 'unauthorized';
    if (authorized && this.error === PERMISSION_NOTICE) { this.error = ''; }
    if (!this.owner) { return; }
    try {
      this.scope = this.store.scope(this.owner);
      const optedIn = this.store.enabled(this.scope);
      this.enabled = authorized && optedIn;
      if (!authorized && optedIn) { this.error = PERMISSION_NOTICE; }
    } catch { this.error = '无法读取联动设置'; }
  }

  private permissionRequired(): void {
    this.disconnect(false);
    this.enabled = false;
    this.state = 'unauthorized';
    this.error = PERMISSION_NOTICE;
  }

  private disconnect(clear: boolean): void {
    this.epoch++;
    this.transfer.stop();
    this.linkChanged = false;
    this.changedDuringSync = false;
    this.cancelReconnect();
    if (clear && this.device && this.scope) {
      void this.bridge?.send(WearP2pPacket.profile(this.scope, new WearSyncProfile()));
    } else if (this.device && this.finale.line) {
      void this.bridge?.send(new WearP2pPacket(this.scope, 'exit_finale'));
    }
    this.access?.stop();
    this.bridge?.close();
    this.busy = false;
    this.device = '';
    this.peer++;
    this.sentFinale = new WearFinale();
    this.supportsIcons = false;
    this.supportsArtwork = false;
    this.supportsCalendar = false;
    this.supportsDayRules = false;
    this.supportsHalo = false;
    this.loading?.cancel();
    this.loading = undefined;
    clearTimeout(this.refreshTimer);
    this.delivery?.close();
    this.delivery = undefined;
    this.config = undefined;
    if (this.state === 'connected') { this.state = 'disconnected'; }
  }

  private cancelReconnect(): void {
    clearTimeout(this.retryTimer);
    this.reconnecting = false;
    this.retries = 0;
  }

  private reconnect(epoch: number): void {
    if (!this.active || !this.enabled || this.epoch !== epoch || this.retries >= 2) { return; }
    this.reconnecting = true;
    this.retryTimer = setTimeout(() => {
      if (this.epoch !== epoch) { return; }
      this.reconnecting = false;
      void this.sync(false);
    }, this.retries++ === 0 ? 3000 : 12000);
  }

  setActive(value: boolean): void {
    if (value === this.active) { return; }
    this.active = value;
    if (!value) { this.disconnect(false); return; }
    this.restore();
    if (this.enabled) { void this.sync(false); }
  }

  update(player: Player, detail: AssignmentDetail | null, narrative: NarrativeContent | null): void {
    if (!this.owner || this.owner !== player.id || player.mustChangePassword) { return; }
    const assignment = detail?.player === this.owner ? detail.id : '';
    const name = shortText(player.displayName, 40);
    const rank = shortText(player.level.name, 24);
    const changed = assignment !== this.assignment || name !== this.name || rank !== this.rank;
    this.name = name;
    this.rank = rank;
    this.assignment = assignment;
    const previous = this.currentFinale();
    this.finale = new WearFinale(narrative?.wearableLine, narrative?.wearableIcon, narrative?.wearableHaloColor);
    const transition = !previous.equals(this.currentFinale());
    if (this.active && this.enabled && !this.busy) {
      if (changed) { void this.sync(false); }
      else if (this.device && transition) { void this.sendFinale(); }
    }
  }

  datesChanged(): void {
    if (!this.owner || !this.enabled || !this.config?.enabled) { return; }
    const value = this.snapshot(this.config);
    if (JSON.stringify(value) === JSON.stringify(this.profile)) { return; }
    this.profile = value;
    if (this.busy) { this.changedDuringSync = true; return; }
    if (this.device) { this.sendProfile(true); }
    else if (this.active && !this.reconnecting) { void this.sync(false); }
  }

  private snapshot(config: WearCompanionConfig): WearSyncProfile {
    const profile = new WearSyncProfile();
    if (!config.enabled) { return profile; }
    profile.displayName = this.name;
    applyWatchDate(profile, this.dateSource(), config, this.rank);
    profile.radarTone = config.radar?.tone ?? 'idle';
    profile.radarLabel = config.radar?.label ?? '';
    profile.awakeningKey = config.awakening?.key ?? '';
    const timing = config.timing;
    if (timing.autoSeconds !== 8 || timing.pulseMs !== 1800 || !timing.vibration) { profile.timing = timing; }
    return profile;
  }

  async toggle(value: boolean): Promise<void> {
    if (!this.active || !this.scope || !this.access || !this.store || this.busy) { return; }
    if (!value && !this.enabled) { return; }
    const epoch = this.epoch;
    if (value && !this.access.authorized()) {
      this.busy = true;
      let granted = false;
      try { granted = await this.access.authorize(); } catch { granted = false; }
      if (this.epoch !== epoch) { return; }
      this.busy = false;
      if (!granted || !this.access.authorized()) { this.permissionRequired(); return; }
    }
    if (value && this.state === 'unauthorized') { this.state = 'disconnected'; }
    this.error = '';
    try { this.store.enable(this.scope, value); } catch { this.error = '无法保存联动设置'; return; }
    this.enabled = value;
    if (!value) { this.disconnect(true); return; }
    await this.sync(true);
  }

  async sync(manual: boolean, refresh: boolean = false): Promise<void> {
    const bridge = this.bridge;
    if (!this.active || !this.scope || !this.enabled || !bridge || !this.store || this.busy) { return; }
    if (!this.access?.authorized()) { this.permissionRequired(); return; }
    if (manual) { this.cancelReconnect(); }
    else { clearTimeout(this.retryTimer); this.reconnecting = false; }
    const epoch = ++this.epoch;
    const assignment = this.assignment;
    const name = this.name;
    const rank = this.rank;
    clearTimeout(this.refreshTimer);
    this.busy = true;
    this.error = '';
    if (!this.delivery) {
      this.delivery = new WearDelivery(this.repository, this.letters, this.store, this.owner, this.scope,
        (key: string) => { void bridge.send(WearP2pPacket.keyed(this.scope, 'ack_awakening', key)); },
        this.reject, (message: string) => { this.error = message; });
    }
    const delivery = this.delivery;
    const read = new ReadCancellation();
    this.loading = read;
    let delay = 60;
    let fetching = true;
    let retry = false;
    try {
      await delivery.flush();
      if (this.epoch !== epoch) { return; }
      const config = await this.repository.wearableConfig(assignment, read);
      if (this.epoch !== epoch || this.assignment !== assignment) { return; }
      if (config.enabled && shouldRefreshWatchCalendar(this.dateSource(), config)) {
        const calendarUpdate: Promise<void> = this.refreshDates(manual);
        await calendarUpdate;
        if (this.epoch !== epoch || this.assignment !== assignment) { return; }
      }
      fetching = false;
      delay = config.refreshSeconds;
      const profile = this.snapshot(config);
      const unchanged = JSON.stringify(profile) === JSON.stringify(this.profile) &&
        config.enabled === this.config?.enabled && config.finale === this.config?.finale;
      this.config = config;
      this.profile = profile;
      delivery.select(config.enabled ? config.awakening : undefined);
      if (refresh && unchanged && this.device && !this.changedDuringSync) {
        if (!this.sentFinale.equals(this.currentFinale())) {
          await this.sendFinale();
        }
        return;
      }
      this.transfer.stop();
      this.changedDuringSync = false;
      const peer = ++this.peer;
      this.supportsIcons = false;
      this.supportsArtwork = false;
      this.supportsCalendar = false;
      this.supportsDayRules = false;
      this.supportsHalo = false;
      const changed = (): void => {
        // Subscribing can report the initial connection. That connection
        // attempt already owns discovery and its retry budget.
        if (this.peer !== peer || (this.busy && !this.device)) { return; }
        this.cancelReconnect();
        this.transfer.stop();
        this.device = '';
        this.state = 'disconnected';
        if (this.busy) { this.linkChanged = true; }
        else { void this.sync(false); }
      };
      this.device = '';
      this.state = 'disconnected';
      this.access.discover(changed);
      const key = profile.awakeningKey;
      const launch = !!key && !this.store.completed(this.scope, key);
      const device = await bridge.connect((packet: WearP2pPacket) => {
        if (this.peer !== peer || packet.scope !== this.scope) { return; }
        if (packet.type === 'watch_profile_ack') { this.transfer.acknowledge(packet); return; }
        if (packet.type === 'watch_profile_ready' || packet.type === 'watch_annual_ready') {
          if (!this.device) { return; }
          if (packet.ts === 0) {
            if (!this.busy) { void this.greet(); }
          } else if (this.transfer.ready(packet)) {
            this.supportsDayRules = true;
            this.supportsCalendar = true;
            this.supportsArtwork = true;
            this.sendProfile();
            if (!this.sentFinale.equals(this.currentFinale())) { void this.sendFinale(); }
          }
          return;
        }
        if (packet.type === 'watch_day_rules') {
          if (!this.supportsDayRules) {
            this.supportsDayRules = true;
            this.supportsCalendar = true;
            if (this.device && (this.profile.dayRules || this.profile.countdown)) { this.sendProfile(); }
          }
          return;
        }
        if (packet.type === 'watch_calendar') {
          if (!this.supportsCalendar) {
            this.supportsCalendar = true;
            if (this.device && this.profile.countdown) { this.sendProfile(); }
          }
          return;
        }
        if (packet.type === 'watch_state' || packet.type === 'watch_capabilities' || packet.type === 'watch_artwork') {
          const before = this.currentFinale();
          if (packet.type === 'watch_state') { this.supportsIcons = packet.finaleIcons === true; }
          else if (packet.type === 'watch_capabilities') { this.supportsHalo = packet.finaleHalo === true; }
          else if (packet.iconSet === 2 && !this.supportsArtwork) {
            this.supportsArtwork = true;
            if (this.device && this.profile.icons) { this.sendProfile(); }
          }
          if (this.device && !before.equals(this.currentFinale())) { void this.sendFinale(); }
          return;
        }
        void delivery.receive(packet);
      }, changed, launch, manual);
      if (this.epoch !== epoch || this.assignment !== assignment) { return; }
      if (!device) { retry = true; this.error = '请先在运动健康中连接手表'; return; }
      this.device = device;
      this.state = 'connected';
      const hello = this.transfer.begin(this.scope);
      const packets = [WearP2pPacket.profile(this.scope, this.profile, this.supportsArtwork, this.supportsCalendar, this.supportsDayRules, this.transfer.annual), hello];
      if (launch) { packets.push(WearP2pPacket.keyed(this.scope, 'arm_awakening', key)); }
      for (const packet of packets) {
        if (this.epoch !== epoch || this.assignment !== assignment) { return; }
        if (!await bridge.send(packet)) {
          if (this.epoch === epoch) {
            this.device = '';
            this.state = 'disconnected';
            this.transfer.stop();
            retry = true;
            this.error = '请打开手表端赴星之约后重试';
          }
          return;
        }
        if (packet === hello) { this.transfer.sentHello(hello); }
      }
      if (this.epoch === epoch) {
        this.cancelReconnect();
        await this.sendFinale();
      }
    } catch (error) {
      if (this.epoch !== epoch) { return; }
      if (isPlayerSessionFailure(error as Object)) { this.reject(error as Object); return; }
      if (fetching && error instanceof GameFailure &&
        (error.status === 404 || error.code === 'BACKEND_NOT_READY' || error.code === 'CONTRACT_ERROR')) {
        // Old deployments cannot authorize a cached activation. Retry on manual sync or resume.
        this.disconnect(true);
        this.error = error.code === 'CONTRACT_ERROR' ? '腕上档案格式暂不兼容' : '当前环境尚未启用腕上档案';
        return;
      }
      this.error = fetching ? '暂时无法获取腕上档案，请联网后重试' : connectionError(error as Error);
      retry = fetching || this.error === '请在运动健康中连接手表后重试';
    } finally {
      if (this.epoch === epoch) {
        this.loading = undefined;
        this.busy = false;
        if (this.linkChanged || this.assignment !== assignment || this.name !== name || this.rank !== rank) {
          this.linkChanged = false;
          void this.sync(false);
        }
        else if (retry && this.retries < 2) { this.reconnect(epoch); }
        else {
          if (this.changedDuringSync) {
            this.changedDuringSync = false;
            if (this.device) { this.sendProfile(true); }
          }
          if (delay > 0) {
            this.refreshTimer = setTimeout(() => { void this.sync(false, true); }, delay * 1000);
          }
        }
      }
    }
  }

  private async greet(): Promise<void> {
    const peer = this.peer;
    const hello = this.transfer.begin(this.scope);
    if (await this.sendCurrent(hello)) { this.transfer.sentHello(hello); }
    else if (peer === this.peer && hello.scope === this.scope && this.active && this.enabled && !this.busy) { void this.sync(false); }
  }

  private sendProfile(coalesce: boolean = false): void {
    if (!this.active || !this.enabled || !this.device) { return; }
    this.transfer.update(WearP2pPacket.profile(this.scope, this.profile,
      this.supportsArtwork, this.supportsCalendar, this.supportsDayRules, this.transfer.annual), coalesce);
  }

  private currentFinale(): WearFinale {
    if (!this.config?.enabled || !this.config.finale) { return new WearFinale(); }
    const icon = this.supportsArtwork ? this.finale.icon : this.supportsIcons ? wearIcon(this.finale.icon, false) : '';
    return new WearFinale(this.finale.line, icon,
      this.supportsHalo ? this.finale.haloColor : '');
  }

  private async sendFinale(): Promise<void> {
    const peer = this.peer;
    const value = this.currentFinale();
    const packet = new WearP2pPacket(this.scope, value.line ? 'enter_finale' : 'exit_finale');
    if (value.line) { packet.line = value.line; }
    if (value.icon) { packet.icon = value.icon; }
    if (value.haloColor) { packet.haloColor = value.haloColor; }
    if (await this.bridge?.send(packet) && this.peer === peer) { this.sentFinale = value; }
  }

  pulse(delta: number): void {
    if (!this.active || !this.enabled || !this.device || !this.config?.enabled || !this.config.pulse ||
      !Number.isSafeInteger(delta) || delta <= 0) { return; }
    const packet = new WearP2pPacket(this.scope, 'pulse_xp');
    packet.delta = delta;
    void this.bridge?.send(packet);
  }
}
