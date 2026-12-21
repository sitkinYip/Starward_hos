import { StarwardImageOrigins } from '../media/StarwardImageOrigins';
import { UIUtils } from '@kit.ArkUI';
import { GameplayClue } from '../../business/GameplayModels';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { PrimaryAction } from './PrimaryAction';
import { StarwardRichContent } from '../media/StarwardRichContent';
import { StarwardVideoViewerState } from '../media/StarwardVideoViewer';
import { clueRevealAnimation, StarwardClueDialogDecoration } from '../core/StarwardClueMotion';
import { StarwardDialogViewport } from './StarwardDialogInnerFrame';
import { dialogInnerPadding, dialogInnerSize, STARWARD_DIALOG_ACTION_GAP, STARWARD_DIALOG_BORDER,
  STARWARD_RADIUS_PANEL } from '../core/StarwardRadii';

/** Only the reading viewport shrinks when the dialog reaches its height limit. */
@ComponentV2
export struct StarwardCombinationDialog {
  @Require @Param clue: GameplayClue;
  @Require @Param ownerKey: string;
  @Require @Param ownerIsCurrent: (key: string) => boolean;
  @Require @Param imageCache: QuestionImageCache;
  @Require @Param inlineVideo: StarwardVideoViewerState;
  @Param inlineVideoSlot: string = '';
  @Require @Param panelWidth: number;
  @Require @Param maxHeight: number;
  @Param reducedMotion: boolean = true;
  @Param motionEnabled: boolean = false;
  @Param archiveReading: boolean = false;
  @Event acknowledge: () => void = () => {};
  @Event openImage: (partIndex: number, origins: StarwardImageOrigins) => void = () => {};
  @Event openVideo: (partIndex: number) => void = () => {};
  @Event playVideo: (partIndex: number) => void = () => {};
  @Event openLink: (href: string) => void = () => {};
  @Local private panelHeight: number = 0;
  @Local private revealed: boolean = true;

  aboutToAppear(): void {
    this.revealed = !this.revealMotion();
  }

  private revealMotion(): boolean { return this.motionEnabled && !this.archiveReading; }
  private compact(): boolean { return this.panelWidth + 40 <= 620; }
  private bodyPadding(): number { return dialogInnerPadding(this.panelWidth, 24, 44); }
  private mediaInset(): number { return this.bodyPadding() + STARWARD_DIALOG_BORDER; }
  private footerPadding(): number { return dialogInnerPadding(this.panelWidth, 20, 44); }

  @Builder
  description() {
    Text(this.clue.content.description || '该本场线索会保留在当前会话中。')
      .id('gameplay-combination-description').fontSize(13).lineHeight('19.5fp')
      .fontColor($r('app.color.muted')).wordBreak(WordBreak.BREAK_WORD)
  }

  @Builder
  ackButton(full: boolean) {
    PrimaryAction({ label: this.clue.content.buttonText || '我知道了', nodeId: 'gameplay-combination-ack',
      softShadow: true, minHeight: 46, fullWidth: full, horizontalInset: 24,
      maxWidth: Math.max(0, dialogInnerSize(this.panelWidth) - 2 * this.footerPadding()),
      reducedMotion: this.reducedMotion, action: () => this.acknowledge() })
  }

  @Builder
  readingPanel() {
    Flex({ direction: FlexDirection.Column }) {
      Scroll() {
        Column() {
          Text(this.clue.content.title || '隐藏的本场线索').id('gameplay-combination-title')
            .fontSize(Math.max(24, Math.min(34, (this.panelWidth + 40) * 0.05)))
            .fontWeight(FontWeight.Bold).fontColor($r('app.color.strong'))
            .opacity(this.revealed ? 1 : 0).translate({ y: this.revealed ? 0 : 28 })
            .scale({ x: this.revealed ? 1 : 0.98, y: this.revealed ? 1 : 0.98 })
            .animation(clueRevealAnimation(this.revealMotion(), 70))
          Column() {
            StarwardRichContent({ content: this.clue.content.text, nodeId: 'gameplay-combination',
              ownerKey: this.ownerKey, ownerIsCurrent: this.ownerIsCurrent, imageCache: this.imageCache,
              inlineVideo: this.inlineVideo, inlineVideoSlot: this.inlineVideoSlot,
              color: $r('app.color.text'), clueBody: true, textSize: 15, lineHeight: '27.75fp',
              maxMediaHeight: Math.min(640, (this.maxHeight + 40) * 0.58),
              availableWidth: this.archiveReading ?
                Math.max(0, dialogInnerSize(this.panelWidth) - 2 * this.mediaInset()) : 0,
              reserveImageSpace: this.archiveReading,
              mediaMargin: 16, reducedMotion: this.reducedMotion,
              openImage: (index: number, origins: StarwardImageOrigins) => this.openImage(index, origins),
              openVideo: (index: number) => this.openVideo(index), playVideo: (index: number) => this.playVideo(index),
              openLink: (href: string) => this.openLink(href) })
          }.id('gameplay-combination-content').width('100%').alignItems(HorizontalAlign.Start).margin({ top: 18 })
            .opacity(this.revealed ? 1 : 0).translate({ y: this.revealed ? 0 : 28 })
            .scale({ x: this.revealed ? 1 : 0.98, y: this.revealed ? 1 : 0.98 })
            .animation(clueRevealAnimation(this.revealMotion(), 130))
        }.width('100%').alignItems(HorizontalAlign.Start)
          .padding({ top: this.bodyPadding(), bottom: this.bodyPadding(), left: this.mediaInset(), right: this.mediaInset() })
      }.id('gameplay-combination-scroll').width('100%').flexShrink(1)
        .constraintSize({ maxHeight: dialogInnerSize(this.maxHeight) })
        .align(Alignment.Top).scrollBar(BarState.Off)
      Column() {
        if (this.compact()) {
          this.description()
        }
        Row().width('100%').height(1).backgroundColor($r('app.color.border'))
          .margin({ top: this.compact() ? 16 : 0, bottom: STARWARD_DIALOG_ACTION_GAP }).accessibilityLevel('no')
        if (this.compact()) {
          this.ackButton(true)
        } else {
          Row({ space: 16 }) {
            Column() {
              this.description()
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            this.ackButton(false)
          }.width('100%').alignItems(VerticalAlign.Center)
        }
      }.id('gameplay-combination-footer').width('100%').flexShrink(0)
        .alignItems(HorizontalAlign.Start)
        .padding({ left: this.footerPadding(), right: this.footerPadding(), bottom: STARWARD_DIALOG_ACTION_GAP })
    }.width('100%').height('auto').constraintSize({ maxHeight: dialogInnerSize(this.maxHeight) })
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.panelHeight > 2) {
        StarwardClueDialogDecoration({ panelWidth: this.panelWidth - 2, panelHeight: this.panelHeight - 2,
          combination: true, motionEnabled: this.motionEnabled })
          .position({ x: STARWARD_DIALOG_BORDER, y: STARWARD_DIALOG_BORDER })
      }
      StarwardDialogViewport({ panelWidth: this.panelWidth, panelHeight: this.panelHeight, maxHeight: this.maxHeight }) {
        this.readingPanel()
      }
    }.id('gameplay-combination-dialog').width(this.panelWidth)
      .constraintSize({ maxHeight: this.maxHeight })
      .backgroundColor($r('app.color.raised'))
      .border({ width: STARWARD_DIALOG_BORDER, radius: STARWARD_RADIUS_PANEL, color: $r('app.color.border_strong') })
      .clip(true)
      .onAppear(() => {
        if (!this.revealed) {
          try { UIUtils.applySync(() => { this.revealed = true; }); } catch { this.revealed = true; }
        }
      })
      .onAreaChange((_previous: Area, current: Area) => {
        const height: number = Number(current.height);
        if (Number.isFinite(height) && height > 0 && height !== this.panelHeight) { this.panelHeight = height; }
      })
  }
}
