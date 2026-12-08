import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

export class ScopedPreferences {
  private readonly store: preferences.Preferences;

  constructor(context: common.Context, storeName: string) {
    this.store = preferences.getPreferencesSync(context, { name: storeName });
  }

  /** @throws {Error} 由调用方处理读取失败。 */
  get(key: string, fallback: preferences.ValueType): preferences.ValueType {
    return this.store.getSync(key, fallback);
  }

  /** @throws {Error} 由调用方处理同步保存失败。 */
  saveSync(key: string, value: preferences.ValueType): void {
    this.store.putSync(key, value);
    this.store.flushSync();
  }

  /** @throws {Error} 由调用方处理本地写入失败。 */
  saveDeferred(key: string, value: preferences.ValueType): void {
    this.store.putSync(key, value);
    void this.store.flush().catch(() => {});
  }
}
