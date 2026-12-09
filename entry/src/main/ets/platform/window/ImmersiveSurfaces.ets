export type ImmersiveSurfaceTone = 'dark' | 'light';

/** 主窗口按可见表面调整系统栏图标对比度。 */
export class ImmersiveSurfaces {
  private static nextId: number = 0;
  private static leases: Map<number, ImmersiveSurfaceTone> = new Map<number, ImmersiveSurfaceTone>();
  private static listeners: Set<(tone: ImmersiveSurfaceTone | undefined) => void> =
    new Set<(tone: ImmersiveSurfaceTone | undefined) => void>();

  static acquireDark(): number { return ImmersiveSurfaces.acquire('dark'); }

  static releaseDark(id: number): void { ImmersiveSurfaces.release(id); }

  static acquire(tone: ImmersiveSurfaceTone): number {
    if (ImmersiveSurfaces.nextId >= Number.MAX_SAFE_INTEGER) {
      throw new Error('Immersive surface lease limit reached');
    }
    const previous: ImmersiveSurfaceTone | undefined = ImmersiveSurfaces.tone();
    const id: number = ++ImmersiveSurfaces.nextId;
    ImmersiveSurfaces.leases.set(id, tone);
    ImmersiveSurfaces.publishIfChanged(previous);
    return id;
  }

  static release(id: number): void {
    const previous: ImmersiveSurfaceTone | undefined = ImmersiveSurfaces.tone();
    if (ImmersiveSurfaces.leases.delete(id)) {
      ImmersiveSurfaces.publishIfChanged(previous);
    }
  }

  static subscribe(listener: (tone: ImmersiveSurfaceTone | undefined) => void): () => void {
    ImmersiveSurfaces.listeners.add(listener);
    listener(ImmersiveSurfaces.tone());
    return (): void => { ImmersiveSurfaces.listeners.delete(listener); };
  }

  /** 窗口先取消订阅，下一窗口读取自身的初始状态。 */
  static reset(): void {
    ImmersiveSurfaces.leases.clear();
  }

  private static tone(): ImmersiveSurfaceTone | undefined {
    // 深色全屏媒体覆盖浅色阅读页时，系统栏优先匹配媒体。
    for (const tone of ImmersiveSurfaces.leases.values()) {
      if (tone === 'dark') { return 'dark'; }
    }
    return ImmersiveSurfaces.leases.size > 0 ? 'light' : undefined;
  }

  private static publishIfChanged(previous: ImmersiveSurfaceTone | undefined): void {
    const current: ImmersiveSurfaceTone | undefined = ImmersiveSurfaces.tone();
    if (current !== previous) {
      ImmersiveSurfaces.listeners.forEach((listener: (tone: ImmersiveSurfaceTone | undefined) => void) => listener(current));
    }
  }
}
