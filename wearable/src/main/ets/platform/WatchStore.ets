import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { decodeWearPacket, WearAwakeningStateMachine, WearHistory, WearP2pPacket, WearSyncProfile, wearText } from 'wear_common';

export class WatchSnapshot {
  profile = new WearSyncProfile();
  state = new WearAwakeningStateMachine('');
}

export class WatchStore {
  private store?: preferences.Preferences;

  constructor(context: common.Context) {
    try { this.store = preferences.getPreferencesSync(context, { name: 'starward_watch_v1' }); } catch {}
  }

  load(): WatchSnapshot {
    const value = new WatchSnapshot();
    try {
      const raw = this.store?.getSync('profile', '');
      const packet = typeof raw === 'string' ? decodeWearPacket(raw, 'phone') : null;
      if (!packet || packet.type !== 'sync_profile') { return value; }
      value.profile = packet as Object as WearSyncProfile;
      const history = this.history(packet.scope);
      if (history.pendingKey !== packet.awakeningKey) { history.pendingKey = ''; }
      value.state = new WearAwakeningStateMachine(packet.scope, history);
      if (this.store?.getSync('armed', '') === packet.awakeningKey && packet.awakeningKey) {
        value.state.arm(packet.awakeningKey);
      }
    } catch { return new WatchSnapshot(); }
    return value;
  }

  history(scope: string): WearHistory {
    try {
      const raw = this.store?.getSync('history.' + scope, '');
      if (typeof raw !== 'string' || !raw) { return new WearHistory(); }
      const value = JSON.parse(raw) as WearHistory;
      if (Array.isArray(value.completed) && value.completed.every((key: string) => wearText(key, 40)) &&
        wearText(value.pendingKey, 40, true) && (value.source === 'tap' || value.source === 'auto')) { return value; }
    } catch {}
    return new WearHistory();
  }

  save(profile: WearSyncProfile, state: WearAwakeningStateMachine): boolean {
    if (!this.store || !state.scope) { return false; }
    try {
      this.store.putSync('profile', JSON.stringify(WearP2pPacket.profile(state.scope, profile)));
      this.store.putSync('armed', state.key);
      this.store.putSync('history.' + state.scope, JSON.stringify(state.history));
      this.store.flushSync();
      return true;
    } catch { return false; }
  }
}
