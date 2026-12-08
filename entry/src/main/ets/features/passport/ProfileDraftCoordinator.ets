import { GameRepository } from '../../business/GameRepository';
import { AvatarImage, AvatarUpload, GameFailure, Player, errorMessage, isPlayerSessionFailure,
  validateDisplayName } from '../../business/Models';
import { SESSION_REQUEST_FAILURE_MESSAGE } from '../session/SessionFailures';

export interface ProfileDraftState {
  readonly gate: string;
  readonly player: Player;
  readonly securityBusy: boolean;
  readonly securityUnconfirmed: boolean;
  profileName: string;
  profileUpload: AvatarUpload | null;
  profilePreview: AvatarImage | null;
  profileBusy: boolean;
  profileError: string;
  profileSaved: boolean;
  avatarImage: AvatarImage | null;
  avatarBusy: boolean;
  avatarError: string;
}

export interface ProfileDraftActions {
  generation: () => number;
  acceptPlayer: (player: Player, avatarReplaced: boolean) => void;
  publishAvatar: (image: AvatarImage | null) => void;
  rejectSession: (message: string) => void;
  pauseReads: () => void;
  resumeReads: () => void;
}

export class ProfileDraftCoordinator {
  private readonly repository: GameRepository;
  private readonly state: ProfileDraftState;
  private readonly actions: ProfileDraftActions;
  private profileDirty: boolean = false;
  private profileRevision: number = 0;
  private avatarRequest: number = 0;

  constructor(repository: GameRepository, state: ProfileDraftState, actions: ProfileDraftActions) {
    this.repository = repository;
    this.state = state;
    this.actions = actions;
  }

  revision(): number { return this.profileRevision; }

  invalidatePlayerReads(): void { this.profileRevision++; }

  invalidateAvatarRead(): void {
    this.avatarRequest++;
    this.state.avatarBusy = false;
  }

  acceptPlayerName(identityChanged: boolean): void {
    if (identityChanged || !this.profileDirty) {
      this.state.profileName = this.state.player.displayName;
    }
  }

  syncPlayerAvatar(avatarChanged: boolean, forceRefresh: boolean): void {
    if (avatarChanged || this.state.player.mustChangePassword) {
      this.invalidateAvatarRead();
      this.state.avatarImage = null;
      this.state.avatarError = '';
    }
    if (!this.state.player.mustChangePassword) { this.loadAvatarIfNeeded(forceRefresh); }
  }

  private loadAvatarIfNeeded(forceRefresh: boolean): void {
    if (this.state.player.avatar.length > 0 && this.state.avatarImage === null && !this.state.avatarBusy &&
      this.state.avatarError.length === 0) {
      void this.loadAvatar(forceRefresh);
    }
  }

  reset(): void {
    this.invalidatePlayerReads();
    this.invalidateAvatarRead();
    this.profileDirty = false;
    this.state.profileName = '';
    this.state.profileUpload = null;
    this.state.profilePreview = null;
    this.state.profileBusy = false;
    this.state.profileError = '';
    this.state.profileSaved = false;
    this.state.avatarImage = null;
    this.state.avatarError = '';
  }

  openProfile(): void {
    if (this.state.gate !== 'home') {
      return;
    }
    if (!this.profileDirty) {
      this.state.profileName = this.state.player.displayName;
    }
    this.loadAvatarIfNeeded(false);
  }

  editProfileName(value: string): void {
    if (this.state.profileBusy || this.state.gate !== 'home' || value === this.state.profileName) {
      return;
    }
    this.state.profileName = value;
    this.profileDirty = value !== this.state.player.displayName || this.state.profileUpload !== null;
    this.state.profileError = '';
    this.state.profileSaved = false;
  }

  selectProfileAvatar(upload: AvatarUpload | null): void {
    if (this.state.profileBusy || this.state.gate !== 'home') {
      return;
    }
    this.state.profileUpload = upload;
    if (upload !== null) {
      const preview: AvatarImage = new AvatarImage();
      preview.data = upload.data;
      preview.mimeType = upload.mimeType;
      this.state.profilePreview = preview;
    } else {
      this.state.profilePreview = null;
    }
    this.profileDirty = this.state.profileName !== this.state.player.displayName || upload !== null;
    this.state.profileError = '';
    this.state.profileSaved = false;
  }

  reportProfileError(message: string): void {
    if (this.state.gate === 'home') {
      this.state.profileError = message;
      this.state.profileSaved = false;
    }
  }

  reportAvatarDecodeFailure(image: AvatarImage): void {
    if (this.state.gate !== 'home') {
      return;
    }
    if (image === this.state.profilePreview) {
      this.state.profilePreview = null;
      this.state.profileUpload = null;
      this.profileDirty = this.state.profileName !== this.state.player.displayName;
      this.state.profileSaved = false;
      this.state.profileError = '头像预览失败，请重新选择照片。';
    } else if (image === this.state.avatarImage) {
      this.state.avatarImage = null;
      this.actions.publishAvatar(null);
      this.state.avatarError = '头像读取失败，请重试。';
    }
  }

  async loadAvatar(forceRefresh: boolean = false): Promise<void> {
    if (this.state.gate !== 'home' || this.state.avatarBusy || this.state.securityUnconfirmed) {
      return;
    }
    const generation: number = this.actions.generation();
    const request: number = ++this.avatarRequest;
    const avatar: string = this.state.player.avatar;
    this.state.avatarBusy = true;
    this.state.avatarError = '';
    try {
      const image: AvatarImage | null = await this.repository.avatar(forceRefresh);
      if (generation === this.actions.generation() && request === this.avatarRequest && avatar === this.state.player.avatar &&
        this.state.gate === 'home' && !this.state.securityUnconfirmed) {
        this.state.avatarImage = image;
        this.actions.publishAvatar(image);
        this.state.avatarError = '';
      }
    } catch (error) {
      if (generation === this.actions.generation() && request === this.avatarRequest && this.state.gate === 'home') {
        if (isPlayerSessionFailure(error as Object) && !(error instanceof GameFailure && error.code === 'AVATAR_FETCH_FAILED')) {
          const message: string = errorMessage(error as Object, SESSION_REQUEST_FAILURE_MESSAGE);
          this.actions.rejectSession(message);
        } else {
          this.state.avatarImage = null;
          this.actions.publishAvatar(null);
          this.state.avatarError = '头像读取失败，请重试。';
        }
      }
    } finally {
      if (generation === this.actions.generation() && request === this.avatarRequest) {
        this.state.avatarBusy = false;
      }
    }
  }

  async saveProfile(): Promise<void> {
    if (this.state.gate !== 'home' || this.state.profileBusy || this.state.securityBusy || this.state.securityUnconfirmed) {
      return;
    }
    const validation: string = validateDisplayName(this.state.profileName);
    if (validation.length > 0) {
      this.state.profileError = validation;
      this.state.profileSaved = false;
      return;
    }
    const generation: number = this.actions.generation();
    this.invalidatePlayerReads();
    this.actions.pauseReads();
    this.state.profileBusy = true;
    this.state.profileError = '';
    this.state.profileSaved = false;
    try {
      const upload: AvatarUpload | null = this.state.profileUpload;
      const player: Player = await this.repository.updateProfile(this.state.profileName.trim(), upload);
      if (generation !== this.actions.generation()) {
        return;
      }
      this.actions.acceptPlayer(player, upload !== null);
      this.state.profileName = player.displayName;
      this.profileDirty = false;
      this.state.profileUpload = null;
      this.state.profilePreview = null;
      this.state.profileSaved = true;
    } catch (error) {
      if (generation === this.actions.generation()) {
        const message: string = errorMessage(error as Object, SESSION_REQUEST_FAILURE_MESSAGE);
        if (isPlayerSessionFailure(error as Object)) {
          this.actions.rejectSession(message);
        } else {
          this.state.profileError = message;
        }
      }
    } finally {
      if (generation === this.actions.generation()) {
        this.state.profileBusy = false;
        this.actions.resumeReads();
      }
    }
  }
}
