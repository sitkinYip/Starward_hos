import { AssignmentSummary, AvatarImage, AvatarUpload, Player } from '../../business/Models';

/** 护照和编辑器直接读取会话实例上的可观察字段。 */
export interface PassportAccountView {
  readonly gate: string;
  readonly player: Player;
  readonly items: AssignmentSummary[];
  readonly lobbyHasList: boolean;
  readonly avatarImage: AvatarImage | null;
  readonly avatarBusy: boolean;
  readonly avatarError: string;
  readonly profileName: string;
  readonly profilePreview: AvatarImage | null;
  readonly profileUpload: AvatarUpload | null;
  readonly profileBusy: boolean;
  readonly profileError: string;
  readonly profileSaved: boolean;
  readonly securityBusy: boolean;
  readonly securityUnconfirmed: boolean;
  readonly securityError: string;
  readonly securitySaved: boolean;
  readonly securitySuccessRevision: number;
  reportAvatarDecodeFailure(image: AvatarImage): void;
  loadAvatar(forceRefresh?: boolean): Promise<void>;
  editProfileName(value: string): void;
  saveProfile(): Promise<void>;
  clearSecurityFeedback(): void;
  changeAccountPassword(oldPassword: string, password: string, confirmation: string): Promise<void>;
}
