import { GameplayContentBlock, GameplayOption } from '../../business/GameplayModels';
import { StarwardChoiceOption } from './ui/StarwardChoiceOption';
import { StarwardImageViewerCover } from '../../ui/media/StarwardImageViewer';
import { STARWARD_RADIUS_CONTROL } from '../../ui/core/StarwardRadii';
import { StarwardVideoViewer } from '../../ui/media/StarwardVideoViewer';
import { GameplayHintSheet } from '../GameplayQuestionOverlays';
import { GameplayViewModel } from '../GameplayViewModel';
import { GameplayClueFlow } from './GameplayClueFlow';
import { GameplayDialogHost } from './GameplayDialogHost';
import { GameplayMediaController } from './GameplayMediaController';
import { GameplayOverlayGate } from './GameplayOverlayGate';
import { GameplayPageInputs } from './GameplayPageInputs';
import { GameplayLegacyQuestionBody } from './GameplayQuestionCard';
import { contentBlocks, readableQuestionId, shownAnswer } from './GameplayQuestionProjection';

@Builder
export function gameplayVideoViewer(media: GameplayMediaController, inputs: GameplayPageInputs) {
  StarwardVideoViewer({ model: media.videoViewer, sessionId: media.videoViewer.sessionId,
    motionEnabled: inputs.foreground && !inputs.reducedMotion && media.videoViewer.visible && !media.videoViewer.closing,
    reducedMotion: inputs.reducedMotion })
}

@Builder
export function gameplaySheetMediaCovers(media: GameplayMediaController, inputs: GameplayPageInputs) {
  StarwardImageViewerCover({ model: media.viewer, active: inputs.foreground, reducedMotion: inputs.reducedMotion })
  Column() {}.width(0).height(0)
    .bindContentCover(media.videoViewer.visible, gameplayVideoViewer(media, inputs), media.videoViewerOptions())
}

@ComponentV2
export struct GameplayChoiceOptionsContent {
  @Require @Param play: GameplayViewModel;
  @Require @Param inputs: GameplayPageInputs;
  @Require @Param media: GameplayMediaController;
  @Require @Param gate: GameplayOverlayGate;
  @Require @Param dialogs: GameplayDialogHost;

  private optionKeys(): string[] {
    return this.play.currentLevel()?.question?.options.map((option: GameplayOption) => option.key) ?? [];
  }

  build() {
    Column({ space: 10 }) {
      ForEach(this.optionKeys(), (key: string, index: number) => {
        StarwardChoiceOption({ optionKey: key, text: this.media.currentOption(key)?.text || `选项 ${key}`,
          group: `gameplay-${this.play.currentLevel()?.id || ''}`, radioId: `gameplay-option-${index}`,
          cardId: `gameplay-choice-${index}`, imageId: `gameplay-option-image-${index}`,
          selected: shownAnswer(this.play.currentLevel(), this.play.draftAnswer) === key, editable: this.play.answerEditable(),
          imageSource: this.media.optionImage(key), ownerKey: this.media.optionOwner(key),
          videoSource: this.media.optionVideo(key), videoId: `gameplay-option-video-${index}`,
          mediaEnabled: this.gate.questionMediaReady('choice'), videoPlayable: this.gate.questionMediaReady('choice'),
          ownerIsCurrent: (owner: string) => this.media.choiceMediaCurrent(owner, key),
          imageCache: this.media.imageCache,
          reducedMotion: this.inputs.reducedMotion, chosen: () => {
            if (this.gate.questionMediaReady('choice') && this.play.answerEditable() && this.media.currentOption(key)) {
              this.play.editAnswer(key);
              this.dialogs.closeGameplaySheet();
            }
          },
          opened: () => this.media.openOptionImage(key), videoOpened: () => this.media.openOptionVideo(key) })
      }, (key: string) => key)
    }.id('gameplay-choice-options').width('100%')
  }
}

@ComponentV2
export struct GameplayHintSheetContent {
  @Require @Param play: GameplayViewModel;
  @Require @Param inputs: GameplayPageInputs;
  @Require @Param media: GameplayMediaController;
  @Require @Param gate: GameplayOverlayGate;
  @Require @Param dialogs: GameplayDialogHost;
  @Require @Param clues: GameplayClueFlow;

  @Builder
  private hintSheetContent() {
    if (this.dialogs.sheet === 'hint' && this.dialogs.gameplaySheetOwnerCurrent()) {
      ForEach(contentBlocks(this.play.snapshot, readableQuestionId(this.play)), (block: GameplayContentBlock, index: number) => {
        if (block.hint.trim().length > 0) {
          Column() {
            GameplayLegacyQuestionBody({ play: this.play, inputs: this.inputs, media: this.media, gate: this.gate,
              clues: this.clues, levelId: readableQuestionId(this.play), index: index, hint: true })
          }.width('100%').padding({ top: 15, bottom: 15, left: 17, right: 17 })
            .border({ width: 1, radius: STARWARD_RADIUS_CONTROL, color: $r('app.color.border') })
            .backgroundColor($r('app.color.input'))
        }
      }, (block: GameplayContentBlock, index: number) => `${index}:${block.hint}`)
      gameplaySheetMediaCovers(this.media, this.inputs)
    }
  }

  build() {
    GameplayHintSheet({ maxHeight: this.inputs.viewportHeight * 0.88,
      leftInset: this.inputs.leftInset, rightInset: this.inputs.rightInset, close: () => this.dialogs.closeGameplaySheet(),
      content: () => { this.hintSheetContent(); } })
  }
}
