import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { a2dp, hfp, connection } from '@kit.ConnectivityKit';
import { WearAccess } from 'wear_common';

const NEARBY_DEVICES: Permissions = 'ohos.permission.ACCESS_BLUETOOTH';

// Bluetooth signals only invalidate the Wear Engine device list. Never read, log or keep a Bluetooth address.
export class BluetoothWatchDiscovery implements WearAccess {
  private readonly context: common.UIAbilityContext;
  private audio?: a2dp.A2dpSourceProfile;
  private calls?: hfp.HandsFreeAudioGatewayProfile;
  private listener?: () => void;
  private timer: number = -1;

  constructor(context: common.UIAbilityContext) { this.context = context; }

  available(): boolean { return canIUse('SystemCapability.Health.WearEngine'); }

  authorized(): boolean {
    try {
      return abilityAccessCtrl.createAtManager().checkAccessTokenSync(this.context.applicationInfo.accessTokenId,
        NEARBY_DEVICES) === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch { return false; }
  }

  async authorize(): Promise<boolean> {
    try {
      const manager = abilityAccessCtrl.createAtManager();
      const status = manager.getSelfPermissionStatus(NEARBY_DEVICES);
      // Pick one dialog per user gesture. A refusal must never open a second prompt immediately.
      if (status === abilityAccessCtrl.PermissionStatus.NOT_DETERMINED) {
        await manager.requestPermissionsFromUser(this.context, [NEARBY_DEVICES]);
      } else if (status === abilityAccessCtrl.PermissionStatus.DENIED) {
        await manager.requestPermissionOnSetting(this.context, [NEARBY_DEVICES]);
      }
    } catch { /* The permission may have changed while the system dialog was opening. */ }
    return this.authorized();
  }

  discover(changed: () => void): void {
    this.stop();
    if (!this.authorized()) { return; }
    const listener = (): void => {
      if (this.listener !== listener) { return; }
      clearTimeout(this.timer);
      this.timer = setTimeout(changed, 450);
    };
    this.listener = listener;
    try {
      this.audio = a2dp.createA2dpSrcProfile();
      this.audio.on('connectionStateChange', listener);
    } catch {}
    try {
      this.calls = hfp.createHfpAgProfile();
      this.calls.on('connectionStateChange', listener);
    } catch {}
    try { connection.on('bondStateChange', listener); } catch {}
  }

  stop(): void {
    const listener = this.listener;
    this.listener = undefined;
    clearTimeout(this.timer);
    if (!listener) { return; }
    try { this.audio?.off('connectionStateChange', listener); } catch {}
    try { this.calls?.off('connectionStateChange', listener); } catch {}
    try { connection.off('bondStateChange', listener); } catch {}
    this.audio = undefined;
    this.calls = undefined;
  }
}
