import { unifiedDataChannel, uniformTypeDescriptor } from '@kit.ArkData';
import { visionImageAnalyzer } from '@kit.VisionKit';
import { QuestionImageResult } from '../../platform/media/QuestionImageLoader';

// 两端都由 Image 自身绘制描边，避免父容器的内边距在小数密度下产生不同的像素舍入。
export function viewerImageBorder(radius: number, width: number = 1): BorderOptions {
  return { width: width, color: $r('app.color.border_strong'), radius: radius };
}

// 每个已解码页面独占控制器。只观察系统选区是否存在，不保留文字和抠图结果。
@ComponentV2
export struct StarwardAnalyzedImage {
  @Require @Param value: QuestionImageResult;
  @Require @Param ordinal: number;
  @Require @Param current: boolean;
  @Require @Param eligible: boolean;
  @Require @Param frameRadius: number;
  @Require @Param frameFactor: number;
  @Event selection: (active: boolean) => void = () => {};
  @Local private supported: boolean = false;
  private controller?: visionImageAnalyzer.VisionImageAnalyzerController;
  private options: ImageAIOptions = {};
  private textSelected: boolean = false;
  private subjectSelected: boolean = false;
  private searching: boolean = false;
  private dragging: boolean = false;

  aboutToAppear(): void {
    if (!canIUse('SystemCapability.AI.VisionImageAnalyzer') ||
      Math.min(this.value.decodedWidthPx, this.value.decodedHeightPx) < 100) { return; }
    try {
      const controller = new visionImageAnalyzer.VisionImageAnalyzerController();
      this.controller = controller;
      this.options = { aiController: controller,
        types: [ImageAnalyzerType.TEXT, ImageAnalyzerType.SUBJECT, ImageAnalyzerType.OBJECT_LOOKUP] };
      controller.setAIButtonVisibility(false);
      controller.on('selectedTextChange', (value: string) => {
        this.textSelected = value.length > 0;
        this.notify();
      });
      controller.on('selectedSubjectsChange', (subjects: visionImageAnalyzer.Subject[]) => {
        this.subjectSelected = subjects.length > 0;
        this.notify();
      });
      controller.on('objectSearchPanelVisibilityChange', (status: visionImageAnalyzer.ObjectSearchPanelVisibility) => {
        this.searching = status === visionImageAnalyzer.ObjectSearchPanelVisibility.SHOW;
        this.notify();
      });
      controller.on('imageAnalyzerVisibilityChange', (status: visionImageAnalyzer.ImageAnalyzerVisibility) => {
        if (status === visionImageAnalyzer.ImageAnalyzerVisibility.HIDDEN) { this.clearSelection(); }
      });
      controller.on('analyzerFailed', () => this.clearSelection());
    } catch {
      this.detach();
    }
  }

  private connected(): void {
    if (this.controller === undefined) { return; }
    try {
      this.supported = this.controller.getImageAnalyzerSupportTypes().length > 0;
    } catch {
      this.detach();
    }
  }

  private detach(): void {
    const controller = this.controller;
    this.controller = undefined;
    this.supported = false;
    this.options = {};
    if (controller === undefined) { return; }
    try {
      controller.off('selectedTextChange');
      controller.off('selectedSubjectsChange');
      controller.off('objectSearchPanelVisibilityChange');
      controller.off('imageAnalyzerVisibilityChange');
      controller.off('analyzerFailed');
    } catch {
      // 系统控件已失效时不再调用识图接口。
    }
  }

  aboutToDisappear(): void { this.detach(); }

  private notify(): void {
    if (this.eligible && this.supported) {
      this.selection(this.textSelected || this.subjectSelected || this.searching || this.dragging);
    }
  }

  @Monitor('eligible')
  private clearSelection(): void {
    this.textSelected = false;
    this.subjectSelected = false;
    this.searching = false;
    this.dragging = false;
    if (this.current) { this.selection(false); }
  }

  private startDrag(event: DragEvent): DragItemInfo {
    if (this.eligible && !this.textSelected && !this.subjectSelected && !this.searching) {
      try {
        // 拖出仅提供解码像素，不附加原始媒体路径、文件或业务元数据。
        const pixels = this.value.pixels;
        const record = new unifiedDataChannel.UnifiedRecord(
          uniformTypeDescriptor.UniformDataType.OPENHARMONY_PIXEL_MAP, pixels);
        event.setData(new unifiedDataChannel.UnifiedData(record));
        this.dragging = true;
        this.notify();
        return { pixelMap: pixels };
      } catch {
        // 设备不支持传递该像素时取消，不回退到链接。
      }
    }
    event.setResult(DragResult.DRAG_CANCELED);
    return {};
  }

  build() {
    Image(this.value.pixels, this.options).id(this.current ? 'image-viewer-pixels' : '')
      .width('100%').height('100%').objectFit(ImageFit.Fill).accessibilityText(`预览图片 ${this.ordinal + 1}`)
      .border(viewerImageBorder(this.frameRadius * this.frameFactor, this.frameFactor)).clip(true)
      .onAppear(() => this.connected())
      .enableAnalyzer(this.eligible && this.supported)
      .draggable(this.eligible && canIUse('SystemCapability.DistributedDataManager.UDMF.Core'))
      .onDragStart((event: DragEvent) => this.startDrag(event))
      .onDragEnd(() => { this.dragging = false; this.notify(); })
  }
}
