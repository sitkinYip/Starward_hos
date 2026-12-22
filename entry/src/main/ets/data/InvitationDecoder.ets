import { ResolvedInvitation, InvitationSource, isInvitationCode } from '../business/Invitation';
import { isHomeLetterId } from '../business/HomeLetter';
import { GameFailure } from '../business/Models';
import { JsonReader } from './JsonReader';

function contractFailure(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '邀请配置无效，请重新获取邀请卡。');
}

const reader: JsonReader = new JsonReader(contractFailure);

function policy(value: Object): InvitationSource {
  return reader.oneOf(value, ['cloud', 'link', 'off']) as InvitationSource;
}

export function decodeInvitation(body: string, code: string): ResolvedInvitation {
  const source: Record<string, Object> = reader.parse(body);
  const account: string = reader.text(source['account'], false, 32);
  const assignmentId: string = reader.text(source['assignmentId'], false, 100);
  const letterId: string = reader.text(source['letterId'], false, 100);
  if (!isInvitationCode(code) || reader.text(source['code'], true) !== code || (account && !/^[a-z0-9][a-z0-9._-]{2,31}$/.test(account)) ||
    (assignmentId && !isHomeLetterId(assignmentId)) || (letterId && !isHomeLetterId(letterId))) {
    throw contractFailure();
  }
  const sources: Record<string, Object> = reader.record(source['fieldSources']);
  if (Object.keys(sources).length !== 9) { throw contractFailure(); }
  for (const key of ['theme', 'to', 'title', 'note', 'meta', 'cta']) { policy(sources[key]); }
  return {
    account, assignmentId, letterId,
    revision: reader.integer(source['revision'], Number.MAX_SAFE_INTEGER, 1),
    loginRevision: reader.integer(source['loginRevision'], Number.MAX_SAFE_INTEGER, 1),
    accountSource: policy(sources['account']),
    assignmentSource: policy(sources['assignmentId']),
    letterSource: policy(sources['letterId'])
  };
}
