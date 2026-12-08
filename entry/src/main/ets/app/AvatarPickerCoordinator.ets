import { GameFailure } from '../business/Models';
import { AppSessionViewModel } from '../features/AppSessionViewModel';
import { AvatarEditor, AvatarSelection } from '../platform/media/AvatarEditor';

@ObservedV2
export class AvatarPickerCoordinator {
  @Trace avatarSelection: AvatarSelection | null = null;
  @Trace showAvatarCrop: boolean = false;
  @Trace avatarPicking: boolean = false;
  private readonly avatarEditor: AvatarEditor = new AvatarEditor();
  private avatarPickRevision: number = 0;

  cropVisibilityChanged(): void {
    if (!this.showAvatarCrop) {
      this.avatarSelection?.dispose();
      this.avatarSelection = null;
      this.avatarEditor.dispose();
    }
  }

  cancelAvatarCrop(): void {
    this.avatarPickRevision++;
    this.avatarPicking = false;
    this.showAvatarCrop = false;
    this.cropVisibilityChanged();
  }

  async pickAvatar(vm: AppSessionViewModel): Promise<void> {
    if (vm.gate !== 'home' || vm.profileBusy || vm.securityBusy || this.avatarPicking || vm.securityUnconfirmed) { return; }
    const revision: number = ++this.avatarPickRevision;
    const playerId: string = vm.player.id;
    this.avatarPicking = true;
    try {
      const selected: AvatarSelection | null = await this.avatarEditor.pick();
      // 旧账号或已取消选择的回调只负责释放文件。
      if (revision !== this.avatarPickRevision || vm.gate !== 'home' || vm.player.id !== playerId) {
        selected?.dispose();
        return;
      }
      if (selected !== null) {
        this.avatarSelection = selected;
        this.showAvatarCrop = true;
      }
    } catch (error) {
      if (revision === this.avatarPickRevision && vm.gate === 'home' && vm.player.id === playerId) {
        vm.reportProfileError(error instanceof GameFailure ? error.message :
          '图片处理失败，请重新选择 JPG、PNG 或 WebP 图片。');
      }
    } finally {
      if (revision === this.avatarPickRevision) { this.avatarPicking = false; }
    }
  }
}
