import { AvatarImage, AvatarUpload, avatarMimeType, GameFailure, Player, validateAvatarUpload,
  validateDisplayName } from '../business/Models';
import { ReadCancellation } from '../business/ReadCancellation';
import { TransportPart, TransportRequest, TransportResponse } from '../platform/network/HttpTransport';
import { AuthenticatedHttpClient } from './AuthenticatedHttpClient';
import { decodeFileToken, decodePlayer } from './DtoDecoder';
import { SessionCredentialManager } from './SessionCredentialManager';

export class PlayerProfileClient {
  private readonly session: SessionCredentialManager;
  private readonly http: AuthenticatedHttpClient;
  private profileRevision: number = 0;

  constructor(session: SessionCredentialManager, http: AuthenticatedHttpClient) {
    this.session = session;
    this.http = http;
  }

  invalidate(): void { this.profileRevision++; }

  acceptAnswerPlayer(player: Player): void {
    // 完整的判题玩家快照使更早发出的资料读取失效。
    this.invalidate();
    this.session.rememberAvatar(player);
  }

  async me(cancellation?: ReadCancellation): Promise<Player> {
    const generation: number = this.session.requireSession();
    const revision: number = this.profileRevision;
    const player: Player = decodePlayer(await this.http.request('/api/questions/v1/me', 'GET', '', generation,
      cancellation));
    if (revision !== this.profileRevision) {
      throw new GameFailure('CANCELLED', '资料已更新，本次同步已取消。');
    }
    if (player.id !== this.session.playerId) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回的玩家身份不一致。');
    }
    this.session.rememberAvatar(player);
    return player;
  }

  async updateProfile(displayName: string, avatar: AvatarUpload | null = null): Promise<Player> {
    const generation: number = this.session.requireSession();
    const validation: string = validateDisplayName(displayName);
    if (validation.length > 0) {
      throw new GameFailure('VALIDATION_ERROR', validation);
    }
    if (avatar !== null) {
      const avatarValidation: string = validateAvatarUpload(avatar);
      if (avatarValidation.length > 0) {
        throw new GameFailure('VALIDATION_ERROR', avatarValidation);
      }
    }
    const revision: number = ++this.profileRevision;
    const request: TransportRequest = this.http.createRequest('/api/questions/v1/me/profile', 'PATCH');
    if (avatar === null) {
      request.body = JSON.stringify({ displayName: displayName.trim() });
    } else {
      const name: TransportPart = new TransportPart();
      name.name = 'displayName';
      name.contentType = 'text/plain; charset=utf-8';
      name.data = displayName.trim();
      const photo: TransportPart = new TransportPart();
      photo.name = 'avatar';
      photo.contentType = avatar.mimeType;
      photo.filename = avatar.filename;
      photo.data = avatar.data;
      request.multipart = [name, photo];
    }
    // 每次手动保存只提交一次资料和图片。
    const response: TransportResponse = await this.http.send(request, generation);
    if (revision !== this.profileRevision) {
      throw new GameFailure('CANCELLED', '资料已更新，本次请求已取消。');
    }
    this.http.checkResponse(response);
    const player: Player = decodePlayer(response.body);
    if (player.id !== this.session.playerId) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回的玩家身份不一致。');
    }
    this.session.rememberAvatar(player, avatar !== null);
    return player;
  }

  private async avatarToken(generation: number, revision: number, forceRefresh: boolean): Promise<string> {
    const cached: string = this.session.cachedFileToken(generation, revision, forceRefresh);
    if (cached.length > 0) { return cached; }
    const token: string = decodeFileToken(await this.http.request('/api/files/token', 'POST', '{}', generation));
    this.session.rememberFileToken(token, generation, revision);
    return token;
  }

  private async avatarResponse(token: string, generation: number, revision: number): Promise<TransportResponse> {
    this.session.assertAvatar(generation, revision);
    const path: string = '/api/files/game_players/' + encodeURIComponent(this.session.playerId) + '/' +
      encodeURIComponent(this.session.avatarName) + '?token=' + encodeURIComponent(token);
    const request: TransportRequest = this.http.createRequest(path, 'GET', '');
    request.binary = true;
    // 受保护的头像由短期文件令牌授权。
    const response: TransportResponse = await this.http.send(request, generation);
    this.session.assertAvatar(generation, revision);
    return response;
  }

  async avatar(forceRefresh: boolean = false): Promise<AvatarImage | null> {
    const generation: number = this.session.requireSession();
    const revision: number = this.session.avatarRevision;
    if (this.session.avatarName.length === 0) {
      return null;
    }
    let token: string = await this.avatarToken(generation, revision, forceRefresh);
    let response: TransportResponse = await this.avatarResponse(token, generation, revision);
    // 文件令牌失效时只刷新一次。
    if (response.status === 401 || response.status === 403 || response.status === 404) {
      token = await this.avatarToken(generation, revision, true);
      response = await this.avatarResponse(token, generation, revision);
    }
    if (response.status < 200 || response.status >= 300) {
      throw new GameFailure('AVATAR_FETCH_FAILED', '头像加载失败，请重试。', response.status);
    }
    const mimeType: string = avatarMimeType(response.data);
    if (response.data.byteLength > 2 * 1024 * 1024 || mimeType.length === 0 ||
      response.contentType !== mimeType) {
      throw new GameFailure('CONTRACT_ERROR', '服务返回了不兼容的头像，请重试。');
    }
    const result: AvatarImage = new AvatarImage();
    result.data = response.data;
    result.mimeType = mimeType;
    return result;
  }
}
