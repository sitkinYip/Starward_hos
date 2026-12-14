import { AssignmentAtmosphereState } from '../AssignmentAtmosphereState';
import { StarwardCelebrationTone } from '../../ui/primitives/StarwardCelebrationBackdrop';

/** 应用导航持有场次代次，简介与答题共用同一个氛围和来信返回范围。 */
@ObservedV2
export class AssignmentRouteState {
  @Trace selectedId: string = '';
  @Trace assignmentDestinationRevision: number = 0;
  @Trace gameplayDestinationShown: boolean = false;
  @Trace gameplayTitleHidden: boolean = false;
  @Trace gameplayTitleCovered: boolean = false;
  @Trace celebrationTone: StarwardCelebrationTone = 'none';
  @Trace atmosphere: AssignmentAtmosphereState = new AssignmentAtmosphereState();
  @Trace briefViewportWidth: number = 0;
  @Trace briefViewportHeight: number = 0;
  @Trace briefViewportTop: number = 0;
  private gameplayJourneyBack: (() => boolean) | null = null;
  private briefJourneyBack: (() => boolean) | null = null;

  atmosphereOwner(playerId: string, revision: Object): string { return `${playerId}:${revision}`; }

  setGameplayJourneyBack(handler: (() => boolean) | null): void { this.gameplayJourneyBack = handler; }

  setBriefJourneyBack(handler: (() => boolean) | null): void { this.briefJourneyBack = handler; }

  handleJourneyBack(playing: boolean): boolean {
    if (!this.gameplayDestinationShown) { return false; }
    return (playing ? this.gameplayJourneyBack?.() : this.briefJourneyBack?.()) ?? false;
  }
}
