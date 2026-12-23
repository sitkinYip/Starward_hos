import { bundleManager, Want } from '@kit.AbilityKit';
import { formInfo, formProvider } from '@kit.FormKit';

export function openMilestoneManager(dimension: number): boolean {
  try {
    const params: Record<string, Object> = {};
    params[formInfo.FormParam.DIMENSION_KEY] = dimension;
    params[formInfo.FormParam.NAME_KEY] = 'milestone';
    params[formInfo.FormParam.MODULE_NAME_KEY] = 'entry';
    const want: Want = {
      bundleName: bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).name,
      abilityName: 'EntryFormAbility', parameters: params
    };
    formProvider.openFormManager(want);
    return true;
  } catch {
    return false;
  }
}
