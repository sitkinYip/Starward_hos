import { GameFailure, isPlayerSessionFailure } from '../../business/Models';

export const SESSION_REQUEST_FAILURE_MESSAGE: string = '请求失败，请稍后重试。';

/** 玩家回源比具体内容读取更严格，失去玩家记录等同于会话失效。 */
export function isFatalPlayerReadFailure(error: Object): boolean {
  return isPlayerSessionFailure(error) || (error instanceof GameFailure &&
    (error.status === 403 || error.status === 404 || error.status === 410 || error.code === 'SESSION_OFFLINE'));
}
