import { url } from '@kit.ArkTS';
import { AppEnvironment } from '../AppEnvironment';

export const REMOTE_MEDIA_WEB_ORIGIN: string = 'https://sitkin.top/';
const FIXTURE_ORIGIN: string = 'https://127.0.0.1:18443';

export interface RemoteMediaPolicy {
  readonly allowPublicIp: boolean;
  readonly requireFixtureProbe: boolean;
  readonly allowsFixturePath: (path: string) => boolean;
  readonly maxHostnameLength?: number;
  readonly fixedTimeoutMs?: number;
}

export function remoteMediaTimeoutMs(policy: RemoteMediaPolicy): number {
  return policy.fixedTimeoutMs ?? AppEnvironment.timeoutMs;
}

export class RemoteMediaTarget {
  readonly href: string;
  readonly caData?: string;

  constructor(href: string, caData?: string) { this.href = href; this.caData = caData; }
}

export function remoteMediaFixtureCa(source: string, policy: RemoteMediaPolicy): string | undefined {
  if (AppEnvironment.endpoint === FIXTURE_ORIGIN && AppEnvironment.configurationError === '' &&
    AppEnvironment.caData.length > 0 && (!policy.requireFixtureProbe || AppEnvironment.probeTls) &&
    source.startsWith(FIXTURE_ORIGIN) && policy.allowsFixturePath(source.slice(FIXTURE_ORIGIN.length))) {
    return AppEnvironment.caData;
  }
  return undefined;
}

function publicIpv4(address: string): boolean {
  const parts: string[] = address.split('.');
  if (parts.length !== 4) {
    return false;
  }
  const values: number[] = [];
  for (const part of parts) {
    if (!/^(0|[1-9][0-9]{0,2})$/.test(part)) {
      return false;
    }
    const value: number = Number(part);
    if (value > 255) {
      return false;
    }
    values.push(value);
  }
  const first: number = values[0];
  const second: number = values[1];
  const third: number = values[2];
  return first !== 0 && first !== 10 && first !== 127 && first < 224 &&
    !(first === 100 && second >= 64 && second <= 127) &&
    !(first === 169 && second === 254) &&
    !(first === 172 && second >= 16 && second <= 31) &&
    !(first === 192 && (second === 168 || (second === 0 && (third === 0 || third === 2)) ||
      (second === 88 && third === 99))) &&
    !(first === 198 && (second === 18 || second === 19 || (second === 51 && third === 100))) &&
    !(first === 203 && second === 0 && third === 113);
}

function publicAddress(address: string): boolean {
  if (address.indexOf(':') < 0) {
    return publicIpv4(address);
  }
  // 仅接受普通全球单播 IPv6 地址。
  if (!/^[0-9a-f:]+$/i.test(address)) {
    return false;
  }
  const sides: string[] = address.toLowerCase().split('::');
  if (sides.length > 2) {
    return false;
  }
  const left: string[] = sides[0] === '' ? [] : sides[0].split(':');
  const right: string[] = sides.length === 1 || sides[1] === '' ? [] : sides[1].split(':');
  const groups: string[] = left.concat(right);
  if ((sides.length === 1 && groups.length !== 8) || (sides.length === 2 && groups.length >= 8)) {
    return false;
  }
  for (const group of groups) {
    if (!/^[0-9a-f]{1,4}$/.test(group)) {
      return false;
    }
  }
  const first: number = left.length === 0 ? 0 : parseInt(left[0], 16);
  const second: number = left.length < 2 ? 0 : parseInt(left[1], 16);
  return first >= 0x2000 && first <= 0x3fff && first !== 0x2002 && first !== 0x3fff &&
    !(first === 0x2001 && (second < 0x0200 || second === 0x0db8));
}

function publicHost(host: string, policy: RemoteMediaPolicy): boolean {
  if (host.indexOf(':') >= 0 || /^[0-9.]+$/.test(host)) {
    return policy.allowPublicIp && publicAddress(host.replace(/^\[/, '').replace(/\]$/, ''));
  }
  return host.length <= (policy.maxHostnameLength ?? 253) &&
    /^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/.test(host) &&
    !/\.[0-9]+$/.test(host) && !/\.(localhost|local|localdomain|internal|lan|home|test|invalid|onion)$/.test(host) &&
    host !== 'home.arpa' && !host.endsWith('.home.arpa');
}

export function resolveRemoteMediaTarget(source: string, policy: RemoteMediaPolicy): RemoteMediaTarget | undefined {
  if (source.length === 0 || source.length > 8192 || /[\s\\\u0000-\u001f\u007f]/.test(source)) { return undefined; }
  const caData: string | undefined = remoteMediaFixtureCa(source, policy);
  if (caData !== undefined) { return new RemoteMediaTarget(source, caData); }
  if ((!/^https:\/\//i.test(source) && (!source.startsWith('/') || source.startsWith('//'))) ||
    /^https:\/\/[^/?#]*@/i.test(source)) { return undefined; }
  try {
    const target: url.URL = url.URL.parseURL(source, REMOTE_MEDIA_WEB_ORIGIN);
    const host: string = target.hostname.toLowerCase().replace(/\.$/, '');
    if (target.protocol !== 'https:' || target.username !== '' || target.password !== '' ||
      (target.port !== '' && target.port !== '443') || !publicHost(host, policy)) { return undefined; }
    target.hash = '';
    return new RemoteMediaTarget(target.href);
  } catch {
    return undefined;
  }
}
