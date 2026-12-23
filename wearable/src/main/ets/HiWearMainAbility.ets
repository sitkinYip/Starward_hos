import { UIAbility, Want } from '@kit.AbilityKit';
import { AppStorageV2, window } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { WearTone, wearHaloColor, wearIcon, wearText, wearTone } from 'wear_common';
import { WatchPreview, WatchViewModel } from './WatchViewModel';

export default class HiWearMainAbility extends UIAbility {
  private readonly model: WatchViewModel = AppStorageV2.connect(WatchViewModel, () => new WatchViewModel())!;
  private demo?: WatchPreview;

  onCreate(want: Want): void { this.selectDemo(want); }

  onNewWant(want: Want): void {
    const previous = this.demo;
    this.selectDemo(want);
    if (this.model.active && (this.demo || previous)) { this.model.start(this.context, this.demo); }
  }

  private selectDemo(want: Want): void {
    this.demo = undefined;
    if (!this.context.applicationInfo.debug || deviceInfo.productModel !== 'emulator') { return; }
    const scene = want.parameters?.['wearScene'];
    const rank = want.parameters?.['wearRank'];
    const radar = want.parameters?.['wearRadar'];
    const line = want.parameters?.['wearLine'];
    const tone = want.parameters?.['wearTone'];
    const halo = want.parameters?.['wearHalo'];
    if (typeof scene === 'string' && ['home', 'waiting', 'ready', 'pending', 'pulse', 'radar', 'finale'].includes(scene) &&
      typeof rank === 'string' && wearText(rank, 24) && typeof radar === 'string' && wearText(radar, 8) &&
      typeof line === 'string' && wearText(line, 16)) {
      this.demo = { scene, rank, radar, line, icon: wearIcon(want.parameters?.['wearIcon']),
        haloColor: typeof halo === 'string' ? wearHaloColor('#' + halo) : '',
        tone: typeof tone === 'string' && wearTone(tone) ? tone as WearTone : 'amethyst',
        emptyDate: want.parameters?.['wearDate'] === 'empty', futureDate: want.parameters?.['wearDate'] === 'future',
        still: want.parameters?.['wearStill'] === 'on' };
    }
  }

  async onWindowStageCreate(stage: window.WindowStage): Promise<void> {
    try { await stage.loadContent('pages/Index'); } catch { this.model.stop(); }
  }

  onForeground(): void { this.model.start(this.context, this.demo); }
  onBackground(): void { this.model.stop(); }
  onDestroy(): void { this.model.stop(); }
}
