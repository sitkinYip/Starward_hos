import { common, bundleManager } from '@kit.AbilityKit';
import { wearEngine } from '@kit.WearEngine';
import { util } from '@kit.ArkTS';
import { WearP2pPacket } from '../business/WearCompanionModels';
import { decodeWearPacket, encodeWearPacket, WearPeerRole } from '../business/WearProtocol';
import { WearTransport } from '../business/WearTransport';

class PeerSession {
  id: string;
  app: wearEngine.P2pAppParam;
  client: wearEngine.P2pClient;
  receive: (message: wearEngine.P2pMessage) => void;
  changed: () => void;
  monitor?: wearEngine.MonitorClient;
  constructor(context: common.Context, device: wearEngine.Device, receive: (message: wearEngine.P2pMessage) => void,
    changed: () => void) {
    this.id = device.randomId;
    // Both entries ship in the same signed application. Never accept peer identity from a Want or a packet.
    const bundle = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_SIGNATURE_INFO);
    const fingerprint = bundle.signatureInfo.fingerprint.replace(/:/g, '').toUpperCase();
    if (!/^[0-9A-F]{64}$/.test(fingerprint)) { throw new Error('应用签名不可用'); }
    this.app = { remoteApp: { bundleName: bundle.name, fingerprint } };
    this.client = wearEngine.getP2pClient(context);
    this.receive = receive;
    this.changed = changed;
  }

  dispose(): void {
    try {
      void this.client.unregisterMessageReceiver(this.id, this.app, this.receive).catch(() => {});
    } catch {}
    try {
      void this.monitor?.unsubscribeEvent(this.id, wearEngine.MonitorEvent.EVENT_CONNECTION_STATUS_CHANGED,
        this.changed).catch(() => {});
    } catch {}
  }
}

export class WearEngineBridge implements WearTransport {
  private readonly context: common.Context;
  private readonly role: WearPeerRole;
  private session?: PeerSession;
  private epoch: number = 0;

  constructor(context: common.Context, role: WearPeerRole) {
    this.context = context;
    this.role = role;
  }

  close(): void {
    this.epoch++;
    this.session?.dispose();
    this.session = undefined;
  }

  /** @throws {Error} Caller handles service, permission and peer availability errors. */
  async connect(receive: (packet: WearP2pPacket) => void, changed: () => void, launch: boolean,
    manual: boolean): Promise<string> {
    this.close();
    if (!canIUse('SystemCapability.Health.WearEngine')) { return ''; }
    const epoch = this.epoch;
    const devices = await wearEngine.getDeviceClient(this.context).getConnectedDevices();
    if (epoch !== this.epoch) { return ''; }
    const phone = this.role === 'phone';
    const eligible = devices.filter((item: wearEngine.Device) => phone ?
      item.category === wearEngine.DeviceCategory.WATCH && item.isSmartWatch === true :
      item.osCategory === wearEngine.OsCategory.HARMONYOS);
    // Do not disclose the profile to an arbitrary watch when the peer is ambiguous.
    if (!eligible.length) { return ''; }
    if (eligible.length !== 1) { throw new Error('请只连接一台目标设备'); }
    const device = eligible[0];
    const peer = new PeerSession(this.context, device, (message: wearEngine.P2pMessage) => {
      if (epoch !== this.epoch || message.content.byteLength >= 4096) { return; }
      try {
        const text = util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(message.content);
        const packet = decodeWearPacket(text, phone ? 'watch' : 'phone');
        if (packet) { receive(packet); }
      } catch {}
    }, () => { if (epoch === this.epoch) { changed(); } });
    const name = peer.app.remoteApp.bundleName;
    if (phone && !await peer.client.isRemoteAppInstalled(peer.id, name)) { throw new Error('请先安装手表端赴星之约'); }
    if (epoch !== this.epoch) { return ''; }
    this.session = peer;
    try {
      await peer.client.registerMessageReceiver(peer.id, peer.app, peer.receive);
      if (epoch !== this.epoch) { peer.dispose(); return ''; }
      if (phone) {
        try {
          peer.monitor = wearEngine.getMonitorClient(this.context);
          await peer.monitor.subscribeEvent(peer.id, wearEngine.MonitorEvent.EVENT_CONNECTION_STATUS_CHANGED, peer.changed);
        } catch { peer.monitor = undefined; }
        if (epoch !== this.epoch) { peer.dispose(); return ''; }
        if (launch || manual) {
          try {
            const result = await peer.client.startRemoteApp(peer.id, name);
            if (result.code !== wearEngine.P2pResultCode.REMOTE_APP_RUNNING &&
              result.code !== wearEngine.P2pResultCode.REMOTE_APP_NOT_RUNNING) { throw new Error(); }
          } catch {
            if (epoch === this.epoch && manual) { this.notifyOpen(peer); }
            throw new Error('请打开手表端赴星之约');
          }
        }
      }
      return epoch === this.epoch ? device.name || (phone ? '智能手表' : '手机') : '';
    } catch (error) {
      if (epoch === this.epoch) { this.close(); }
      throw error as Error;
    }
  }

  private notifyOpen(peer: PeerSession): void {
    try {
      void wearEngine.getNotifyClient(this.context).notify(peer.id, {
        notification: { type: wearEngine.NotificationType.NOTIFICATION_WITHOUT_BUTTONS,
          bundleName: peer.app.remoteApp.bundleName, title: '赴星之约', text: '请打开腕上星环' },
        onAction: () => {}
      }).catch(() => {});
    } catch {}
  }

  async send(packet: WearP2pPacket): Promise<boolean> {
    const peer = this.session;
    if (!peer) { return false; }
    try {
      const text = encodeWearPacket(packet, this.role);
      if (text === null) { return false; }
      const content = new util.TextEncoder().encodeInto(text);
      const result = await peer.client.sendMessage(peer.id, peer.app, { content });
      return peer === this.session && result.code === wearEngine.P2pResultCode.COMMUNICATION_SUCCESS;
    } catch { return false; }
  }
}
