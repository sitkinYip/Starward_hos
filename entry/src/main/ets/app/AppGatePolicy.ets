import { AssignmentDetail } from '../business/Models';

/** 主页、护照和设置壳沿用同一个隐私及会话门禁。 */
export function isHomeGateActive(privacyAllowed: boolean, gate: string): boolean {
  return privacyAllowed && gate === 'home';
}

/** 由已挂载的主页发出的场次与剧情意图只额外拦截改密结果未确认。 */
export function isVerifiedHomeGate(gate: string, securityUnconfirmed: boolean): boolean {
  return gate === 'home' && !securityUnconfirmed;
}

/** 外部路由、进度订阅和账号级读取还需避开改密请求。 */
export function isSecureRouteReady(privacyAllowed: boolean, gate: string, securityBusy: boolean,
  securityUnconfirmed: boolean): boolean {
  return privacyAllowed && isVerifiedHomeGate(gate, securityUnconfirmed) && !securityBusy;
}

export function canSelectMainTab(index: number, securityUnconfirmed: boolean): boolean {
  return !securityUnconfirmed || (index !== 1 && index !== 2);
}

/** 改密结果未确认时仍可打开护照，用户需要从这里退出登录。 */
export function isProfileTabAccessible(homeActive: boolean, index: number, navigationDepth: number): boolean {
  return homeActive && index === 3 && navigationDepth === 0;
}

/** 允许根层提前启用聚合读取，实际发请求前由会话层校验登录门禁。 */
export function isLobbySyncReady(privacyAllowed: boolean, foreground: boolean, navigationDepth: number,
  transitioning: boolean, securityBusy: boolean, securityUnconfirmed: boolean): boolean {
  return privacyAllowed && foreground && navigationDepth === 0 && !transitioning && !securityBusy && !securityUnconfirmed;
}

export function hasJourneySession(secureRouteReady: boolean, playerId: string): boolean {
  return secureRouteReady && playerId.length > 0;
}

/** 主 Tab 可在后台保留当前阅读范围，实际轮询另行要求前台。 */
export function isMainTabsReadScope(journeySession: boolean, navigationDepth: number, transitioning: boolean,
  narrativeOpen: boolean): boolean {
  return journeySession && navigationDepth === 0 && !transitioning && !narrativeOpen;
}

export function isLobbyTabVisible(verifiedHome: boolean, foreground: boolean, index: number, navigationDepth: number,
  transitioning: boolean): boolean {
  return verifiedHome && foreground && index === 0 && navigationDepth === 0 && !transitioning;
}

export function isRewardsTabVisible(verifiedHome: boolean, foreground: boolean, index: number, navigationDepth: number,
  narrativeOpen: boolean): boolean {
  return verifiedHome && foreground && index === 1 && navigationDepth === 0 && !narrativeOpen;
}

export interface PushOnboardingGate {
  owner: string;
  foreground: boolean;
  permissionChecked: boolean;
  permissionBusy: boolean;
  privacyBusy: boolean;
  avatarCovered: boolean;
  avatarPicking: boolean;
  transitioning: boolean;
  assignmentShown: boolean;
  navigationDepth: number;
  pathDepth: number;
  narrativeOpen: boolean;
  activeNotificationId: string;
}

/** 同时检查实际栈和渲染所见深度，转场期间不消耗本机一次性引导。 */
export function isPushOnboardingEligible(scope: PushOnboardingGate): boolean {
  return scope.owner.length > 0 && scope.foreground && scope.permissionChecked && !scope.permissionBusy &&
    !scope.privacyBusy && !scope.avatarCovered && !scope.avatarPicking && !scope.transitioning &&
    !scope.assignmentShown && scope.navigationDepth === 0 && scope.pathDepth === 0 && !scope.narrativeOpen &&
    scope.activeNotificationId.length === 0;
}

export function isAssignmentDestinationActive(verifiedHome: boolean, foreground: boolean, shown: boolean,
  selectedId: string): boolean {
  return verifiedHome && foreground && shown && selectedId.length > 0;
}

/** 剧情覆盖时保留同账号同场次的授权，供目的页暂停和恢复媒体。 */
export function isAssignmentDestinationAuthorized(verifiedHome: boolean, selectedId: string, shownOrCovered: boolean,
  detail: AssignmentDetail, playerId: string): boolean {
  return verifiedHome && selectedId.length > 0 && shownOrCovered && detail.id === selectedId &&
    detail.player === playerId && detail.status !== 'cancelled';
}
