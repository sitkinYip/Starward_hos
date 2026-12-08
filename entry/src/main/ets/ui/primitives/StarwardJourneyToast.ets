import { UIContext } from '@kit.ArkUI';
import { StarwardSnackBar } from './StarwardSnackBar';

/** Read-only navigation feedback. Closing a notice never acknowledges a letter. */
export class StarwardJourneyToast {
  private readonly snackBar: StarwardSnackBar = new StarwardSnackBar();

  show(context: UIContext, message: string, bottomInset: number, openInbox: () => void): void {
    this.snackBar.show(context, message, bottomInset, {
      icon: $r('app.media.icon_envelope'), duration: 7000, lineHeight: '21fp',
      dismissId: 'journey-toast-dismiss', dismissLabel: '关闭来信提示',
      action: { label: '查看', nodeId: 'journey-toast-view', accessibilityText: '前往旅途来信', run: openInbox }
    });
  }

  dismiss(): void { this.snackBar.dismiss(); }
}
