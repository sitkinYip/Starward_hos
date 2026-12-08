import { common } from '@kit.AbilityKit';
import { LobbyUnreadHistory, LobbyUnreadStore } from '../../business/LobbyUnreadHistory';
import { accountPreferenceKey } from './AccountPreferenceKey';
import { AppEnvironment } from '../AppEnvironment';
import { ScopedPreferences } from './ScopedPreferences';

export class LobbyUnreadPreference implements LobbyUnreadStore {
  private readonly context: common.UIAbilityContext;

  constructor(context: common.UIAbilityContext) { this.context = context; }

  private preferences(): ScopedPreferences {
    return new ScopedPreferences(this.context.getApplicationContext(), 'starward_lobby_unread');
  }

  /** @throws {Error} 由读写操作处理哈希失败。 */
  private key(owner: string): string { return accountPreferenceKey(JSON.stringify([AppEnvironment.caData, owner])); }

  load(owner: string): LobbyUnreadHistory {
    const history: LobbyUnreadHistory = new LobbyUnreadHistory();
    try {
      const raw: string = this.preferences().get(this.key(owner), '') as string;
      if (!raw.length) { return history; }
      const decoded: Record<string, Object> = JSON.parse(raw) as Record<string, Object>;
      history.assignments = this.ids(decoded['assignments']);
      history.rewards = this.ids(decoded['rewards']);
    } catch { /* A missing or unreadable preference has no acknowledged entries. */ }
    return history;
  }

  save(owner: string, history: LobbyUnreadHistory): void {
    try {
      const store: ScopedPreferences = this.preferences();
      store.saveSync(this.key(owner), JSON.stringify(history));
    } catch { /* The current session still keeps the acknowledgement in memory. */ }
  }

  private ids(value: Object): string[] {
    return Array.isArray(value) ? (value as Object[]).filter((id: Object) => typeof id === 'string') as string[] : [];
  }
}
