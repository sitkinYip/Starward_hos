import { promptAction, UIContext } from '@kit.ArkUI';
import { describe, expect, it } from '@ohos/hypium';
import { decodeGameplay } from '../main/ets/data/GameplayDecoder';
import { UnavailableGameRepository } from '../main/ets/data/UnavailableGameRepository';
import { AssignmentAtmosphereState } from '../main/ets/features/AssignmentAtmosphereState';
import { GameplayViewModel } from '../main/ets/features/GameplayViewModel';
import { JourneyNotificationsViewModel } from '../main/ets/features/JourneyNotificationsViewModel';
import { CompletionNoticeRequest, GameplayDialogAction, GameplayDialogHost, RankDialogRequest } from
  '../main/ets/features/gameplay/GameplayDialogHost';
import { GameplayMediaController } from '../main/ets/features/gameplay/GameplayMediaController';
import { GameplayOverlayGate } from '../main/ets/features/gameplay/GameplayOverlayGate';
import { GameplayPageInputs, GameplayPageSources } from '../main/ets/features/gameplay/GameplayPageInputs';
import { clueDialogHeight } from '../main/ets/features/gameplay/GameplayScrollCoordinator';
import { FinaleStage, GameplayRankUp } from '../main/ets/features/gameplay/GameplayTypes';
import { StarwardCelebrationTone } from '../main/ets/ui/primitives/StarwardCelebrationBackdrop';
import { StarwardModalBackdropState } from '../main/ets/ui/primitives/StarwardGlassBackdrop';
import { GAMEPLAY_CHOICE_JSON, GAMEPLAY_COMPLETED_JSON } from './fixtures/GameplayFixture';

class RecordingDialogAction implements GameplayDialogAction {
  readonly openings: promptAction.CustomDialogOptions[] = [];
  readonly closures: number[] = [];
  failOpen: boolean = false;

  openCustomDialog(options: promptAction.CustomDialogOptions): Promise<number> {
    this.openings.push(options);
    return this.failOpen ? Promise.reject(new Error('Native open failed')) : Promise.resolve(this.openings.length);
  }

  closeCustomDialog(id: number): void { this.closures.push(id); }
}

class DialogFixture {
  readonly inputs: GameplayPageInputs = new GameplayPageInputs();
  readonly action: RecordingDialogAction = new RecordingDialogAction();
  readonly dialogs: GameplayDialogHost;
  readonly media: GameplayMediaController;
  readonly play: GameplayViewModel;
  readonly tones: StarwardCelebrationTone[] = [];
  builtNotice: CompletionNoticeRequest | null = null;
  builtRank: RankDialogRequest | null = null;
  builderDimensionCount: number = -1;

  constructor(completionStyle: string, stage: FinaleStage) {
    const repository = new UnavailableGameRepository('测试不发送请求');
    const play = new GameplayViewModel(repository);
    this.play = play;
    const snapshot = decodeGameplay(GAMEPLAY_COMPLETED_JSON);
    snapshot.presentation.completionStyle = completionStyle;
    play.bindOwner(snapshot.detail.player);
    play.snapshot = snapshot;
    play.visible = true;
    play.completionRevision = 1;
    play.finaleStage = stage;
    this.inputs.playerId = snapshot.detail.player;
    this.inputs.viewportWidth = 376;
    this.inputs.viewportHeight = 140;
    this.inputs.windowHeight = 800;
    this.inputs.statusInset = 30;
    this.inputs.bottomClearance = 48;
    this.inputs.keyboardVisible = true;

    const journey = new JourneyNotificationsViewModel(repository, () => {});
    const backdrop = new StarwardModalBackdropState();
    const sources: GameplayPageSources = {
      play: () => play, journey: () => journey,
      atmosphere: (): AssignmentAtmosphereState => { throw new Error('本用例不使用场次氛围'); },
      uiContext: () => new UIContext(),
      modalBackdrop: () => backdrop, openNarrative: () => {}, openNarrativeClue: () => false,
      openJourneyLink: () => false, celebrationBackdropChanged: (tone: StarwardCelebrationTone) => {
        this.tones.push(tone);
      }, profilePollingChanged: () => {}
    };
    const media = new GameplayMediaController(this.inputs, sources.play, {
      uiContext: sources.uiContext, questionMediaReady: () => false, sheetCurrent: () => false,
      setVideo: () => {}, whenQuiet: () => Promise.resolve(true)
    });
    this.media = media;
    const gate = new GameplayOverlayGate(this.inputs, sources.play, sources.journey, () => this.dialogs, media);
    this.dialogs = new GameplayDialogHost(this.inputs, sources, gate, media, {
      clue: () => {}, rank: (request: RankDialogRequest, ...dimensions: number[]) => {
        this.builtRank = request;
        this.builderDimensionCount = dimensions.length;
      }, completion: (request: CompletionNoticeRequest, ...dimensions: number[]) => {
        this.builtNotice = request;
        this.builderDimensionCount = dimensions.length;
      }
    }, {
      positionKey: () => media.imageOwner(), isClueCurrent: () => false, onClueReleased: () => {}
    }, () => this.action);
  }

  prepareRank(): void {
    this.play.rankUp = new GameplayRankUp(3, '星穹守望者');
    this.dialogs.seenCompletionRevision = this.play.completionRevision;
  }

  promptChoice(): number {
    this.play.snapshot = decodeGameplay(GAMEPLAY_CHOICE_JSON);
    this.play.activeIndex = 1;
    this.inputs.keyboardVisible = false;
    this.dialogs.openGameplaySheet('choice', true);
    const revision = this.dialogs.sheetRevision;
    this.dialogs.choicePopupStateChanged(revision, true);
    expect(this.dialogs.choicePrompted).assertTrue();
    return revision;
  }
}

function verifyCelebrationOptions(options: promptAction.CustomDialogOptions): void {
  expect(options.keyboardAvoidMode === KeyboardAvoidMode.NONE).assertTrue();
  expect(options.maskColor === Color.Transparent).assertTrue();
  expect(options.backgroundColor === Color.Transparent).assertTrue();
  expect(options.backgroundBlurStyle === BlurStyle.NONE).assertTrue();
  expect(Object.keys(options).includes('systemMaterial')).assertTrue();
  expect(options.cornerRadius === 0).assertTrue();
  expect(options.width === 376).assertTrue();
  expect(options.height === undefined).assertTrue();
}

function verifyNoticeWaitsForKeyboard(f: DialogFixture, finale: boolean): void {
  expect(f.dialogs.completionReady()).assertFalse();
  f.dialogs.completionChanged();
  expect(f.dialogs.seenCompletionRevision).assertEqual(0);
  expect(f.action.openings.length).assertEqual(0);
  expect(f.tones.length).assertEqual(0);

  f.inputs.keyboardVisible = false;
  expect(clueDialogHeight(f.inputs)).assertEqual(698);
  expect(f.dialogs.completionReady()).assertTrue();
  f.dialogs.completionChanged();
  expect(f.action.openings.length).assertEqual(1);
  const options: promptAction.CustomDialogOptions = f.action.openings[0];
  verifyCelebrationOptions(options);
  expect(f.tones[0]).assertEqual(finale ? 'finale' : 'combination');
  expect(f.dialogs.completionNotice?.finale).assertEqual(finale);

  f.inputs.viewportHeight = 800;
  f.inputs.windowHeight = 740;
  expect(clueDialogHeight(f.inputs)).assertEqual(638);
  const builder = options.builder;
  if (builder) { builder(); }
  expect(f.builtNotice === f.dialogs.completionNotice).assertTrue();
  expect(f.builderDimensionCount).assertEqual(0);
  f.dialogs.completionChanged();
  expect(f.action.openings.length).assertEqual(1);
  expect(options.autoCancel === !finale).assertTrue();
  expect((options.onWillDismiss !== undefined) === finale).assertTrue();
  options.onDidDisappear?.();
  expect(f.dialogs.completionNotice === null).assertTrue();
  expect(f.tones.join(',')).assertEqual(finale ? 'finale,none' : 'combination,none');
}

export default function gameplayDialogHostTests(): void {
  describe('GameplayDialogHost', () => {
    it('clearsThePromptOnDismissAndIgnoresStalePopupCallbacks', 0, () => {
      const f = new DialogFixture('normal', 'idle');
      const old = f.promptChoice();
      expect(f.dialogs.dismissChoicePopup(old)).assertTrue();
      expect(f.dialogs.choicePrompted).assertFalse();
      f.dialogs.choicePopupStateChanged(old, false);
      const current = f.promptChoice();
      f.dialogs.choicePopupStateChanged(old, false);
      expect(f.dialogs.dismissChoicePopup(old)).assertFalse();
      expect(f.dialogs.choicePrompted).assertTrue();
      f.dialogs.choicePopupStateChanged(current, false);
      expect(f.dialogs.choicePrompted).assertFalse();
      expect(f.dialogs.sheet).assertNull();
    });

    it('dropsThePromptWhenRefreshedReadOnlyOrWhenTheOwnerChanges', 0, () => {
      const f = new DialogFixture('normal', 'idle');
      f.promptChoice();
      const level = f.play.currentLevel();
      if (!level) { throw new Error('缺少选择测试题'); }
      level.locked = true;
      f.dialogs.validateSheetOwner();
      expect(f.dialogs.choicePrompted).assertFalse();
      expect(f.dialogs.sheetVisible).assertTrue();
      f.dialogs.closeGameplaySheet(true);
      f.promptChoice();
      f.play.activeIndex = 0;
      f.dialogs.validateSheetOwner();
      expect(f.dialogs.choicePrompted).assertFalse();
      expect(f.dialogs.sheet).assertNull();
      f.promptChoice();
      f.play.snapshot = null;
      f.dialogs.validateSheetOwner();
      expect(f.dialogs.choicePrompted).assertFalse();
      expect(f.dialogs.sheet).assertNull();
      f.promptChoice();
      f.dialogs.closeGameplaySheet(true);
      expect(f.dialogs.choicePrompted).assertFalse();
      expect(f.dialogs.sheet).assertNull();
    });

    it('doesNotConsumeCompletionOrOpenRankUntilTheImageDisappears', 0, () => {
      const f = new DialogFixture('finale', 'idle');
      f.inputs.keyboardVisible = false;
      const rank = new DialogFixture('finale', 'idle');
      rank.inputs.keyboardVisible = false;
      rank.prepareRank();
      expect(f.dialogs.completionReady()).assertTrue();
      expect(rank.dialogs.rankReady()).assertTrue();
      for (const closing of [false, true]) {
        f.media.viewer.visible = rank.media.viewer.visible = !closing;
        f.media.viewer.closing = rank.media.viewer.closing = closing;
        f.dialogs.completionChanged();
        rank.dialogs.rankChanged();
        expect(f.dialogs.completionReady()).assertFalse();
        expect(f.dialogs.seenCompletionRevision).assertEqual(0);
        expect(rank.dialogs.rankReady()).assertFalse();
        expect(rank.action.openings.length).assertEqual(0);
      }
      f.media.viewer.closing = false;
      rank.media.viewer.closing = false;
      f.dialogs.completionChanged();
      expect(f.dialogs.seenCompletionRevision).assertEqual(1);
      expect(rank.dialogs.rankReady()).assertTrue();
    });

    it('waitsForTheKeyboardBeforeOpeningTheFinaleAtFullWindowHeight', 0, () => {
      verifyNoticeWaitsForKeyboard(new DialogFixture('finale', 'notice'), true);
    });

    it('waitsForTheKeyboardBeforeOpeningTheMultiQuestionCompletionNotice', 0, () => {
      verifyNoticeWaitsForKeyboard(new DialogFixture('normal', 'idle'), false);
    });

    it('waitsForTheKeyboardBeforeOpeningRankAndRetainsNativeBackSemantics', 0, () => {
      const f = new DialogFixture('normal', 'idle');
      f.prepareRank();
      expect(f.dialogs.rankReady()).assertFalse();
      f.dialogs.rankChanged();
      expect(f.action.openings.length).assertEqual(0);
      expect(f.tones.length).assertEqual(0);

      f.inputs.keyboardVisible = false;
      expect(clueDialogHeight(f.inputs)).assertEqual(698);
      expect(f.dialogs.rankReady()).assertTrue();
      f.dialogs.rankChanged();
      expect(f.action.openings.length).assertEqual(1);
      const options = f.action.openings[0];
      verifyCelebrationOptions(options);
      expect(options.autoCancel === false).assertTrue();
      f.inputs.windowHeight = 740;
      expect(clueDialogHeight(f.inputs)).assertEqual(638);
      const builder = options.builder;
      if (builder) { builder(); }
      expect(f.builtRank === f.dialogs.rankNotice).assertTrue();
      expect(f.builderDimensionCount).assertEqual(0);

      let dismissals: number = 0;
      const dismiss = (): void => { dismissals++; };
      options.onWillDismiss?.({ reason: DismissReason.TOUCH_OUTSIDE, dismiss });
      expect(dismissals).assertEqual(0);
      options.onWillDismiss?.({ reason: DismissReason.PRESS_BACK, dismiss });
      expect(dismissals).assertEqual(1);
      options.onDidDisappear?.();
      expect(f.dialogs.rankNotice === null).assertTrue();
      expect(f.tones.join(',')).assertEqual('rank,none');
    });

    it('releasesEachCelebrationBackdropWhenNativeOpeningFails', 0, async () => {
      const finale = new DialogFixture('finale', 'notice');
      const combination = new DialogFixture('normal', 'idle');
      const rank = new DialogFixture('normal', 'idle');
      for (const f of [finale, combination, rank]) {
        f.inputs.keyboardVisible = false;
        f.action.failOpen = true;
      }
      finale.dialogs.completionChanged();
      combination.dialogs.completionChanged();
      rank.prepareRank();
      rank.dialogs.rankChanged();
      await Promise.resolve();
      expect(finale.tones.join(',')).assertEqual('finale,none');
      expect(combination.tones.join(',')).assertEqual('combination,none');
      expect(rank.tones.join(',')).assertEqual('rank,none');
    });

    it('cancelsBeforeTheNativeIdArrivesAndIgnoresAnOldDisappearance', 0, async () => {
      const f = new DialogFixture('normal', 'idle');
      f.inputs.keyboardVisible = false;
      f.dialogs.completionChanged();
      f.dialogs.cancelCompletionNotice();
      f.prepareRank();
      f.dialogs.rankChanged();
      await Promise.resolve();
      expect(f.action.closures.join(',')).assertEqual('1');
      f.action.openings[0].onDidDisappear?.();
      expect(f.tones.join(',')).assertEqual('combination,none,rank');
      f.dialogs.cancelRankNotice();
      expect(f.action.closures.join(',')).assertEqual('1,2');
      expect(f.tones.join(',')).assertEqual('combination,none,rank,none');
    });

    it('opensTheFullSafeWidthWithoutDecoratingTheNativeSurfaceInReducedMotion', 0, () => {
      const f = new DialogFixture('finale', 'notice');
      f.inputs.reducedMotion = true;
      f.inputs.keyboardVisible = false;
      f.inputs.leftInset = 18;
      f.inputs.rightInset = 6;
      f.inputs.foreground = false;
      f.dialogs.completionChanged();
      expect(f.action.openings.length).assertEqual(0);
      expect(f.tones.length).assertEqual(0);
      f.inputs.foreground = true;
      f.dialogs.completionChanged();
      const options = f.action.openings[0];
      expect(options.width === 352).assertTrue();
      expect(options.height === undefined).assertTrue();
      expect(options.cornerRadius === 0).assertTrue();
      expect(options.backgroundColor === Color.Transparent && options.maskColor === Color.Transparent).assertTrue();
      expect(options.keyboardAvoidMode === KeyboardAvoidMode.NONE).assertTrue();
      expect(f.tones.join(',')).assertEqual('finale');
      f.dialogs.cancelCompletionNotice();
      expect(f.tones.join(',')).assertEqual('finale,none');
    });

    it('consumesTheFinaleRevisionWithoutANoticeEvenWithTheKeyboardVisible', 0, () => {
      const f = new DialogFixture('finale', 'clues');
      f.inputs.viewportWidth = 0;
      f.inputs.windowHeight = 0;
      expect(f.dialogs.completionReady()).assertTrue();
      f.dialogs.completionChanged();
      expect(f.dialogs.seenCompletionRevision).assertEqual(1);
      expect(f.action.openings.length).assertEqual(0);
    });
  });
}
