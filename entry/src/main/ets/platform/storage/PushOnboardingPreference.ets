import { common } from '@kit.AbilityKit';
import { PushOnboardingStore } from '../../business/PushOnboarding';
import { PERSONAL_JOURNEY_SCOPE } from '../../business/PushSubscription';
import { accountPreferenceKey } from './AccountPreferenceKey';
import { AppEnvironment } from '../AppEnvironment';
import { ScopedPreferences } from './ScopedPreferences';

/** Only presentation history is stored, hashed by endpoint, trust configuration, scope and account. */
export class PushOnboardingPreference implements PushOnboardingStore {
  private readonly context: common.UIAbilityContext;

  constructor(context: common.UIAbilityContext) { this.context = context; }

  private store(): ScopedPreferences {
    return new ScopedPreferences(this.context.getApplicationContext(), 'starward_push_onboarding');
  }

  /** @throws {Error} 无法生成账号存储键。 */
  private key(owner: string): string {
    return accountPreferenceKey(JSON.stringify([AppEnvironment.caData, PERSONAL_JOURNEY_SCOPE, owner]));
  }

  /**
   * 有值即表示已展示。
   * @throws {Error} 本地记录无法读取。
   */
  wasPrompted(owner: string): boolean {
    return this.store().get(this.key(owner), '') !== '';
  }

  /** @throws {Error} 本地记录无法读取或保存。 */
  claim(owner: string): boolean {
    if (owner.length === 0) { return false; }
    const store: ScopedPreferences = this.store();
    const key: string = this.key(owner);
    if (store.get(key, '') !== '') { return false; }
    // 立即保存展示记录，重启后沿用这个选择。
    store.saveSync(key, JSON.stringify({ version: 1, scope: PERSONAL_JOURNEY_SCOPE, prompted: true }));
    return true;
  }
}
