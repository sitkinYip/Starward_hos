import { GameRepository } from '../../business/GameRepository';
import { AssignmentDetail, GameFailure, Player, isPlayerSessionFailure } from '../../business/Models';
import { ProgressWatchDetail } from '../../business/ProgressWatch';
import { eligibleWidgetWatch } from '../../business/WidgetSnapshot';
import { WidgetRoute } from '../../platform/routing/LaunchRoutes';
import { isFatalPlayerReadFailure } from '../session/SessionFailures';
import { WidgetSync, widgetResourceUnavailable } from '../WidgetSync';

export interface WidgetRouteContext {
  owner: () => string;
  playerId: () => string;
  acceptPlayer: (player: Player) => void;
  rejectPlayerSession: (error: Object) => void;
  widgets: () => WidgetSync | null;
  serverOffset: () => number;
}

export class WidgetRouteResolver {
  private readonly repository: GameRepository;
  private readonly context: WidgetRouteContext;

  constructor(repository: GameRepository, context: WidgetRouteContext) {
    this.repository = repository;
    this.context = context;
  }

  async confirm(route: WidgetRoute): Promise<boolean> {
    const owner: string = this.context.owner();
    if (owner.length === 0) { return false; }
    let checkingPlayer: boolean = true;
    try {
      const player: Player = await this.repository.me();
      if (this.context.owner() !== owner || player.id !== this.context.playerId()) { return false; }
      this.context.acceptPlayer(player);
      if (this.context.owner() !== owner) { return false; }
      checkingPlayer = false;
      if (route.kind === 'assignment') {
        const detail: AssignmentDetail = await this.repository.assignment(route.target);
        if (this.context.owner() !== owner) { return false; }
        if (detail.id !== route.target || detail.player !== player.id || detail.status === 'cancelled') {
          throw new GameFailure('WIDGET_TARGET_UNAVAILABLE', '场次当前不可用。', 404);
        }
        this.context.widgets()?.acceptAssignment(detail, this.context.serverOffset());
      } else if (route.kind === 'progress') {
        if (this.repository.progressWatch === undefined) {
          throw new GameFailure('WIDGET_TARGET_UNAVAILABLE', '该场次的进度授权已失效。', 404);
        }
        const observation: number = this.context.widgets()?.beginWatchRead() ?? 0;
        const detail: ProgressWatchDetail = await this.repository.progressWatch(route.target);
        if (this.context.owner() !== owner) { return false; }
        if (detail.watch.id !== route.target || !eligibleWidgetWatch(detail.watch, Date.now())) {
          throw new GameFailure('WIDGET_TARGET_UNAVAILABLE', '该场次的进度授权已失效。', 404);
        }
        this.context.widgets()?.observeWatchDetail(observation, detail);
      }
      return true;
    } catch (error) {
      if (this.context.owner() !== owner) { return false; }
      if (isPlayerSessionFailure(error as Object) || (checkingPlayer && isFatalPlayerReadFailure(error as Object))) {
        this.context.rejectPlayerSession(error as Object);
        return false;
      }
      if (widgetResourceUnavailable(error as Object)) {
        if (route.kind === 'assignment') { this.context.widgets()?.removeAssignment(route.target); }
        const widgets: WidgetSync | null = this.context.widgets();
        if (route.kind === 'progress' && widgets !== null) {
          widgets.observeWatchLoss(widgets.beginWatchRead(), route.target);
        }
      }
      throw error as Error;
    }
  }
}
