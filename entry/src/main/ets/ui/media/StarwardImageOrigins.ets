import { curves } from '@kit.ArkUI';
import { STARWARD_RADIUS_CONTROL } from '../core/StarwardRadii';

export const IMAGE_CLOSE_MS: number = 260;
export const IMAGE_HANDOFF_MS: number = 180;

export function imageCoverCurve(show: boolean): ICurve {
  return show ? curves.cubicBezierCurve(0.2, 1, 0.32, 1) : curves.cubicBezierCurve(0.22, 1, 0.36, 1);
}

export interface ImageOriginFrame {
  readonly left: number;
  readonly top: number;
  readonly width: number;
  readonly height: number;
  readonly radius: number;
}

// 只用组件实例序号和组内位置配对，同一图片重复出现也有独立落点。
let nextGroup: number = 0;

@ObservedV2
export class StarwardImageOrigins {
  private readonly group: number = ++nextGroup;
  @Trace private paired: number = -1;
  @Trace private landing: boolean = false;
  @Trace private covered: number = -1;
  private readonly frames: Map<number, ImageOriginFrame> = new Map<number, ImageOriginFrame>();
  private generation: number = 0;
  private readonly visible: Set<number> = new Set<number>();

  id(index: number): string { return `viewer-${this.group}-${index}`; }

  // Area 和全屏模态均以窗口 vp 为坐标系。滑动、换行和安全区变化后使用最新外框。
  measure(index: number, area: Area, radius: number = STARWARD_RADIUS_CONTROL): void {
    const frame: ImageOriginFrame = { left: Number(area.globalPosition.x), top: Number(area.globalPosition.y),
      width: Number(area.width), height: Number(area.height), radius: radius };
    if (Number.isFinite(frame.left) && Number.isFinite(frame.top) && frame.width > 0 && frame.height > 0) {
      this.frames.set(index, frame);
    } else {
      this.frames.delete(index);
    }
  }

  frame(index: number): ImageOriginFrame | undefined {
    return this.visible.has(index) ? this.frames.get(index) : undefined;
  }

  cover(index: number): void { this.covered = this.frame(index) !== undefined ? index : -1; }

  opacity(index: number, reducedMotion: boolean): number {
    return !reducedMotion && !this.landing && this.covered === index ? 0 : 1;
  }

  // 位置已重合后再交还底页绘制，避免模态图片在卸载前压住原位浮标。
  land(): void { this.landing = true; }

  handoff(index: number, reducedMotion: boolean): AnimateParam | undefined {
    return !reducedMotion && this.landing && index === this.covered ?
      { delay: IMAGE_HANDOFF_MS, duration: 1, curve: Curve.Linear } : undefined;
  }

  release(): void {
    this.landing = false;
    this.generation++;
    this.paired = -1;
    this.covered = -1;
  }

  // 仅在本次开合期间绑定，旧动画完成时不得拆除下一次配对。
  begin(index: number): () => void {
    const generation = ++this.generation;
    this.landing = false;
    this.paired = this.frame(index) !== undefined ? index : -1;
    this.covered = this.paired;
    return () => {
      if (generation === this.generation) { this.paired = -1; }
    };
  }

  transitionId(index: number): string {
    return index === this.paired ? this.id(index) : '';
  }

  update(index: number, ratio: number): void {
    if (ratio > 0) { this.visible.add(index); }
    else { this.visible.delete(index); }
  }
}
