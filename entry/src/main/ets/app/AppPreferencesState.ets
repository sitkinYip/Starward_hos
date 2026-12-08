import { common } from '@kit.AbilityKit';
import { UIContext } from '@kit.ArkUI';
import { openSystemHapticsSettings } from '../platform/window/AnswerHaptics';
import { AnswerHapticsPreference } from '../platform/storage/AnswerHapticsPreference';
import { AppTheme, ThemePreference, ThemeSelection } from '../platform/window/AppTheme';
import { StarwardFeedback } from '../ui/core/StarwardFeedback';

@ObservedV2
export class AppPreferencesState {
  @Trace theme: ThemePreference = AppTheme.preference;
  @Trace themeError: string = '';
  @Trace answerHapticsEnabled: boolean = true;
  @Trace answerHapticsError: string = '';

  load(context: common.UIAbilityContext): void {
    this.answerHapticsEnabled = AnswerHapticsPreference.load(context);
  }

  setTheme(uiContext: UIContext, mode: ThemePreference): void {
    const context = uiContext.getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined) {
      this.themeError = '主题切换失败，请重试。';
      return;
    }
    const result = AppTheme.select(context, mode);
    if (result === ThemeSelection.ApplyFailed) {
      this.themeError = '主题切换失败，请重试。';
      return;
    }
    this.theme = AppTheme.preference;
    this.themeError = result === ThemeSelection.SaveFailed ? '主题已切换，保存失败，请重试。' : '';
  }

  themeLabel(): string {
    if (this.theme === ThemePreference.Light) { return '浅色'; }
    return this.theme === ThemePreference.Dark ? '深色' : '跟随系统';
  }

  setAnswerHaptics(uiContext: UIContext, enabled: boolean): void {
    if (this.answerHapticsEnabled === enabled && this.answerHapticsError.length === 0) { return; }
    this.answerHapticsEnabled = enabled;
    const context = uiContext.getHostContext() as common.UIAbilityContext | undefined;
    const saved: boolean = context !== undefined && AnswerHapticsPreference.save(context, enabled);
    this.answerHapticsError = saved ? '' : '振动设置暂未保存。';
  }

  showSystemHapticsSettings(uiContext: UIContext): void {
    const context = uiContext.getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined || !openSystemHapticsSettings(context)) {
      StarwardFeedback.toast(uiContext, '暂时无法打开系统设置。');
    }
  }
}
