import { GameFailure } from './Models';

export type InvitationSource = 'cloud' | 'link' | 'off';

export interface InvitationTargets {
  account: string;
  assignmentId: string;
  letterId: string;
}

export interface ResolvedInvitation extends InvitationTargets {
  revision: number;
  loginRevision: number;
  accountSource: InvitationSource;
  assignmentSource: InvitationSource;
  letterSource: InvitationSource;
}

export function isInvitationCode(code: string): boolean {
  return /^[A-Za-z0-9_-]{6,32}$/.test(code);
}

function target(source: InvitationSource, local: string, effective: string): string {
  if (source === 'off' || !effective) { return ''; }
  if (source === 'link' && local !== effective) {
    throw new GameFailure('VALIDATION_ERROR', '邀请卡内容已变更，请重新获取链接。');
  }
  return effective;
}

export function resolveInviteTargets(local: InvitationTargets, current: ResolvedInvitation): InvitationTargets {
  return {
    account: target(current.accountSource, local.account, current.account),
    assignmentId: target(current.assignmentSource, local.assignmentId, current.assignmentId),
    letterId: target(current.letterSource, local.letterId, current.letterId)
  };
}

export function acceptsInvitePassword(localAccount: string, account: string, revision: number,
  currentRevision: number): boolean {
  return !!account && (!localAccount || localAccount === account) && revision > 0 && revision === currentRevision;
}
