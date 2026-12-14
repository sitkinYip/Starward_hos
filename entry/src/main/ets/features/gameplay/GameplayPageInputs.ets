import { UIContext } from '@kit.ArkUI';
import { StarwardCelebrationTone } from '../../ui/primitives/StarwardCelebrationBackdrop';
import { StarwardModalBackdropState } from '../../ui/primitives/StarwardGlassBackdrop';
import { AssignmentAtmosphereState } from '../AssignmentAtmosphereState';
import { GameplayViewModel } from '../GameplayViewModel';
import { JourneyNotificationsViewModel } from '../JourneyNotificationsViewModel';

export type GameplaySheet = 'hint' | 'choice';

/** 页面装配层同步标量参数，控制器共用同一份窗口和覆盖状态。 */
@ObservedV2
export class GameplayPageInputs {
  @Trace foreground: boolean = true;
  @Trace playerId: string = '';
  @Trace atmosphereOwner: string = '';
  @Trace keyboardVisible: boolean = false;
  @Trace reducedMotion: boolean = true;
  @Trace narrativeCovered: boolean = false;
  @Trace accountCovered: boolean = false;
  @Trace minigameAccess: boolean = true;
  @Trace journeyPollingAllowed: boolean = false;
  @Trace displayFont: string = 'serif';
  @Trace bottomClearance: number = 24;
  @Trace statusInset: number = 0;
  @Trace leftInset: number = 0;
  @Trace rightInset: number = 0;
  @Trace windowHeight: number = 0;
  @Trace viewportWidth: number = 0;
  @Trace viewportTop: number = 0;
  @Trace viewportHeight: number = 0;

  measureViewport(area: Area): void {
    const width: number = Number(area.width);
    const top: number = Number(area.globalPosition.y);
    const height: number = Number(area.height);
    if (Number.isFinite(width) && width > 0 && width !== this.viewportWidth) { this.viewportWidth = width; }
    if (Number.isFinite(top) && top >= 0 && top !== this.viewportTop) { this.viewportTop = top; }
    if (Number.isFinite(height) && height > 0 && height !== this.viewportHeight) { this.viewportHeight = height; }
  }
}

/** 通过页面读取当前实例，异步回调始终使用最新的页面参数。 */
export interface GameplayPageSources {
  play: () => GameplayViewModel;
  journey: () => JourneyNotificationsViewModel;
  atmosphere: () => AssignmentAtmosphereState;
  uiContext: () => UIContext;
  modalBackdrop: () => StarwardModalBackdropState;
  openNarrative: (assignmentId: string, contentId: string) => void;
  openNarrativeClue: (assignmentId: string, clueId: string, contentId: string) => boolean;
  openJourneyLink: (href: string) => boolean;
  celebrationBackdropChanged: (tone: StarwardCelebrationTone) => void;
  profilePollingChanged: (active: boolean) => void;
}
