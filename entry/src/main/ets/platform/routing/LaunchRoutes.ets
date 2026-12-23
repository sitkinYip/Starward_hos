import { widgetFormId, widgetTargetId } from '../../business/WidgetSnapshot';
import { DeferredInviteLink } from './DeferredInviteLink';
import { isLaunchOnlyInvite, NfcInvite, parseNfcInvite } from './NfcInviteParser';

export const PUSH_OPEN_ACTION: string = 'com.sitkin.starward.action.PUSH_OPEN';

export type WidgetRouteKind = 'login' | 'journey' | 'assignment' | 'rewards' | 'inbox' | 'passport' | 'progress' | 'milestone';

export class WidgetRoute {
  readonly kind: WidgetRouteKind;
  readonly target: string;

  constructor(kind: WidgetRouteKind, target: string) {
    this.kind = kind;
    this.target = target;
  }
}

function parseWidgetRoute(params: Object | undefined): WidgetRoute | null {
  if (typeof params !== 'string' || params.length > 256) { return null; }
  try {
    const value: Record<string, Object> = JSON.parse(params) as Record<string, Object>;
    if (Object.keys(value).length !== 2 || value['starwardWidgetVersion'] !== '1') { return null; }
    const intent: Object = value['intent'];
    if (typeof intent !== 'string') { return null; }
    switch (intent) {
      case 'login':
      case 'journey':
      case 'rewards':
      case 'inbox':
      case 'milestone':
      case 'passport':
        return new WidgetRoute(intent, '');
    }
    const parts: string[] = intent.split(':');
    const kind: string = parts[0];
    if (parts.length !== 2 || (kind !== 'assignment' && kind !== 'progress') ||
      !widgetTargetId(parts[1], kind === 'progress')) { return null; }
    return new WidgetRoute(kind, parts[1]);
  } catch {
    return null;
  }
}

export class PushRoute {
  readonly kind: string;
  readonly eventId: string;
  readonly profileId: string;
  readonly target: string;

  constructor(kind: string, eventId: string, profileId: string, target: string) {
    this.kind = kind;
    this.eventId = eventId;
    this.profileId = profileId;
    this.target = target;
  }
}

// Only the app process holds launch intents. An invitation is handed off once, including on cold start.
export class LaunchRoutes {
  static pending: string = '';
  static readonly deferred: DeferredInviteLink = new DeferredInviteLink();
  private static invite: NfcInvite | null = null;
  private static inviteConflict: boolean = false;
  private static listeners: Set<(id: string) => void> = new Set();
  private static push: PushRoute | null = null;
  private static widget: WidgetRoute | null = null;
  private static processed: string[] = [];

  static receiveInvite(uri: string): boolean {
    const invite: NfcInvite | null = parseNfcInvite(uri);
    if (invite === null) { return false; }
    if (isLaunchOnlyInvite(invite)) {
      LaunchRoutes.deferred.supersede();
      return true;
    }
    LaunchRoutes.clearPending();
    if (LaunchRoutes.invite === null) { LaunchRoutes.invite = invite; }
    else if (LaunchRoutes.invite.account !== invite.account || LaunchRoutes.invite.assignmentId !== invite.assignmentId ||
      LaunchRoutes.invite.code !== invite.code || LaunchRoutes.invite.letterId !== invite.letterId ||
      LaunchRoutes.invite.loginRevision !== invite.loginRevision ||
      LaunchRoutes.invite.initialPassword !== invite.initialPassword) { LaunchRoutes.inviteConflict = true; }
    LaunchRoutes.notify('');
    return true;
  }

  static takeInvite(): NfcInvite | null {
    const invite: NfcInvite | null = LaunchRoutes.invite;
    LaunchRoutes.invite = null;
    return invite;
  }

  static takeInviteConflict(): boolean {
    const conflict: boolean = LaunchRoutes.inviteConflict;
    LaunchRoutes.inviteConflict = false;
    return conflict;
  }

  static focusInviteAssignment(paths: NavPathStack, selectedId: string, target: string, animated: boolean): boolean {
    const index: number = paths.getAllPathName().lastIndexOf('assignment');
    if (selectedId !== target || index < 0) { return false; }
    if (index !== paths.size() - 1) { paths.popToIndex(index, animated); }
    return true;
  }

  private static notify(id: string): void {
    LaunchRoutes.deferred.supersede();
    LaunchRoutes.listeners.forEach((listener: (id: string) => void) => listener(id));
  }

  private static notifyOrdinary(id: string): void {
    if (LaunchRoutes.invite !== null) { LaunchRoutes.clearPending(); }
    LaunchRoutes.notify(id);
  }

  static receive(uri: string): boolean {
    const match: RegExpMatchArray | null = uri.match(/^starward:\/\/assignment\/([A-Za-z0-9_-]{1,100})$/);
    if (match === null) {
      return false;
    }
    const id: string = match[1];
    LaunchRoutes.pending = id;
    LaunchRoutes.push = null;
    LaunchRoutes.widget = null;
    LaunchRoutes.notifyOrdinary(id);
    return true;
  }

  static receivePush(action: string, parameters?: Record<string, Object>): boolean {
    if (action !== PUSH_OPEN_ACTION || parameters === undefined || parameters['starwardPushVersion'] !== '1') {
      return false;
    }
    const kind: Object = parameters['starwardPushKind'];
    const event: Object = parameters['starwardPushEventId'];
    const profile: Object = parameters['starwardPushProfileId'];
    const target: Object = parameters['starwardPushTargetId'];
    if ((kind !== 'inbox' && kind !== 'assignment' && kind !== 'progress' && kind !== 'home_letter') || typeof event !== 'string' ||
      !/^[A-Za-z0-9_-]{1,100}$/.test(event as string) || typeof profile !== 'string' ||
      !/^[A-Za-z0-9_-]{16,64}$/.test(profile as string) || (kind !== 'inbox' &&
      (typeof target !== 'string' || !/^[A-Za-z0-9_-]{1,100}$/.test(target as string)))) { return false; }
    if (kind === 'progress' && !/^[a-z0-9]{15}$/.test(target as string)) { return false; }
    const route: PushRoute = new PushRoute(kind as string, event as string, profile as string,
      kind !== 'inbox' ? target as string : '');
    if (LaunchRoutes.processed.includes(LaunchRoutes.key(route)) ||
      (LaunchRoutes.push !== null && LaunchRoutes.key(LaunchRoutes.push) === LaunchRoutes.key(route))) { return false; }
    LaunchRoutes.pending = '';
    LaunchRoutes.push = route;
    LaunchRoutes.widget = null;
    LaunchRoutes.notifyOrdinary('');
    return true;
  }

  static nextPush(): PushRoute | null { return LaunchRoutes.push; }

  static receiveWidget(formId: Object | undefined, params: Object | undefined): boolean {
    if (widgetFormId(formId).length === 0) { return false; }
    const route: WidgetRoute | null = parseWidgetRoute(params);
    if (route === null) { return false; }
    LaunchRoutes.pending = '';
    LaunchRoutes.push = null;
    LaunchRoutes.widget = route.kind === 'milestone' ? new WidgetRoute('milestone', widgetFormId(formId)) : route;
    LaunchRoutes.notifyOrdinary('');
    return true;
  }

  static nextWidget(): WidgetRoute | null { return LaunchRoutes.widget; }

  static consumeWidget(route: WidgetRoute): boolean {
    if (LaunchRoutes.widget !== route) { return false; }
    LaunchRoutes.widget = null;
    return true;
  }

  static consumePush(route: PushRoute): boolean {
    if (LaunchRoutes.push !== route) { return false; }
    LaunchRoutes.push = null;
    LaunchRoutes.processed.push(LaunchRoutes.key(route));
    if (LaunchRoutes.processed.length > 32) { LaunchRoutes.processed.shift(); }
    return true;
  }

  private static key(route: PushRoute): string { return route.profileId + ':' + route.eventId; }

  static take(): string {
    const value: string = LaunchRoutes.pending;
    LaunchRoutes.pending = '';
    return value;
  }

  static clearPending(): void {
    LaunchRoutes.pending = '';
    LaunchRoutes.push = null;
    LaunchRoutes.widget = null;
  }

  static clear(): void {
    LaunchRoutes.clearPending();
    LaunchRoutes.invite = null;
    LaunchRoutes.inviteConflict = false;
    LaunchRoutes.processed = [];
  }

  static subscribe(listener: (id: string) => void): void {
    LaunchRoutes.listeners.add(listener);
  }

  static unsubscribe(listener: (id: string) => void): void {
    LaunchRoutes.listeners.delete(listener);
  }
}
