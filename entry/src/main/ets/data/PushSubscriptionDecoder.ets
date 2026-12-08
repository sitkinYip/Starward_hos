import { GameFailure } from '../business/Models';
import { JourneyPushSubscription, PERSONAL_JOURNEY_SCOPE } from '../business/PushSubscription';
import { JsonReader } from './JsonReader';

function invalid(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '通知订阅数据暂时无法确认，请重试。');
}

const reader: JsonReader = new JsonReader(invalid);

export function decodeJourneyPushSubscription(body: string): JourneyPushSubscription {
  const source: Record<string, Object> = reader.parse(body);
  const result: JourneyPushSubscription = new JourneyPushSubscription();
  result.subscribed = reader.bool(source['subscribed']);
  result.pushEnabled = reader.bool(source['pushEnabled']);
  result.revision = reader.integer(source['revision']);
  result.subscriptionApproved = reader.bool(source['subscriptionApproved']);
  if (source['scope'] !== PERSONAL_JOURNEY_SCOPE || (result.pushEnabled && !result.subscribed)) { throw invalid(); }
  return result;
}
