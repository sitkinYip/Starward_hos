import { ColorMetrics, ImageModifier, LengthMetrics, TextModifier, UIContext } from '@kit.ArkUI';
import { HdsSnackBar, SnackBarOperationOptions, SnackBarOperationType } from '@kit.UIDesignKit';

const EDGE_GAP_VP: number = 12;

interface StarwardSnackBarAction {
  label: string;
  nodeId: string;
  accessibilityText: string;
  run: () => void;
}

export interface StarwardSnackBarOptions {
  icon: Resource;
  lineHeight: string;
  duration: number;
  dismissId: string;
  dismissLabel: string;
  ellipsis?: boolean;
  action?: StarwardSnackBarAction;
}

/** 每个页面只持有一条原生轻提示。 */
export class StarwardSnackBar {
  private current: HdsSnackBar | undefined = undefined;

  show(context: UIContext, message: string, bottomInset: number, options: StarwardSnackBarOptions): void {
    this.dismiss();
    try {
      if (!context.isAvailable()) { return; }
      context.runScopedTask(() => {
        const iconStyle: ImageModifier = new ImageModifier();
        iconStyle.fillColor($r('app.color.accent_text'));
        const textStyle: TextModifier = new TextModifier();
        textStyle.fontSize('14fp').lineHeight(options.lineHeight).maxLines(3);
        if (options.ellipsis) { textStyle.textOverflow({ overflow: TextOverflow.Ellipsis }); }
        const operation: SnackBarOperationOptions = { operationType: SnackBarOperationType.CLOSE_BUTTON_ONLY,
          cancelButtonId: options.dismissId, closeButtonAccessibilityText: options.dismissLabel };
        const bar: HdsSnackBar = new HdsSnackBar(context);
        this.current = bar;
        const action: StarwardSnackBarAction | undefined = options.action;
        if (action !== undefined) {
          const open = (): void => {
            if (this.current !== bar) { return; }
            this.dismiss();
            action.run();
          };
          textStyle.onClick(() => open());
          operation.operationType = SnackBarOperationType.TEXT_WITH_CLOSE;
          operation.content = action.label;
          operation.contentColor = ColorMetrics.resourceColor($r('app.color.accent_text'));
          operation.textButtonId = action.nodeId;
          operation.contentAccessibilityText = action.accessibilityText;
          operation.onContentClick = open;
        }
        bar.show({ icon: options.icon, iconModifier: iconStyle },
          { title: message, titleColor: ColorMetrics.resourceColor($r('app.color.strong')), titleModifier: textStyle },
          operation, { duration: options.duration, isHeightAdaptive: true,
            backgroundColor: ColorMetrics.resourceColor($r('app.color.raised')),
            keyboardDownAvoidHeight: LengthMetrics.vp(Math.max(0, bottomInset) + EDGE_GAP_VP),
            keyboardUpAvoidHeight: LengthMetrics.vp(EDGE_GAP_VP) });
      });
    } catch {
      this.dismiss();
    }
  }

  dismiss(): void {
    const bar: HdsSnackBar | undefined = this.current;
    this.current = undefined;
    try { bar?.dismiss(); } catch { /* 原生窗口可能已经清理提示。 */ }
  }
}
