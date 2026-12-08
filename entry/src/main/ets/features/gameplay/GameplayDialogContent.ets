import { StarwardClueTextDialog } from './ui/StarwardClueTextDialog';
import { StarwardCombinationDialog } from '../../ui/primitives/StarwardCombinationDialog';
import { StarwardCombinationNotice } from '../../ui/primitives/StarwardCombinationNotice';
import { StarwardImageViewerCover } from '../../ui/media/StarwardImageViewer';
import { StarwardRankUpDialog } from './ui/StarwardRankUpDialog';
import { GameplayClueFlow } from './GameplayClueFlow';
import { ClueDialogRequest, CompletionNoticeRequest, GameplayDialogHost, RankDialogRequest } from './GameplayDialogHost';
import { GameplayMediaController } from './GameplayMediaController';
import { GameplayPageInputs } from './GameplayPageInputs';
import { clueDialogHeight, clueDialogWidth } from './GameplayScrollCoordinator';
import { gameplayVideoViewer } from './GameplaySheetContent';

@ComponentV2
export struct GameplayClueDialogContent {
  @Require @Param inputs: GameplayPageInputs;
  @Require @Param request: ClueDialogRequest;
  @Require @Param dialogs: GameplayDialogHost;
  @Require @Param clues: GameplayClueFlow;
  @Require @Param media: GameplayMediaController;

  build() {
    if (this.dialogs.isClueDialog(this.request) && this.dialogs.textClue !== null) {
      Stack() {
        if (this.request.combination) {
          StarwardCombinationDialog({ clue: this.dialogs.textClue, ownerKey: this.request.owner,
            ownerIsCurrent: (owner: string) => this.dialogs.currentTextClueOwner(owner),
            imageCache: this.media.imageCache, inlineVideo: this.media.inlineVideo, inlineVideoSlot: this.media.inlineVideoSlot,
            panelWidth: clueDialogWidth(this.inputs), maxHeight: clueDialogHeight(this.inputs),
            motionEnabled: this.inputs.foreground && !this.inputs.reducedMotion &&
              !this.media.viewer.visible && !this.media.viewer.closing &&
              !this.media.videoViewer.visible && !this.media.videoViewer.closing,
            reducedMotion: this.inputs.reducedMotion, acknowledge: () => this.dialogs.closeClueDialog(),
            openImage: (index: number) => this.clues.openInlineClueMedia(this.request, index),
            openVideo: (index: number) => this.clues.openInlineClueMedia(this.request, index),
            playVideo: (index: number) => this.clues.openInlineClueMedia(this.request, index, true),
            openLink: (href: string) => this.clues.openClueLink(this.request, href) })
        } else {
          StarwardClueTextDialog({ clue: this.dialogs.textClue, ownerKey: this.request.owner,
            ownerIsCurrent: (owner: string) => this.dialogs.currentTextClueOwner(owner),
            imageCache: this.media.imageCache, inlineVideo: this.media.inlineVideo, inlineVideoSlot: this.media.inlineVideoSlot,
            panelWidth: clueDialogWidth(this.inputs), maxHeight: clueDialogHeight(this.inputs),
            motionEnabled: this.inputs.foreground && !this.inputs.reducedMotion &&
              !this.media.viewer.visible && !this.media.viewer.closing &&
              !this.media.videoViewer.visible && !this.media.videoViewer.closing,
            reducedMotion: this.inputs.reducedMotion, close: () => this.dialogs.closeClueDialog(),
            openImage: (index: number) => this.clues.openInlineClueMedia(this.request, index),
            openVideo: (index: number) => this.clues.openInlineClueMedia(this.request, index),
            playVideo: (index: number) => this.clues.openInlineClueMedia(this.request, index, true),
            openLink: (href: string) => this.clues.openClueLink(this.request, href) })
        }
        StarwardImageViewerCover({ model: this.media.viewer, active: this.inputs.foreground, reducedMotion: this.inputs.reducedMotion })
        Column() {}.width(0).height(0)
          .bindContentCover(this.media.videoViewer.visible, gameplayVideoViewer(this.media, this.inputs),
            this.media.videoViewerOptions())
      }.width(clueDialogWidth(this.inputs))
    }
  }
}

@ComponentV2
export struct GameplayCompletionNoticeContent {
  @Require @Param inputs: GameplayPageInputs;
  @Require @Param request: CompletionNoticeRequest;
  @Require @Param dialogs: GameplayDialogHost;
  @Require @Param panelWidth: number;
  @Require @Param maxHeight: number;

  build() {
    if (this.dialogs.completionNotice === this.request) {
      StarwardCombinationNotice({ completedCount: this.request.count, hasResults: this.request.hasResults,
        panelWidth: this.panelWidth, maxHeight: this.maxHeight, viewportWidth: this.inputs.viewportWidth,
        displayFont: this.inputs.displayFont, finale: this.request.finale, reducedMotion: this.inputs.reducedMotion,
        motionEnabled: this.inputs.foreground && !this.inputs.reducedMotion,
        acknowledge: () => this.dialogs.acknowledgeCompletionNotice(this.request) })
    }
  }
}

@ComponentV2
export struct GameplayRankNoticeContent {
  @Require @Param inputs: GameplayPageInputs;
  @Require @Param request: RankDialogRequest;
  @Require @Param dialogs: GameplayDialogHost;
  @Require @Param panelWidth: number;
  @Require @Param maxHeight: number;

  build() {
    if (this.dialogs.rankNotice === this.request) {
      StarwardRankUpDialog({ rankOrder: this.request.rank.order, rankName: this.request.rank.name,
        panelWidth: this.panelWidth, maxHeight: this.maxHeight, viewportWidth: this.inputs.viewportWidth,
        displayFont: this.inputs.displayFont, motionEnabled: this.inputs.foreground && !this.inputs.reducedMotion,
        acknowledge: () => this.dialogs.acknowledgeRankNotice(this.request) })
    }
  }
}
