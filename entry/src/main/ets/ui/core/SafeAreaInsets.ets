import { window } from '@kit.ArkUI';

/** 旅途来信弹层额外避让顶部导航指示区。 */
export function safeTopInset(area: window.UIEnvWindowAvoidAreaInfoVP, includeNavigationIndicator: boolean = false): number {
  return Math.max(0, area.statusBar.topRect.height, area.cutout.topRect.height,
    includeNavigationIndicator ? area.navigationIndicator.topRect.height : 0);
}

export function safeBottomInset(area: window.UIEnvWindowAvoidAreaInfoVP): number {
  return Math.max(0, area.statusBar.bottomRect.height, area.cutout.bottomRect.height,
    area.navigationIndicator.bottomRect.height);
}

export function safeLeftInset(area: window.UIEnvWindowAvoidAreaInfoVP): number {
  return Math.max(0, area.statusBar.leftRect.width, area.cutout.leftRect.width, area.navigationIndicator.leftRect.width);
}

export function safeRightInset(area: window.UIEnvWindowAvoidAreaInfoVP): number {
  return Math.max(0, area.statusBar.rightRect.width, area.cutout.rightRect.width, area.navigationIndicator.rightRect.width);
}
