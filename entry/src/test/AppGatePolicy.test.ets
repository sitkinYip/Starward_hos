import { describe, expect, it } from '@ohos/hypium';
import { canSelectMainTab, hasJourneySession, isAssignmentDestinationActive, isAssignmentDestinationAuthorized,
  isHomeGateActive, isLobbySyncReady, isLobbyTabVisible, isMainTabsReadScope, isProfileTabAccessible,
  isPushOnboardingEligible, isRewardsTabVisible, isSecureRouteReady, isVerifiedHomeGate, PushOnboardingGate } from
  '../main/ets/app/AppGatePolicy';
import { AssignmentDetail } from '../main/ets/business/Models';

function onboardingGate(owner: string = 'player'): PushOnboardingGate {
  return {
    owner, foreground: true, permissionChecked: true, permissionBusy: false, privacyBusy: false, avatarCovered: false,
    avatarPicking: false, transitioning: false, assignmentShown: false, navigationDepth: 0, pathDepth: 0,
    narrativeOpen: false, activeNotificationId: ''
  };
}

export default function appGatePolicyTests(): void {
  describe('AppGatePolicy', () => {
    it('keepsPassportAvailableToSignOutWhileSecurityIsUnconfirmed', 0, () => {
      const home: boolean = isHomeGateActive(true, 'home');
      const secure: boolean = isSecureRouteReady(true, 'home', false, true);
      expect(isProfileTabAccessible(home, 3, 0)).assertTrue();
      expect(canSelectMainTab(3, true)).assertTrue();
      expect(canSelectMainTab(1, true)).assertFalse();
      expect(canSelectMainTab(2, true)).assertFalse();
      expect(secure).assertFalse();
      expect(isVerifiedHomeGate('home', true)).assertFalse();
      expect(hasJourneySession(secure, 'player')).assertFalse();
    });

    it('blocksPrivateScopesWhenHostedPrivacyIsPending', 0, () => {
      const home: boolean = isHomeGateActive(false, 'home');
      const secure: boolean = isSecureRouteReady(false, 'home', false, false);
      expect(home).assertFalse();
      expect(isProfileTabAccessible(home, 3, 0)).assertFalse();
      expect(isLobbySyncReady(false, true, 0, false, false, false)).assertFalse();
      expect(secure).assertFalse();
      expect(isAssignmentDestinationActive(home, true, true, 'assignment')).assertFalse();
      expect(isAssignmentDestinationAuthorized(home, 'assignment', true, new AssignmentDetail(), 'player')).assertFalse();
      expect(isPushOnboardingEligible(onboardingGate(secure ? 'player' : ''))).assertFalse();
    });

    it('requiresHomeAndIdleSecurityForAccountRoutes', 0, () => {
      expect(isSecureRouteReady(true, 'home', false, false)).assertTrue();
      expect(isSecureRouteReady(true, 'home', true, false)).assertFalse();
      expect(isSecureRouteReady(true, 'password', false, false)).assertFalse();
      expect(hasJourneySession(true, '')).assertFalse();
      expect(hasJourneySession(true, 'player')).assertTrue();
    });

    it('gatesPollingAndTabVisibilityByForegroundAndDepth', 0, () => {
      expect(isLobbySyncReady(true, true, 0, false, false, false)).assertTrue();
      expect(isLobbySyncReady(true, false, 0, false, false, false)).assertFalse();
      expect(isLobbySyncReady(true, true, 1, false, false, false)).assertFalse();
      expect(isLobbySyncReady(true, true, 0, true, false, false)).assertFalse();
      expect(isMainTabsReadScope(true, 0, false, false)).assertTrue();
      expect(isMainTabsReadScope(true, 0, false, true)).assertFalse();
      expect(isMainTabsReadScope(true, 1, false, false)).assertFalse();
      expect(isLobbyTabVisible(true, false, 0, 0, false)).assertFalse();
      expect(isRewardsTabVisible(true, true, 1, 0, true)).assertFalse();
      expect(isProfileTabAccessible(true, 3, 1)).assertFalse();
    });

    it('requiresIdleForegroundAndBothDepthsAtRootForOnboarding', 0, () => {
      const gate: PushOnboardingGate = onboardingGate();
      expect(isPushOnboardingEligible(gate)).assertTrue();
      gate.foreground = false;
      expect(isPushOnboardingEligible(gate)).assertFalse();
      gate.foreground = true;
      gate.pathDepth = 1;
      expect(isPushOnboardingEligible(gate)).assertFalse();
      gate.pathDepth = 0;
      gate.navigationDepth = 1;
      expect(isPushOnboardingEligible(gate)).assertFalse();
      gate.navigationDepth = 0;
      gate.transitioning = true;
      expect(isPushOnboardingEligible(gate)).assertFalse();
      gate.transitioning = false;
      gate.permissionChecked = false;
      expect(isPushOnboardingEligible(gate)).assertFalse();
    });

    it('distinguishesAssignmentVisibilityFromOwnerAuthorization', 0, () => {
      const detail: AssignmentDetail = new AssignmentDetail();
      detail.id = 'assignment';
      detail.player = 'player';
      detail.status = 'active';
      expect(isAssignmentDestinationActive(true, true, true, detail.id)).assertTrue();
      expect(isAssignmentDestinationActive(true, false, true, detail.id)).assertFalse();
      expect(isAssignmentDestinationActive(true, true, false, detail.id)).assertFalse();
      expect(isAssignmentDestinationAuthorized(true, detail.id, true, detail, 'player')).assertTrue();
      expect(isAssignmentDestinationAuthorized(true, detail.id, false, detail, 'player')).assertFalse();
      expect(isAssignmentDestinationAuthorized(true, 'other', true, detail, 'player')).assertFalse();
      expect(isAssignmentDestinationAuthorized(true, detail.id, true, detail, 'other')).assertFalse();
      detail.status = 'cancelled';
      expect(isAssignmentDestinationAuthorized(true, detail.id, true, detail, 'player')).assertFalse();
    });
  });
}
