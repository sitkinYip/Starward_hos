import { StarwardImageOrigins } from '../../ui/media/StarwardImageOrigins';
import { GameplayClue, GameplayContentBlock, GameplayLevel } from '../../business/GameplayModels';
import { GameplayAnswerBlock, GameplayAnswerBlockKind } from '../../business/GameplayRules';
import { PrimaryAction } from '../../ui/primitives/PrimaryAction';
import { SecondaryAction } from '../../ui/primitives/SecondaryAction';
import { StarwardAssignmentRequest } from '../../ui/primitives/StarwardAssignmentRequest';
import { StarwardGlassCard } from '../../ui/primitives/StarwardGlassCard';
import { StarwardClueArchive } from './ui/StarwardClueArchive';
import { StarwardMinigameRecord } from './ui/StarwardMinigameRecord';
import { StarwardQuestFeedback } from './ui/StarwardQuestFeedback';
import { StarwardQuestMessages } from '../../ui/core/StarwardQuestMessages';
import { StarwardQuestionImages } from '../../ui/media/StarwardQuestionImages';
import { StarwardQuestionSwiper } from './ui/StarwardQuestionSwiper';
import { questionGlassEdge, StarwardMinigameCompletionGlow, StarwardQuestionSealEdge } from './ui/StarwardQuestionSealEdge';
import { STARWARD_RADIUS_CONTROL } from '../../ui/core/StarwardRadii';
import { StarwardRichContent } from '../../ui/media/StarwardRichContent';
import { StarwardVideoPoster } from '../../ui/media/StarwardVideoPoster';
import { GAMEPLAY_MAX_CONTENT_WIDTH, GameplayProgress, GameplayQuestionHeading, GameplayQuestionTitle } from '../GameplayChrome';
import { GameplayViewModel } from '../GameplayViewModel';
import { GameplayClueFlow } from './GameplayClueFlow';
import { GameplayDialogHost } from './GameplayDialogHost';
import { GameplayMediaController } from './GameplayMediaController';
import { GameplayOverlayGate } from './GameplayOverlayGate';
import { GameplayPageInputs } from './GameplayPageInputs';
import { blockImages, buildQuestionNavigationItems, buildQuestionPreviewClues, computeSwipeableQuestionIds,
  contentBlocks, gameplayQuestionEdge, GameplayQuestionSeal, hasHints, isCompletedMinigame, legacyQuestionText, levelById,
  questionBlockNotice, questionLegacyNodeId, questionSeal, readableQuestionId, showsQuestionImages,
  titleVisible } from './GameplayQuestionProjection';
import { GameplayScrollCoordinator, readingGutter, readingSidePadding } from './GameplayScrollCoordinator';

@ComponentV2
export struct GameplayLegacyQuestionBody {
  @Require @Param play: GameplayViewModel;
  @Require @Param inputs: GameplayPageInputs;
  @Require @Param media: GameplayMediaController;
  @Require @Param gate: GameplayOverlayGate;
  @Require @Param clues: GameplayClueFlow;
  @Require @Param levelId: string;
  @Require @Param index: number;
  @Param hint: boolean = false;
  @Param questionContentWidth: number = 0;

  build() {
    StarwardRichContent({ content: legacyQuestionText(this.play.snapshot, this.levelId, this.index, this.hint),
      nodeId: questionLegacyNodeId(this.play.snapshot, this.levelId, readableQuestionId(this.play), this.index, this.hint),
      ownerKey: this.media.questionImageOwner(this.levelId), ownerIsCurrent: (key: string) =>
        this.media.imageCacheOwner().length > 0 && showsQuestionImages(this.play, this.inputs.foreground, this.levelId) &&
        key === this.media.questionImageOwner(this.levelId),
      imageCache: this.media.imageCache, inlineVideo: this.media.inlineVideo, inlineVideoSlot: this.media.inlineVideoSlot,
      color: $r('app.color.text'),
      textSize: this.hint ? 15 : (this.inputs.viewportWidth <= 620 ? 17 : 18), textWeight: 400,
      lineHeight: this.hint ? '26.25fp' : (this.inputs.viewportWidth <= 620 ? '28fp' : '30fp'),
      active: this.levelId === readableQuestionId(this.play),
      interactive: this.gate.questionMediaPresentationReady(this.hint ? 'hint' : null),
      showMedia: showsQuestionImages(this.play, this.inputs.foreground, this.levelId),
      availableWidth: this.hint ? 0 : this.questionContentWidth, reserveImageSpace: !this.hint,
      maxMediaHeight: this.inputs.viewportWidth <= 620 ? (this.hint ? 340 : 300) : 420,
      reducedMotion: this.inputs.reducedMotion,
      openImage: (partIndex: number, origins: StarwardImageOrigins) =>
        this.media.openQuestionLegacyMedia(this.levelId, this.index, this.hint, partIndex, false, origins),
      openVideo: (partIndex: number) => this.media.openQuestionLegacyMedia(this.levelId, this.index, this.hint, partIndex),
      playVideo: (partIndex: number) => this.media.openQuestionLegacyMedia(this.levelId, this.index, this.hint, partIndex, true),
      openLink: (href: string) => this.clues.openQuestionLegacyLink(this.levelId, this.index, this.hint, href) })
  }
}

@ComponentV2
export struct GameplayQuestionCard {
  @Require @Param play: GameplayViewModel;
  @Require @Param inputs: GameplayPageInputs;
  @Require @Param media: GameplayMediaController;
  @Require @Param gate: GameplayOverlayGate;
  @Require @Param dialogs: GameplayDialogHost;
  @Require @Param scroll: GameplayScrollCoordinator;
  @Require @Param clues: GameplayClueFlow;
  @Param titleCovered: boolean = false;
  @Param topPadding: number = 0;
  @Param bottomPadding: number = 0;
  @Event selectQuestion: (index: number) => void = () => {};
  @Event selectSwipedQuestion: (id: string) => boolean = () => false;
  @Event questionSwiperSettled: (id: string) => void = () => {};
  @Event measurePenalty: (owner: string, kind: GameplayQuestionSeal, area: Area) => void = () => {};
  @Event leave: () => void = () => {};
  private lastSwipeableQuestionIds: string[] = [];

  @Computed
  private get swipeableQuestionIds(): string[] {
    const ids: string[] = computeSwipeableQuestionIds(this.play.snapshot?.levels ?? [], this.play.activeIndex,
      this.lastSwipeableQuestionIds);
    if (ids.length > 0) { this.lastSwipeableQuestionIds = ids; }
    return ids;
  }

  @Computed
  private get questionPreviewClues(): Map<string, GameplayClue[]> {
    return buildQuestionPreviewClues(this.play, this.inputs.playerId);
  }

  private levelById(id: string): GameplayLevel | undefined { return levelById(this.play.snapshot, id); }

  private contentBlocks(id: string): GameplayContentBlock[] { return contentBlocks(this.play.snapshot, id); }

  private get activeQuestionId(): string { return readableQuestionId(this.play); }

  private questionMediaHeight(): number { return this.inputs.viewportWidth <= 620 ? 300 : 420; }

  @Computed private get blockedNotice(): GameplayAnswerBlock | null {
    return questionBlockNotice(this.play);
  }

  private cardSeal(levelId: string): GameplayQuestionSeal | null {
    return levelId === this.activeQuestionId ? questionSeal(this.blockedNotice) : null;
  }

  @Builder
  private questionLegacyBody(levelId: string, index: number) {
    GameplayLegacyQuestionBody({ play: this.play, inputs: this.inputs, media: this.media, gate: this.gate, clues: this.clues,
      levelId: levelId, index: index, questionContentWidth: this.scroll.questionContentWidth })
  }

  @Builder
  private questionNavigation() {
    Column() {
      GameplayProgress({ items: buildQuestionNavigationItems(this.play, this.gate.questionPresentationReady(true)),
        activeIndex: this.play.activeIndex,
        reducedMotion: this.inputs.reducedMotion,
        active: this.inputs.foreground && !this.titleCovered && !this.inputs.narrativeCovered && !this.inputs.accountCovered,
        select: (index: number) => this.selectQuestion(index) })
    }.width('100%').padding(readingSidePadding(this.inputs))
  }

  @Builder
  private blockNotice(levelId: string) {
    if (levelId === this.activeQuestionId && this.blockedNotice !== null) {
      ForEach([this.blockedNotice.kind], (kind: GameplayAnswerBlockKind) => {
        Column() {
          StarwardQuestFeedback({ message: this.blockedNotice?.message ?? '', messageId: 'gameplay-penalty', blockKind: kind })
        }.width('100%').onAreaChange((_previous: Area, area: Area) => {
          if (levelId === this.activeQuestionId && kind === this.blockedNotice?.kind && kind !== 'info') {
            this.measurePenalty(this.media.questionImageOwner(levelId), kind, area);
          }
        })
      }, (kind: GameplayAnswerBlockKind) => kind)
    }
  }

  @Builder
  private minigameNotice(levelId: string) {
    if (this.levelById(levelId)?.question?.minigame === null ||
      (levelId === this.activeQuestionId && this.play.minigame.error.length > 0)) {
      Text(this.levelById(levelId)?.question?.minigame === null ? '当前挑战暂不可用。' : this.play.minigame.error)
        .id(levelId === this.activeQuestionId ? 'gameplay-minigame-status' : '')
        .width('100%').fontSize(14).fontColor($r('app.color.muted')).margin({ top: 12 })
        .accessibilityDescription('小游戏启动状态')
    }
  }

  @Builder
  private questionCardContent(levelId: string) {
    Column() {
      GameplayQuestionHeading({ questionNumber: this.levelById(levelId)?.position || 0,
        active: levelId === this.activeQuestionId, hasHint: hasHints(this.play.snapshot, levelId),
        hintExpanded: levelId === this.activeQuestionId && this.dialogs.sheet === 'hint' && this.dialogs.sheetVisible,
        hintEnabled: this.gate.questionMediaPresentationReady(), openHint: () => this.dialogs.openGameplaySheet('hint') })
      this.blockNotice(levelId)
      GameplayQuestionTitle({
        title: titleVisible(this.play.snapshot, levelId) ? this.levelById(levelId)?.question?.title ?? '' : '',
        viewportWidth: this.inputs.viewportWidth, active: levelId === this.activeQuestionId })
      if (isCompletedMinigame(this.levelById(levelId))) {
        StarwardMinigameRecord({ meta: this.levelById(levelId)?.lastSubmissionMeta ?? null,
          active: levelId === this.activeQuestionId, reducedMotion: this.inputs.reducedMotion,
          motionEnabled: this.gate.minigameOwnerReady() && this.gate.questionPresentationReady(true) })
          .margin({ top: 16 })
        this.minigameNotice(levelId)
      }
      Column({ space: this.inputs.viewportWidth <= 620 ? 14 : 16 }) {
        if (this.contentBlocks(levelId).some((block: GameplayContentBlock) => block.text.length > 0)) {
          Column({ space: this.inputs.viewportWidth <= 620 ? 14 : 16 }) {
            ForEach(this.contentBlocks(levelId), (block: GameplayContentBlock, index: number) => {
              if (block.text.length > 0) { this.questionLegacyBody(levelId, index); }
            }, (block: GameplayContentBlock, index: number) => `${index}:${block.text}`)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }
        if (showsQuestionImages(this.play, this.inputs.foreground, levelId) &&
          this.contentBlocks(levelId).some((block: GameplayContentBlock) =>
            block.videoUrl.trim().length > 0 || blockImages(block).length > 0)) {
          Column({ space: this.inputs.viewportWidth <= 620 ? 14 : 16 }) {
            ForEach(this.contentBlocks(levelId), (block: GameplayContentBlock, index: number) => {
              if (block.videoUrl.trim().length > 0) {
                StarwardVideoPoster({ source: block.imageUrl, ownerKey: this.media.questionImageOwner(levelId),
                  ownerIsCurrent: (key: string) => this.play.visible && this.play.snapshot !== null &&
                    showsQuestionImages(this.play, this.inputs.foreground, levelId) && key === this.media.questionImageOwner(levelId),
                  imageCache: this.media.imageCache, active: levelId === this.activeQuestionId,
                  nodeId: levelId === this.activeQuestionId ? `gameplay-question-video-${index}` :
                    `question-video-preview-${this.levelById(levelId)?.position || 0}-${index}`,
                  playLabel: `播放题目视频 ${index + 1}`, maxHeight: this.questionMediaHeight(),
                  playable: this.gate.questionMediaPresentationReady(),
                  play: () => this.media.openQuestionVideo(levelId, index) }).borderRadius(STARWARD_RADIUS_CONTROL).clip(true)
              } else if (blockImages(block).length > 0) {
                StarwardQuestionImages({ sources: blockImages(block), ownerKey: this.media.questionImageOwner(levelId),
                  ownerIsCurrent: (key: string) => this.media.imageCacheOwner().length > 0 &&
                    showsQuestionImages(this.play, this.inputs.foreground, levelId) && key === this.media.questionImageOwner(levelId),
                  imageCache: this.media.imageCache, active: levelId === this.activeQuestionId,
                  availableWidth: this.scroll.questionContentWidth, reserveLoadingSpace: true,
                  groupId: levelId === this.activeQuestionId ? `question-images-${index}` :
                    `question-preview-${this.levelById(levelId)?.position || 0}-${index}`,
                  maxHeight: this.questionMediaHeight(), reducedMotion: this.inputs.reducedMotion,
                  opened: (imageIndex: number, origins: StarwardImageOrigins) => {
                    if (levelId === this.activeQuestionId) { this.media.openImages(index, imageIndex, origins); }
                  } }).borderRadius(STARWARD_RADIUS_CONTROL).clip(true)
              }
            }, (block: GameplayContentBlock, index: number) =>
              `${index}:${JSON.stringify([block.videoUrl, block.imageUrl, block.imageUrls])}`)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }
      }.id(levelId === this.activeQuestionId ? 'question-content' : '')
        .width('100%').alignItems(HorizontalAlign.Start).margin({ top: 14 })
        .onAreaChange((_previous: Area, current: Area) => {
          const width: number = Number(current.width);
          if (levelId === this.activeQuestionId && Number.isFinite(width) && width > 2 &&
            width !== this.scroll.questionContentWidth) { this.scroll.questionContentWidth = width; }
        })
      if (levelId === this.activeQuestionId && !this.play.retryAnswer && this.play.answerJudgment?.correct === true &&
        this.play.feedback.length > 0) {
        ForEach([this.play.feedbackVersion], (_version: number) => {
          StarwardQuestFeedback({ message: this.play.feedback, messageId: 'gameplay-feedback-message',
            nodeId: 'gameplay-feedback', motionEnabled: this.gate.answerMotionEnabled() })
        }, (version: number) => version.toString())
      }
      if (this.levelById(levelId)?.question?.kind === 'minigame' && !isCompletedMinigame(this.levelById(levelId))) {
        this.minigameNotice(levelId)
      }
      if (this.questionPreviewClues.has(levelId)) {
        StarwardClueArchive({ clues: this.questionPreviewClues.get(levelId) ?? [],
          active: levelId === this.activeQuestionId, reducedMotion: this.inputs.reducedMotion,
          openedNarrativeIds: this.clues.openedNarrativeIds, opened: (id: string) => {
            if (levelId === this.activeQuestionId) { this.clues.openClue(id); }
          } })
      }
    }.id(levelId === this.activeQuestionId ? 'gameplay-question-card' : '')
      .width('100%').alignItems(HorizontalAlign.Start)
      .padding(this.inputs.viewportWidth <= 620 ? { top: 20, left: 18, right: 18, bottom: 20 } :
        { top: 22, left: 20, right: 20, bottom: 22 })
      .onAreaChange((_previous: Area, area: Area) => {
        if (levelId === this.activeQuestionId) { this.scroll.measureQuestionCard(this.media.questionImageOwner(levelId), area); }
      })
  }

  @Builder
  private questionCard(levelId: string) {
    StarwardGlassCard({ strongBorder: true,
      edge: questionGlassEdge(gameplayQuestionEdge(this.levelById(levelId), this.cardSeal(levelId))) }) {
      Stack({ alignContent: Alignment.Top }) {
        if (gameplayQuestionEdge(this.levelById(levelId), this.cardSeal(levelId)) === 'minigame-completed') {
          StarwardMinigameCompletionGlow()
        }
        this.questionCardContent(levelId)
        if (this.cardSeal(levelId) !== null) {
          StarwardQuestionSealEdge({ kind: this.cardSeal(levelId) ?? 'cooldown' })
          StarwardQuestionSealEdge({ kind: this.cardSeal(levelId) ?? 'cooldown', topEdge: false })
        }
      }.width('100%')
    }
  }

  @Builder
  private questionBody() {
    Column({ space: 16 }) {
      if (this.activeQuestionId.length > 0) {
        if ((this.play.snapshot?.detail.totalLevels || 0) > 1) {
          StarwardQuestionSwiper({ pages: this.swipeableQuestionIds, currentId: this.activeQuestionId,
            leftGutter: readingGutter(this.inputs.viewportWidth, this.inputs.leftInset),
            rightGutter: readingGutter(this.inputs.viewportWidth, this.inputs.rightInset),
            swipeEnabled: this.gate.questionInteractionReady() && this.play.canMoveTo(this.play.activeIndex),
            reducedMotion: this.inputs.reducedMotion,
            content: (id: string) => { this.questionCard(id) },
            select: (id: string) => this.selectSwipedQuestion(id),
            settled: (id: string) => this.questionSwiperSettled(id) })
        } else {
          Column() {
            this.questionCard(this.activeQuestionId)
          }.width('100%').padding(readingSidePadding(this.inputs))
        }
      } else {
        Text('题目尚未解锁，请同步进度后重试。').id('gameplay-question-unavailable').width('100%')
          .padding(readingSidePadding(this.inputs)).fontSize(14).lineHeight('25.2fp').fontColor($r('app.color.muted'))
      }
      if (this.play.snapshot?.detail.status === 'completed') {
        Text('本次场次已完成。').id('gameplay-completed-state').width('100%')
          .padding(readingSidePadding(this.inputs)).fontSize(14).lineHeight('25.2fp').fontColor($r('app.color.accent_text'))
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private questionRegion() {
    Column({ space: 16 }) {
      if (this.activeQuestionId.length > 0 && (this.play.currentLevel()?.extraDisplay.length ?? 0) > 0) {
        Column() {
          StarwardQuestMessages({ groupId: 'gameplay-level-extra', items: this.play.currentLevel()?.extraDisplay ?? [] })
        }.width('100%').padding(readingSidePadding(this.inputs))
      }
      this.questionBody()
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private gameplayStatus() {
    Column({ space: this.inputs.viewportWidth <= 620 ? 14 : 16 }) {
      if (this.play.error.length > 0) {
        StarwardAssignmentRequest({ loadingId: 'gameplay-loading', loadingLabel: '正在展开你的旅程…',
          displayFont: this.inputs.displayFont, message: this.play.loading ? '' : this.play.error, reducedMotion: this.inputs.reducedMotion,
          motionEnabled: this.inputs.foreground && !this.inputs.reducedMotion &&
            !this.inputs.narrativeCovered && !this.inputs.accountCovered,
          retryable: this.gate.interactionReady(),
          retry: () => this.retryQuestion(), returnHome: () => { if (!this.gate.imageCoverVisible()) { this.leave(); } } })
      } else if (this.play.snapshot !== null && this.play.snapshot.detail.status === 'cancelled') {
        Text('本次场次已撤回').id('gameplay-cancelled').width('100%').fontFamily(this.inputs.displayFont)
          .fontSize(26).lineHeight('37.7fp').fontColor($r('app.color.strong'))
        Text('如需继续，请联系游戏管理员重新安排。').width('100%').fontSize(14).lineHeight('25.2fp')
          .fontColor($r('app.color.muted'))
        SecondaryAction({ label: '回到首页', nodeId: 'gameplay-leave', reducedMotion: this.inputs.reducedMotion,
          action: () => { if (!this.gate.imageCoverVisible()) { this.leave(); } } })
      } else {
        Text('尚未读取题目，请重新尝试。').id('gameplay-empty').width('100%')
          .fontSize(14).lineHeight('25.2fp').fontColor($r('app.color.muted'))
        PrimaryAction({ label: '重新尝试', reducedMotion: this.inputs.reducedMotion, letterSpacing: 0.96,
          actionEnabled: this.gate.interactionReady(), action: () => this.retryQuestion() })
      }
    }.width('100%').padding(readingSidePadding(this.inputs)).alignItems(HorizontalAlign.Start)
  }

  private retryQuestion(): void {
    if (!this.gate.imageCoverVisible() && this.gate.interactionReady()) { this.play.reload(); }
  }

  build() {
    Column({ space: this.inputs.viewportWidth <= 620 ? 14 : 16 }) {
      if (this.play.error.length === 0 && this.play.snapshot !== null &&
        this.play.snapshot.detail.extraDisplay.length > 0) {
        Column() {
          StarwardQuestMessages({ groupId: 'assignment-extra', items: this.play.snapshot.detail.extraDisplay })
        }.width('100%').padding(readingSidePadding(this.inputs))
      }
      if (this.play.error.length === 0 && this.play.snapshot !== null && this.play.snapshot.detail.id.length > 0 &&
        this.play.snapshot.detail.status !== 'cancelled') {
        Column({ space: 6 }) {
          if (this.play.snapshot.detail.totalLevels > 1) {
            this.questionNavigation()
          }
          this.questionRegion()
        }.width('100%')
      } else {
        this.gameplayStatus()
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
      .constraintSize({ maxWidth: GAMEPLAY_MAX_CONTENT_WIDTH + readingGutter(this.inputs.viewportWidth, this.inputs.leftInset) +
        readingGutter(this.inputs.viewportWidth, this.inputs.rightInset) })
      .padding({ top: this.topPadding, bottom: this.bottomPadding })
  }
}
