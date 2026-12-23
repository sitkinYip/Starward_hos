import { describe, expect, it } from '@ohos/hypium';
import { AssignmentDetail, GameFailure, Player } from '../main/ets/business/Models';
import { ProgressWatchDetail } from '../main/ets/business/ProgressWatch';
import { MockGameRepository } from '../main/ets/data/MockGameRepository';
import { WidgetRouteResolver } from '../main/ets/features/widgets/WidgetRouteResolver';
import { WidgetRoute } from '../main/ets/platform/routing/LaunchRoutes';

const ASSIGNMENT: WidgetRoute = new WidgetRoute('assignment', 'assignment1');
const PROGRESS: WidgetRoute = new WidgetRoute('progress', 'progresswatch01');

class RouteRepository extends MockGameRepository {
  readonly verifiedPlayer: Player = new Player();
  readonly detail: AssignmentDetail = new AssignmentDetail();
  readonly watch: ProgressWatchDetail = new ProgressWatchDetail();
  playerReads: number = 0;
  targetReads: number = 0;
  playerFailure: GameFailure | null = null;
  assignmentFailure: GameFailure | null = null;
  beforeTargetReturns: () => void = () => {};

  constructor() {
    super(0);
    this.verifiedPlayer.id = 'playeralice';
    this.detail.id = ASSIGNMENT.target;
    this.detail.player = this.verifiedPlayer.id;
    this.watch.watch.id = PROGRESS.target;
    this.watch.watch.subscribed = true;
    this.watch.watch.expiresAt = new Date(Date.now() + 60000).toISOString();
  }

  async me(): Promise<Player> {
    this.playerReads++;
    if (this.playerFailure !== null) { throw this.playerFailure; }
    return this.verifiedPlayer;
  }

  async assignment(_id: string): Promise<AssignmentDetail> {
    this.targetReads++;
    this.beforeTargetReturns();
    if (this.assignmentFailure !== null) { throw this.assignmentFailure; }
    return this.detail;
  }

  async progressWatch(_id: string): Promise<ProgressWatchDetail> {
    this.targetReads++;
    return this.watch;
  }
}

class RouteFixture {
  readonly repository: RouteRepository = new RouteRepository();
  readonly resolver: WidgetRouteResolver;
  owner: string = '1:playeralice';
  readonly playerId: string = 'playeralice';
  accepted: number = 0;
  rejected: number = 0;

  constructor() {
    this.resolver = new WidgetRouteResolver(this.repository, {
      owner: () => this.owner, playerId: () => this.playerId,
      acceptPlayer: (player: Player) => {
        this.accepted++;
        if (player.mustChangePassword) { this.owner = ''; }
      },
      rejectPlayerSession: (_error: Object) => { this.rejected++; this.owner = ''; },
      widgets: () => null, serverOffset: () => 0
    });
  }
}

async function routeFailure(resolver: WidgetRouteResolver, route: WidgetRoute): Promise<GameFailure | null> {
  try {
    await resolver.confirm(route);
    return null;
  } catch (error) {
    return error instanceof GameFailure ? error : null;
  }
}

export default function widgetRouteResolverTests(): void {
  describe('WidgetRouteResolver', () => {
    it('confirmsThePlayerBeforeResolvingALocalMilestoneForm', 0, async () => {
      const fixture = new RouteFixture();
      const form = new WidgetRoute('milestone', '45678');
      expect(await fixture.resolver.confirm(form)).assertTrue();
      expect(fixture.repository.playerReads).assertEqual(1);
      expect(fixture.repository.targetReads).assertEqual(0);
      fixture.repository.verifiedPlayer.mustChangePassword = true;
      expect(await fixture.resolver.confirm(form)).assertFalse();
      expect(await fixture.resolver.confirm(form)).assertFalse();
      expect(fixture.repository.playerReads).assertEqual(2);
    });

    it('confirmsAssignmentAndCurrentProgressGrantWithReadOnlyChecks', 0, async () => {
      const fixture: RouteFixture = new RouteFixture();
      expect(await fixture.resolver.confirm(ASSIGNMENT)).assertTrue();
      expect(await fixture.resolver.confirm(PROGRESS)).assertTrue();
      expect(fixture.repository.playerReads).assertEqual(2);
      expect(fixture.repository.targetReads).assertEqual(2);
      expect(fixture.accepted).assertEqual(2);
      expect(fixture.rejected).assertEqual(0);
    });

    it('rejectsMissingMismatchedOrPasswordGatedAccountsBeforeAnyTargetRead', 0, async () => {
      const fixture: RouteFixture = new RouteFixture();
      fixture.owner = '';
      expect(await fixture.resolver.confirm(ASSIGNMENT)).assertFalse();
      expect(fixture.repository.playerReads).assertEqual(0);
      fixture.owner = '1:playeralice';
      fixture.repository.verifiedPlayer.id = 'another-player';
      expect(await fixture.resolver.confirm(ASSIGNMENT)).assertFalse();
      expect(fixture.accepted).assertEqual(0);
      fixture.repository.verifiedPlayer.id = fixture.playerId;
      fixture.repository.verifiedPlayer.mustChangePassword = true;
      expect(await fixture.resolver.confirm(ASSIGNMENT)).assertFalse();
      expect(fixture.repository.targetReads).assertEqual(0);
      expect(fixture.accepted).assertEqual(1);
    });

    it('rejectsWithdrawnForeignAndExpiredTargetsAsUnavailable', 0, async () => {
      const fixture: RouteFixture = new RouteFixture();
      fixture.repository.detail.status = 'cancelled';
      expect((await routeFailure(fixture.resolver, ASSIGNMENT))?.status).assertEqual(404);
      fixture.repository.detail.status = 'assigned';
      fixture.repository.detail.player = 'another-player';
      expect((await routeFailure(fixture.resolver, ASSIGNMENT))?.code).assertEqual('WIDGET_TARGET_UNAVAILABLE');
      fixture.repository.watch.watch.expiresAt = new Date(0).toISOString();
      expect((await routeFailure(fixture.resolver, PROGRESS))?.code).assertEqual('WIDGET_TARGET_UNAVAILABLE');
      expect(fixture.rejected).assertEqual(0);
    });

    it('keepsTarget404SeparateFromA404DuringPlayerConfirmation', 0, async () => {
      const fixture: RouteFixture = new RouteFixture();
      const failure: GameFailure = new GameFailure('NOT_FOUND', '资源已撤回', 404);
      fixture.repository.assignmentFailure = failure;
      expect((await routeFailure(fixture.resolver, ASSIGNMENT)) === failure).assertTrue();
      expect(fixture.rejected).assertEqual(0);
      fixture.repository.playerFailure = failure;
      expect(await fixture.resolver.confirm(ASSIGNMENT)).assertFalse();
      expect(fixture.rejected).assertEqual(1);
      expect(fixture.repository.targetReads).assertEqual(1);
    });

    it('discardsOldTargetFailuresAfterTheSamePlayerStartsANewSession', 0, async () => {
      const fixture: RouteFixture = new RouteFixture();
      fixture.repository.assignmentFailure = new GameFailure('UNAUTHORIZED', '旧请求凭据已失效', 401);
      fixture.repository.beforeTargetReturns = () => { fixture.owner = '2:playeralice'; };
      expect(await fixture.resolver.confirm(ASSIGNMENT)).assertFalse();
      expect(fixture.owner).assertEqual('2:playeralice');
      expect(fixture.rejected).assertEqual(0);
    });
  });
}
