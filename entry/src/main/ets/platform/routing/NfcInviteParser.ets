import { utf8Length } from '../../business/Models';
import { isInvitationCode } from '../../business/Invitation';
import { isHomeLetterId } from '../../business/HomeLetter';

export const INVITE_ORIGINS: ReadonlyArray<string> = ['https://starward.sitkin.top', 'https://starward.sitkin.cn'];

/** A cloud card's password may only be used after resolving a matching account. */
export interface NfcInvite {
  code: string;
  loginRevision: number;
  letterId: string;
  account: string;
  initialPassword: string;
  assignmentId: string;
}

export function isLaunchOnlyInvite(invite: NfcInvite): boolean {
  return !invite.account && !invite.assignmentId && !invite.code && !invite.letterId;
}

function validText(value: string): boolean {
  for (let i: number = 0; i < value.length; i++) {
    const unit: number = value.charCodeAt(i);
    if (unit < 0x20 || (unit >= 0x7f && unit <= 0x9f)) { return false; }
    if (unit >= 0xd800 && unit <= 0xdbff) {
      const low: number = value.charCodeAt(++i);
      if (!(low >= 0xdc00 && low <= 0xdfff)) { return false; }
    } else if (unit >= 0xdc00 && unit <= 0xdfff) { return false; }
  }
  return true;
}

/** Validate the literal authority and path before decoding individual query components. */
export function parseNfcInvite(uri: string, origins: string | ReadonlyArray<string> = INVITE_ORIGINS): NfcInvite | null {
  if (uri.length > 2048 || uri.includes(' ') || uri.includes('\\') || !validText(uri)) { return null; }
  const deepLink = uri.match(/^starward:\/\/invite\/?\?([^#]*)$/i);
  let query: string;
  if (deepLink !== null) {
    query = deepLink[1];
  } else {
    const parts = uri.match(/^https:\/\/([a-z0-9.-]+)(?::443)?(\/[^?#]*)\?([^#]*)$/i);
    if (parts === null || parts[2] !== '/nfc/invite') { return null; }
    const origin: string = 'https://' + parts[1].toLowerCase();
    if (typeof origins === 'string' ? origins !== origin : !origins.includes(origin)) { return null; }
    query = parts[3];
  }

  const pairs: string[] = query.split('&');
  if (pairs.length > 7) { return null; }
  const fields: Map<string, string> = new Map();
  try {
    for (const pair of pairs) {
      const equals: number = pair.indexOf('=');
      if (equals <= 0) { return null; }
      const key: string = pair.slice(0, equals);
      if (!['v', 'account', 'initialPassword', 'assignmentId', 'letterId', 'code', 'loginRevision'].includes(key) || fields.has(key)) {
        return null;
      }
      const value: string = decodeURIComponent(pair.slice(equals + 1));
      if (!value || !validText(value)) { return null; }
      fields.set(key, value);
    }
  } catch {
    return null;
  }
  const account: string = (fields.get('account') ?? '').trim().toLowerCase();
  const password: string = fields.get('initialPassword') ?? '';
  const assignmentId: string = fields.get('assignmentId') ?? '';
  const code: string = fields.get('code') ?? '';
  const letterId: string = fields.get('letterId') ?? '';
  if ((code && !isInvitationCode(code)) || (letterId && !isHomeLetterId(letterId))) { return null; }
  if (fields.get('v') !== '1') { return null; }
  if (fields.has('account') && !/^[a-z0-9][a-z0-9._-]{2,31}$/.test(account)) { return null; }
  if (password.length > 0 && ((!account && !code) || password.length < 10 || password.length > 71 ||
    utf8Length(password) > 72)) { return null; }
  if (assignmentId.length > 0 && !/^[A-Za-z0-9_-]{1,100}$/.test(assignmentId)) { return null; }
  const version: string = fields.get('loginRevision') ?? '';
  if (version && (!code || !password || !/^[1-9][0-9]{0,15}$/.test(version) || !Number.isSafeInteger(Number(version)))) {
    return null;
  }
  const loginRevision: number = version ? Number(version) : 0;
  return { account, initialPassword: code && !version ? '' : password, assignmentId, code, letterId, loginRevision };
}
