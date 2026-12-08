import { deferredLink } from '@kit.AppLinkingKit';

function popPlatformLink(): Promise<string> {
  if (!canIUse('SystemCapability.BundleManager.AppLinking.DeferredLink')) { return Promise.resolve(''); }
  return deferredLink.popDeferredLink();
}

/** One destructive system read per process. A direct route or a cancelled session wins even after the await. */
export class DeferredInviteLink {
  private attempted: boolean = false;
  private superseded: boolean = false;

  supersede(): void { this.superseded = true; }

  async read(allowed: () => boolean, deliver: (uri: string) => boolean,
    pop: () => Promise<string> = popPlatformLink, timeoutMs: number = 5000): Promise<boolean> {
    if (this.attempted || this.superseded || !allowed()) { return false; }
    this.attempted = true;
    let uri: string = '';
    let timer: number = -1;
    try {
      const timeout = new Promise<string>((resolve: (uri: string) => void) => {
        timer = setTimeout(() => resolve(''), timeoutMs);
      });
      uri = await Promise.race([pop(), timeout]);
    } catch { /* No cached invitation is required to start the app. */ }
    finally { clearTimeout(timer); }
    if (this.superseded || !allowed()) { return false; }
    return !deliver(uri); // Show the retap hint when the system supplied no usable invitation.
  }
}
