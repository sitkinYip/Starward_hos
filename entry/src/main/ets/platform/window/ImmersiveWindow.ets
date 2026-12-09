import { ConfigurationConstant } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ImmersiveSurfaces, ImmersiveSurfaceTone } from './ImmersiveSurfaces';
import { VideoFullscreenOrientation } from '../media/VideoFullscreenOrientation';

/** 主窗口沉浸布局与系统栏外观。全屏媒体单独管理窗口临时状态。 */
export class ImmersiveWindow {
  private target: window.Window | null = null;
  private generation: number = 0;
  private revision: number = 0;
  private colorMode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
  private surfaceTone: ImmersiveSurfaceTone | undefined = undefined;
  private unsubscribeSurfaces: () => void = () => {};
  private updates: Promise<void> = Promise.resolve();

  attach(target: window.Window, colorMode: ConfigurationConstant.ColorMode | undefined): Promise<void> {
    this.detach();
    this.target = target;
    VideoFullscreenOrientation.attach(target);
    const generation: number = this.generation;
    this.updates = this.updates.then(() => this.enableLayout(target, generation));
    this.unsubscribeSurfaces = ImmersiveSurfaces.subscribe((tone: ImmersiveSurfaceTone | undefined): void => {
      if (target !== this.target || generation !== this.generation) {
        return;
      }
      this.surfaceTone = tone;
      this.updateAppearance();
    });
    return this.updateColorMode(colorMode);
  }

  detach(): void {
    const target = this.target;
    this.generation++;
    this.revision++;
    this.unsubscribeSurfaces();
    this.unsubscribeSurfaces = () => {};
    this.target = null;
    this.surfaceTone = undefined;
    if (target !== null) {
      void VideoFullscreenOrientation.detach(target);
      ImmersiveSurfaces.reset();
    }
  }

  updateColorMode(colorMode: ConfigurationConstant.ColorMode | undefined): Promise<void> {
    if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK ||
      colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT) {
      this.colorMode = colorMode;
    }
    return this.updateAppearance();
  }

  private updateAppearance(): Promise<void> {
    const target: window.Window | null = this.target;
    const generation: number = this.generation;
    const revision: number = ++this.revision;
    const dark: boolean = this.surfaceTone === undefined ?
      this.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK : this.surfaceTone === 'dark';
    // 表面关闭后恢复最新应用主题，系统栏写入共用同一队列。
    this.updates = this.updates.then(async () => {
      if (target === null || target !== this.target || generation !== this.generation || revision !== this.revision) {
        return;
      }
      try {
        await target.setWindowSystemBarProperties({
          statusBarColor: '#00000000',
          navigationBarColor: '#00000000',
          statusBarContentColor: dark ? '#FFFFFFFF' : '#FF000000',
          navigationBarContentColor: dark ? '#FFFFFFFF' : '#FF000000',
          isStatusBarLightIcon: dark,
          isNavigationBarLightIcon: dark
        });
      } catch (error) {
        hilog.warn(0x0000, 'StarwardImmersive', 'System bar appearance was not applied');
      }
    });
    return this.updates;
  }

  private async enableLayout(target: window.Window, generation: number): Promise<void> {
    if (target !== this.target || generation !== this.generation) {
      return;
    }
    try {
      await target.setWindowLayoutFullScreen(true);
    } catch (error) {
      hilog.warn(0x0000, 'StarwardImmersive', 'Immersive main-window layout was not applied');
    }
  }
}
