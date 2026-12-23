import { common } from '@kit.AbilityKit';
import { MilestoneStore } from '../platform/storage/MilestoneStore';
import { WidgetClearMode, WidgetSnapshot } from '../business/WidgetSnapshot';
import { createPushPermissionFlow } from '../features/createPushPermissionFlow';
import { PushOnboardingViewModel } from '../features/PushOnboardingViewModel';
import { PushPermissionFlow } from '../features/PushPermissionFlow';
import { AppSessionViewModel } from '../features/AppSessionViewModel';
import { AppEnvironment } from '../platform/AppEnvironment';
import { HarmonyPushDevice } from '../platform/push/HarmonyPush';
import { LobbyUnreadPreference } from '../platform/storage/LobbyUnreadPreference';
import { PushOnboardingPreference } from '../platform/storage/PushOnboardingPreference';
import { WidgetForms } from '../platform/widget/WidgetForms';
import { WidgetStore } from '../platform/widget/WidgetStore';

export function attachAppStorage(context: common.UIAbilityContext, vm: AppSessionViewModel): void {
  vm.lobbyUnread.attach(new LobbyUnreadPreference(context));
  const store: WidgetStore = new WidgetStore(context.getApplicationContext().filesDir);
  const forms: WidgetForms = new WidgetForms(store);
  vm.dates.attach(new MilestoneStore(context.getApplicationContext().filesDir), {
    add: (owner: string, id: string, dimension: number) => forms.addDate(owner, id, dimension),
    selection: (owner: string, id: string) => forms.selectedDate(owner, id),
    cancel: () => { void forms.cancelAdd().catch(() => {}); }
  });
  vm.attachWidgets((id: string) => store.owner(id),
    (snapshot: WidgetSnapshot | null, avatarData?: ArrayBuffer | null, mode?: WidgetClearMode) =>
      forms.publish(snapshot, avatarData, mode));
  void forms.reconcile().catch(() => {});
}

export interface AppPushServices {
  flow: PushPermissionFlow;
  onboarding: PushOnboardingViewModel;
}

export function createAppPushServices(context: common.UIAbilityContext, vm: AppSessionViewModel, owner: () => string,
  foreground: () => boolean): AppPushServices {
  vm.attachPush(new HarmonyPushDevice(context));
  const flow: PushPermissionFlow = createPushPermissionFlow(context, owner, foreground,
    (force: boolean) => vm.syncPush(force));
  return { flow, onboarding: new PushOnboardingViewModel(vm.onboardingSubscriptions, new PushOnboardingPreference(context)) };
}

export function environmentLabel(mode: string): string {
  if (mode === 'mock') { return '演示环境'; }
  if (mode !== 'https') { return '环境配置无效'; }
  if (AppEnvironment.production) {
    if (AppEnvironment.hostedPrivacy) { return '邀请测试'; }
    return AppEnvironment.productionReadOnly ? '生产联调 · 只读' : '生产测试候选';
  }
  return '隔离测试环境';
}
