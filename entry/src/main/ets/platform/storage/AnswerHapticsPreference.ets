import { common } from '@kit.AbilityKit';
import { ScopedPreferences } from './ScopedPreferences';

const STORE_NAME: string = 'starward_answer_feedback';
const ENABLED_KEY: string = 'haptics_enabled';

export class AnswerHapticsPreference {
  private static store(context: common.UIAbilityContext): ScopedPreferences {
    return new ScopedPreferences(context.getApplicationContext(), STORE_NAME);
  }

  static load(context: common.UIAbilityContext): boolean {
    try {
      return AnswerHapticsPreference.store(context).get(ENABLED_KEY, true) !== false;
    } catch {
      return true;
    }
  }

  static save(context: common.UIAbilityContext, enabled: boolean): boolean {
    try {
      const store = AnswerHapticsPreference.store(context);
      store.saveSync(ENABLED_KEY, enabled);
      return true;
    } catch {
      return false;
    }
  }
}
