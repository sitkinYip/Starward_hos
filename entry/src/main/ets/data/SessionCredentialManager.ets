import { CredentialStore, SavedSession } from '../business/CredentialStore';
import { GameFailure, Player } from '../business/Models';

export class SessionCredentialManager {
  private readonly credentials: CredentialStore | null;
  private credentialOperation: Promise<void> = Promise.resolve();
  private epoch: number = 0;
  private passwordChangeGeneration: number = -1;
  private session: SavedSession = new SavedSession('', '');
  private avatar: string = '';
  private avatarEpoch: number = 0;
  private fileToken: string = '';
  private fileTokenExpires: number = 0;

  constructor(credentials: CredentialStore | null) { this.credentials = credentials; }

  get generation(): number { return this.epoch; }
  get changingPassword(): boolean { return this.passwordChangeGeneration !== -1; }
  get token(): string { return this.session.token; }
  get playerId(): string { return this.session.playerId; }
  get avatarName(): string { return this.avatar; }
  get avatarRevision(): number { return this.avatarEpoch; }
  get hasCredentialStore(): boolean { return this.credentials !== null; }

  assertCurrent(generation: number): void {
    if (generation !== this.epoch) {
      throw new GameFailure('CANCELLED', '账号已切换，本次请求已取消。');
    }
  }

  requireSession(): number {
    if (this.changingPassword) {
      throw new GameFailure('CANCELLED', '正在修改密码，请稍后再试。');
    }
    if (this.token.length === 0 || this.playerId.length === 0) {
      throw new GameFailure('UNAUTHORIZED', '请重新登录。', 401);
    }
    return this.epoch;
  }

  beginPasswordChange(): number {
    this.passwordChangeGeneration = ++this.epoch;
    return this.epoch;
  }

  finishPasswordChange(generation: number, owner: string): void {
    if (this.passwordChangeGeneration === generation && this.epoch === generation && this.playerId === owner) {
      this.passwordChangeGeneration = -1;
    }
  }

  acceptSession(session: SavedSession, player: Player): void {
    this.session = session;
    this.rememberAvatar(player);
  }

  replaceToken(token: string): void { this.session = new SavedSession(token, this.playerId); }

  reset(): void {
    this.epoch++;
    this.passwordChangeGeneration = -1;
    this.session = new SavedSession('', '');
    this.avatar = '';
    this.avatarEpoch++;
    this.clearFileToken();
  }

  rememberAvatar(player: Player, invalidate: boolean = false): void {
    if (player.avatar !== this.avatar || invalidate) {
      this.avatar = player.avatar;
      this.avatarEpoch++;
      this.clearFileToken();
    }
  }

  assertAvatar(generation: number, revision: number): void {
    this.assertCurrent(generation);
    if (revision !== this.avatarEpoch) {
      throw new GameFailure('CANCELLED', '头像已更新，本次请求已取消。');
    }
  }

  cachedFileToken(generation: number, revision: number, forceRefresh: boolean): string {
    this.assertAvatar(generation, revision);
    if (forceRefresh) { this.clearFileToken(); }
    return this.fileToken.length > 0 && this.fileTokenExpires > Date.now() ? this.fileToken : '';
  }

  rememberFileToken(token: string, generation: number, revision: number): void {
    this.assertAvatar(generation, revision);
    this.fileToken = token;
    this.fileTokenExpires = Date.now() + 60000;
  }

  private clearFileToken(): void {
    this.fileToken = '';
    this.fileTokenExpires = 0;
  }

  private accessCredential<T>(action: () => Promise<T>): Promise<T> {
    const pending: Promise<T> = this.credentialOperation.then(action);
    // 清除排在已开始的读写之后，包括读取时清掉损坏记录。
    this.credentialOperation = pending.then(() => {}, () => {});
    return pending;
  }

  readCredential(generation: number): Promise<SavedSession | null> {
    const store: CredentialStore | null = this.credentials;
    if (store === null) { return Promise.resolve(null); }
    return this.accessCredential(() => {
      this.assertCurrent(generation);
      return store.read();
    });
  }

  async clearCredential(): Promise<void> {
    const store: CredentialStore | null = this.credentials;
    if (store === null) { return; }
    try {
      await this.accessCredential(() => store.clear());
    } catch (error) {
      const locked: boolean = error instanceof GameFailure && error.code === 'SESSION_STORAGE_LOCKED';
      throw new GameFailure('CREDENTIAL_CLEAR_ERROR', locked ? '未能清除本机登录记录，请解锁设备后重试。' :
        '未能清除本机登录记录，请重试。');
    }
  }

  async saveCredential(session: SavedSession, generation: number): Promise<void> {
    const store: CredentialStore | null = this.credentials;
    if (store === null) { return; }
    try {
      await this.accessCredential(() => {
        this.assertCurrent(generation);
        return store.save(session);
      });
    } catch {
      this.assertCurrent(generation);
      // 写入可能已生效，失败后清除凭据。
      await this.clearCredential();
      this.assertCurrent(generation);
      throw new GameFailure('CREDENTIAL_SAVE_ERROR', '无法保存本机登录状态，请重试。');
    }
    this.assertCurrent(generation);
  }
}
