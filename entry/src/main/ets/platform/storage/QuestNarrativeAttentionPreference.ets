import { common } from '@kit.AbilityKit';
import { accountPreferenceKey } from './AccountPreferenceKey';
import { ScopedPreferences } from './ScopedPreferences';

/** Remembers which granted cues the player has opened in this assignment. */
export class QuestNarrativeAttentionPreference {
  private static store(context: common.UIAbilityContext): ScopedPreferences {
    return new ScopedPreferences(context, 'starward_quest_narrative_attention');
  }

  /** @throws {Error} 由读写操作处理哈希失败。 */
  private static key(account: string, assignment: string): string {
    return accountPreferenceKey(JSON.stringify([account, assignment]));
  }

  static load(context: common.UIAbilityContext, account: string, assignment: string): string[] {
    try {
      const saved = QuestNarrativeAttentionPreference.store(context).get(
        QuestNarrativeAttentionPreference.key(account, assignment), '');
      if (!Array.isArray(saved)) { return []; }
      return (saved as string[]).filter((id: string) => typeof id === 'string' && id.length > 0).slice(-128);
    } catch {
      return [];
    }
  }

  static save(context: common.UIAbilityContext, account: string, assignment: string, openedIds: string[]): void {
    try {
      const store: ScopedPreferences = QuestNarrativeAttentionPreference.store(context);
      store.saveDeferred(QuestNarrativeAttentionPreference.key(account, assignment), openedIds);
    } catch {
      // Navigation does not depend on local preferences.
    }
  }
}
