// 只用组件实例序号和组内位置配对，同一图片重复出现也有独立落点。
let nextGroup: number = 0;

@ObservedV2
export class StarwardImageOrigins {
  private readonly group: number = ++nextGroup;
  @Trace private paired: number = -1;
  private generation: number = 0;
  private readonly visible: Set<number> = new Set<number>();

  id(index: number): string { return `viewer-${this.group}-${index}`; }

  // 仅在本次开合期间绑定，旧动画完成时不得拆除下一次配对。
  begin(index: number): () => void {
    const generation = ++this.generation;
    this.paired = this.visible.has(index) ? index : -1;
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
