import { UIContext } from '@kit.ArkUI';
import { StarwardSnackBar } from './StarwardSnackBar';

/** One non-modal message per owning page; the platform owns placement and dismissal. */
export class StarwardErrorToast {
  private readonly snackBar: StarwardSnackBar = new StarwardSnackBar();

  show(context: UIContext, message: string, bottomInset: number): void {
    if (message.length === 0) { return; }
    this.snackBar.show(context, message, bottomInset, {
      icon: $r('app.media.icon_warning'), duration: 6500, lineHeight: '20fp', ellipsis: true,
      dismissId: 'network-toast-dismiss', dismissLabel: '关闭提示'
    });
  }

  dismiss(): void { this.snackBar.dismiss(); }
}
