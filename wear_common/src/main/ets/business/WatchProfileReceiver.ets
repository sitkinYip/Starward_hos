import { WearP2pPacket } from './WearCompanionModels';

// The hello timestamp identifies this connection. The sequence belongs to it,
// not to a particular date. No player or calendar identifiers are needed.
export class WatchProfileReceiver {
  private scope: string = '';
  private session: number = 0;
  private saved: number = 0;
  private activation: string = '';

  ready(scope: string, session: number = 0): WearP2pPacket {
    if (this.scope !== scope || this.session !== session) {
      this.scope = scope;
      this.session = session;
      this.saved = 0;
    }
    const reply = new WearP2pPacket(scope, 'watch_profile_ready');
    reply.ts = session;
    return reply;
  }

  receive(packet: WearP2pPacket, persist: () => boolean): WearP2pPacket | undefined {
    if (packet.type !== 'sync_profile') { return undefined; }
    if (packet.ts === undefined && packet.revision === undefined) {
      // Legacy capability replies may race the first numbered update. A
      // delayed fallback must never overwrite an already confirmed date.
      const clear = !packet.displayName && !packet.rankName && !packet.milestoneDate &&
        !packet.awakeningKey && !packet.radarLabel && !packet.milestoneLabel && !packet.icons;
      // A newly armed activity needs its key before arm_awakening, even
      // when the next capability handshake has not completed yet.
      if (clear || packet.scope !== this.scope || (this.saved && packet.awakeningKey !== this.activation)) {
        this.scope = packet.scope;
        this.session = 0;
        this.saved = 0;
      } else if (this.saved) { return undefined; }
      persist();
      return undefined;
    }
    const revision = packet.revision ?? 0;
    if (!this.session || packet.ts !== this.session || packet.scope !== this.scope ||
      revision <= 0 || revision < this.saved) { return undefined; }
    if (revision > this.saved) {
      if (!persist()) { return undefined; }
      this.saved = revision;
      this.activation = packet.awakeningKey ?? '';
    }
    return WearP2pPacket.profileReceipt(this.scope, this.session, revision);
  }
}
