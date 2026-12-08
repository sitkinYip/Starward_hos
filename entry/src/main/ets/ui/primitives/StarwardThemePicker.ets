import { SegmentButtonV2Items } from '@kit.ArkUI';
import { AppPreferencesState } from '../../app/AppPreferencesState';
import { ThemePreference } from '../../platform/window/AppTheme';
import { STARWARD_RADIUS_ROUND } from '../core/StarwardRadii';
import { StarwardCapsuleSegment } from './StarwardTabs';

@ComponentV2
export struct StarwardThemePicker {
  @Require @Param preferences: AppPreferencesState;

  @Builder
  private themeChoice(mode: ThemePreference, label: string, source: Resource, id: string) {
    Button({ type: ButtonType.Normal }) {
      Image(source).width(17).height(17)
        .fillColor(this.preferences.theme === mode ? $r('app.color.accent_text') : $r('app.color.subtle'))
        .objectFit(ImageFit.Contain).accessibilityLevel('no')
    }.id(id).height(40).width(40).padding(10).borderRadius(STARWARD_RADIUS_ROUND)
      .backgroundColor(this.preferences.theme === mode ? $r('app.color.accent_soft') : Color.Transparent)
      .accessibilityText(label).accessibilitySelected(this.preferences.theme === mode)
      .onClick(() => this.preferences.setTheme(this.getUIContext(), mode))
  }

  build() {
    Row({ space: 2 }) {
      this.themeChoice(ThemePreference.System, '跟随系统', $r('app.media.icon_desktop'), 'theme-system')
      this.themeChoice(ThemePreference.Light, '浅色', $r('app.media.icon_sun'), 'theme-light')
      this.themeChoice(ThemePreference.Dark, '深色', $r('app.media.icon_moon'), 'theme-dark')
    }.id('theme-picker').padding(3).backgroundColor($r('app.color.glass_floating'))
      .border({ width: 1, color: $r('app.color.border'), radius: STARWARD_RADIUS_ROUND })
      .accessibilityText('主题')
  }
}

@ComponentV2
export struct StarwardPassportThemePicker {
  @Require @Param preferences: AppPreferencesState;
  @Param reducedMotion: boolean = true;

  private readonly themeModes: ThemePreference[] = [ThemePreference.System, ThemePreference.Light, ThemePreference.Dark];
  private readonly themeSegments: SegmentButtonV2Items = new SegmentButtonV2Items([
    { text: '跟随系统', icon: $r('app.media.icon_desktop') },
    { text: '浅色', icon: $r('app.media.icon_sun') },
    { text: '深色', icon: $r('app.media.icon_moon') }
  ]);

  build() {
    StarwardCapsuleSegment({ items: this.themeSegments, selectedIndex: this.themeModes.indexOf(this.preferences.theme),
      nodeId: 'theme-picker', itemNodeIds: ['theme-system', 'theme-light', 'theme-dark'], accessibilityLabel: '主题',
      reducedMotion: this.reducedMotion,
      selectionChanged: (index: number) => this.preferences.setTheme(this.getUIContext(), this.themeModes[index]) })
  }
}
