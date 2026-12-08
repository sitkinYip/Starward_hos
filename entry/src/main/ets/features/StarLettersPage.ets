import { curves, SegmentButtonV2Items, UIUtils } from '@kit.ArkUI';
import { GameNotification } from '../business/GameNotification';
import { GameplayClue } from '../business/GameplayModels';
import { journeyNotificationPreview } from '../business/JourneyNotificationContent';
import { SessionClueEntry, StarLetterEntry } from '../business/StarLetters';
import { ErrorNotice, ReadFailureCard } from '../ui/ErrorMessages';
import { SecondaryAction } from '../ui/SecondaryAction';
import { StarwardErrorToast } from '../ui/StarwardErrorToast';
import { StarwardJourneyNotificationDialog } from '../ui/StarwardJourneyNotificationDialog';
import { starwardListReveal } from '../ui/StarwardMotion';
import { StarwardPageHeading } from '../ui/StarwardPageHeading';
import { StarwardRefresh } from '../ui/StarwardRefresh';
import { StarwardCapsuleSegment, StarwardPaneTabs } from '../ui/StarwardTabs';
import { STARWARD_RADIUS_CONTROL, STARWARD_RADIUS_PANEL } from '../ui/StarwardRadii';
import { JourneyNotificationsViewModel } from './JourneyNotificationsViewModel';
import { SessionClueArchiveDialog } from './SessionClueArchiveDialog';
import { StarLettersViewModel } from './StarLettersViewModel';
import { StarwardMailboxRow } from './StarwardMailboxRow';

@ComponentV2
struct StarLettersSkeleton {
  @Param animated: boolean = false;
  @Local private pulsed: boolean = false;

  build() {
    Row({ space: 16 }) {
      Column().width(70).height(110).borderRadius(STARWARD_RADIUS_CONTROL).backgroundColor($r('app.color.accent_soft'))
      Column({ space: 16 }) {
        Column().width('100%').height(47).borderRadius(STARWARD_RADIUS_CONTROL)
          .backgroundColor($r('app.color.accent_soft'))
        Column().width('65%').height(47).borderRadius(STARWARD_RADIUS_CONTROL)
          .backgroundColor($r('app.color.accent_soft'))
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.width('100%').constraintSize({ minHeight: 160 }).padding(24).alignItems(VerticalAlign.Center)
      .backgroundColor($r('app.color.glass_card_top'))
      .border({ width: 1, color: $r('app.color.border'), radius: STARWARD_RADIUS_PANEL })
      .opacity(this.animated ? (this.pulsed ? 0.85 : 0.4) : 1).accessibilityLevel('no-hide-descendants')
      .onAppear(() => {
        if (this.animated) {
          this.getUIContext().animateTo({ duration: 1000, iterations: -1, playMode: PlayMode.Alternate,
            curve: curves.cubicBezierCurve(0.32, 0.72, 0, 1) }, () => {
            try { UIUtils.applySync(() => { this.pulsed = true; }); } catch { this.pulsed = true; }
          });
        }
      })
  }
}

@ComponentV2
export struct StarLettersPage {
  @Require @Param model: StarLettersViewModel;
  @Require @Param journey: JourneyNotificationsViewModel;
  @Require @Param playerId: string;
  @Require @Param displayFont: string;
  @Param bottomClearance: number = 112;
  @Param combinationScopeActive: boolean = false;
  @Param combinationPanelWidth: number = 0;
  @Param combinationPanelHeight: number = 0;
  @Param reducedMotion: boolean = true;
  @Param active: boolean = true;
  @Param category: number = 0;
  @Event categoryChanged: (index: number) => void = () => {};
  @Event openLetter: (entry: StarLetterEntry) => void = () => {};
  @Event openInternalLink: (href: string) => boolean = () => false;
  @Event combinationLinkHandoffChanged: (active: boolean) => void = () => {};
  @Local private revealed: boolean = false;
  @Local private combinationClue: GameplayClue | null = null;
  @Local private combinationEntry: SessionClueEntry | null = null;
  private readonly scroller: Scroller = new Scroller();
  private readonly combinationScroller: Scroller = new Scroller();
  private readonly journeyScroller: ListScroller = new ListScroller();
  private readonly refreshToast: StarwardErrorToast = new StarwardErrorToast();
  private readonly sections: SegmentButtonV2Items = new SegmentButtonV2Items([
    { text: '旅途来信', accessibilityText: '旅途来信' }, { text: '星海信笺', accessibilityText: '星海信笺' },
    { text: '场次线索', accessibilityText: '场次线索' }
  ]);
  private refreshRevision: number = 0;
  private inboxReadingRevision: number = 0;
  private combinationLinkHandoff: boolean = false;

  aboutToAppear(): void { this.updateUnreadTab(); }

  aboutToDisappear(): void {
    this.clearRefreshToast();
    this.inboxReadingRevision++;
    this.clearCombinationPreview();
  }

  @Monitor('active', 'category', 'playerId', 'combinationScopeActive')
  refreshScopeChanged(changes: IMonitor): void {
    this.clearRefreshToast();
    this.inboxReadingRevision++;
    if (!this.combinationScopeActive || this.category !== 2 || changes.dirty.includes('playerId') ||
      (!this.active && !this.combinationLinkHandoff)) {
      this.clearCombinationPreview();
    }
  }

  private clearCombinationPreview(): void {
    this.model.cancelOpenCombination();
    this.combinationEntry = null;
    this.combinationClue = null;
    this.onCombinationLinkHandoff(false);
  }

  private onCombinationLinkHandoff(active: boolean): void {
    if (active === this.combinationLinkHandoff) { return; }
    this.combinationLinkHandoff = active;
    this.combinationLinkHandoffChanged(active);
  }

  @Monitor('journey.entries')
  private updateUnreadTab(): void {
    const unread: number = this.journey.unreadCount;
    this.sections[0].text = unread > 0 ? `旅途来信 · ${unread}` : '旅途来信';
    this.sections[0].accessibilityText = unread > 0 ? `旅途来信，${unread} 封未读` : '旅途来信';
  }

  private isFinale(entry: StarLetterEntry): boolean {
    return entry.origin === 'finale' && entry.sessionTitle.length > 0;
  }

  private archiveSummary(entry: StarLetterEntry): string {
    const summary: string = entry.description.trim();
    return summary === entry.title.trim() || summary === entry.sessionTitle.trim() ? '' : summary;
  }

  private clearRefreshToast(): void {
    this.refreshRevision++;
    this.refreshToast.dismiss();
  }

  private async refreshMailbox(category: number): Promise<void> {
    if (!this.active || this.category !== category || this.combinationClue !== null) { return; }
    if (category === 0 && (this.journey.loading || this.journey.readingId.length > 0 || this.journey.clearingUnread)) {
      return;
    }
    if (category === 1 && this.model.letters.loading) { return; }
    if (category === 2 && (this.model.clues.loading || this.model.openingClueId.length > 0)) { return; }
    this.clearRefreshToast();
    const revision: number = this.refreshRevision;
    const message: string = category === 0 ? await this.journey.refresh() :
      await this.model.refresh(category === 2 ? 'session_clues' : 'star_letters');
    if (message.length > 0 && this.active && this.category === category && revision === this.refreshRevision) {
      this.refreshToast.show(this.getUIContext(), message, this.bottomClearance);
    }
  }

  private async loadMore(combinations: boolean): Promise<void> {
    if (!this.active || this.category !== (combinations ? 2 : 1) || this.combinationClue !== null) { return; }
    await this.model.loadMore(combinations ? 'session_clues' : 'star_letters');
  }

  private selectedCombinationIsListed(): boolean {
    const id: string = this.combinationEntry?.id ?? '';
    return this.model.clues.entries.some((item: SessionClueEntry) => item.id === id);
  }

  private async retryCombination(): Promise<void> {
    if (this.combinationEntry !== null && this.selectedCombinationIsListed()) {
      await this.openCombination(this.combinationEntry);
    } else {
      await this.refreshMailbox(2);
    }
  }

  private async openCombination(entry: SessionClueEntry | null): Promise<void> {
    if (entry === null || !this.active || this.category !== 2 || this.combinationClue !== null ||
      this.model.openingClueId.length > 0 || this.model.clues.loading || this.combinationPanelWidth < 160 ||
      this.combinationPanelHeight < 120) { return; }
    const revision: number = this.refreshRevision;
    this.combinationEntry = entry;
    const clue: GameplayClue | null = await this.model.openCombination(entry);
    if (this.active && this.category === 2 && revision === this.refreshRevision) {
      this.combinationClue = clue;
    }
  }

  private async revalidateCombinationAfterLink(): Promise<void> {
    const entry: SessionClueEntry | null = this.combinationEntry;
    const clue: GameplayClue | null = this.combinationClue;
    if (!this.active || this.category !== 2 || entry === null || clue === null) { return; }
    const authorized: GameplayClue | null = await this.model.openCombination(entry);
    if (this.active && this.category === 2 && this.combinationEntry === entry && this.combinationClue === clue &&
      (authorized === null || JSON.stringify(authorized) !== JSON.stringify(clue))) {
      this.combinationClue = null;
    }
  }

  private closeJourneyNote(id: string): void {
    if (id === this.journey.activeNotificationId) {
      this.inboxReadingRevision++;
      this.journey.close();
    }
  }

  private openJourneyNote(id: string): void {
    if (!this.active || this.category !== 0) { return; }
    this.inboxReadingRevision++;
    try { this.journeyScroller.closeAllSwipeActions(); } catch { /* The list may be finishing a native relayout. */ }
    this.journey.open(id);
  }

  private async acknowledgeJourneyNote(id: string): Promise<void> {
    const current: GameNotification | null = this.journey.current;
    if (id !== current?.id || !this.active || this.category !== 0) { return; }
    const revision: number = this.inboxReadingRevision;
    const acknowledged: boolean = current.readAt.length > 0 || await this.journey.markRead(id);
    if (acknowledged && revision === this.inboxReadingRevision) { this.closeJourneyNote(id); }
  }

  private async clearUnread(): Promise<void> {
    if (!this.active || this.journey.clearingUnread || this.journey.readingId.length > 0) { return; }
    const owner: string = this.playerId;
    this.clearRefreshToast();
    const revision: number = this.refreshRevision;
    const completed: boolean = await this.journey.markAllRead();
    if (!completed && this.active && owner === this.playerId && revision === this.refreshRevision) {
      this.refreshToast.show(this.getUIContext(), '部分来信未能标为已读，请重试。', this.bottomClearance);
    }
  }

  @Builder
  private heading() {
    StarwardPageHeading({ title: '来信', nodeId: 'star-letters-heading',
      unreadCount: this.category === 2 ? 0 : this.journey.unreadCount,
      clearingUnread: this.journey.clearingUnread, clearUnread: () => { void this.clearUnread(); } }).margin({ bottom: 16 })
  }

  @Builder
  private loading(combinations: boolean) {
    Column({ space: 16 }) {
      if (this.active && !this.reducedMotion) {
        StarLettersSkeleton({ animated: true })
        StarLettersSkeleton({ animated: true })
      } else {
        StarLettersSkeleton()
        StarLettersSkeleton()
      }
    }.id(combinations ? 'session-clues-loading' : 'star-letters-loading').width('100%')
      .accessibilityText(combinations ? '正在读取场次线索…' : '正在收集旅途中的信笺…')
  }

  @Builder
  private empty(combinations: boolean) {
    Column({ space: 16 }) {
      Image($r('app.media.icon_compass_thin')).width(64).height(64)
        .objectFit(ImageFit.Contain).fillColor($r('app.color.accent_muted')).accessibilityLevel('no')
      Text(combinations ? '还没有可回看的场次线索' : '还没有抵达的星海信笺')
        .fontFamily(this.displayFont).fontSize(21).lineHeight('31.5fp')
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.strong')).textAlign(TextAlign.Center)
      Text(combinations ? '通关后，已解锁的本场线索会显示在这里。' : '在场次中获得的信件与祝福，会珍藏在这里。')
        .fontSize(13).lineHeight('24.7fp')
        .fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
    }.id(combinations ? 'session-clues-empty' : 'star-letters-empty').width('100%').constraintSize({ minHeight: 280 })
      .padding({ top: 32, bottom: 32, left: 20, right: 20 }).justifyContent(FlexAlign.Center)
      .backgroundColor($r('app.color.glass_card_top'))
      .border({ width: 1, radius: STARWARD_RADIUS_PANEL, color: $r('app.color.border') })
  }

  @Builder
  private archiveContinuation(combinations: boolean) {
    if ((combinations ? this.model.clues.pageError : this.model.letters.pageError).length > 0) {
      Column() {
        ErrorNotice({ message: combinations ? this.model.clues.pageError : this.model.letters.pageError,
          reducedMotion: this.reducedMotion,
          retryable: this.active && this.category === (combinations ? 2 : 1) &&
            !(combinations ? this.model.clues.loading || this.model.openingClueId.length > 0 : this.model.letters.loading),
          retry: () => { void this.loadMore(combinations); } })
      }.id(combinations ? 'session-clues-page-error' : 'star-letters-page-error').width('100%')
    } else if ((combinations ? this.model.clues.nextCursor : this.model.letters.nextCursor) !== null &&
      (combinations ? this.model.clues.error : this.model.letters.error).length === 0) {
      SecondaryAction({ label: (combinations ? this.model.clues.loadingMore : this.model.letters.loadingMore) ?
        '正在加载…' : '加载更多', nodeId: combinations ? 'session-clues-load-more' : 'star-letters-load-more',
        tone: 'soft', fullWidth: true, reducedMotion: this.reducedMotion,
        accessibilityLabel: (combinations ? this.model.clues.loadingMore : this.model.letters.loadingMore) ?
          '正在加载…' : combinations ? '加载更多场次线索' : '加载更多信笺',
        actionEnabled: this.active && this.category === (combinations ? 2 : 1) &&
          !(combinations ? this.model.clues.loading || this.model.openingClueId.length > 0 : this.model.letters.loading),
        action: () => { void this.loadMore(combinations); } })
    } else if ((combinations ? this.model.clues.reachedEnd : this.model.letters.reachedEnd) &&
      (combinations ? this.model.clues.error : this.model.letters.error).length === 0) {
      Text('没有更多了').id(combinations ? 'session-clues-end' : 'star-letters-end')
        .width('100%').fontSize(13).fontColor($r('app.color.muted')).textAlign(TextAlign.Center).padding(10)
    }
  }

  @Builder
  private scrollContent() {
    Scroll(this.scroller) {
      Column({ space: 10 }) {
        if (this.model.letters.loading && !this.model.letters.ready) {
          this.loading(false)
        }
        if (this.model.letters.error.length > 0) {
          ReadFailureCard({ message: this.model.letters.error, nodeId: 'star-letters-error',
            reducedMotion: this.reducedMotion,
            retryable: this.active && this.category === 1 && !this.model.letters.loading,
            retry: () => { void this.refreshMailbox(1); } })
        } else if (this.model.letters.entries.length > 0) {
          Column({ space: 12 }) {
            ForEach(this.model.letters.entries, (entry: StarLetterEntry, index: number) => {
              StarwardMailboxRow({ nodeId: `star-letter-${entry.id}`, sentAt: entry.sentAt,
                title: this.isFinale(entry) ? entry.sessionTitle : entry.title,
                source: this.isFinale(entry) ? entry.title : entry.sessionTitle, summary: this.archiveSummary(entry),
                icon: $r('app.media.icon_sparkle'), motionEnabled: this.active && !this.reducedMotion,
                revealDelay: Math.min(120, index * 70), open: () => {
                  if (this.active && this.category === 1) { this.openLetter(entry); }
                } })
            }, (entry: StarLetterEntry) => JSON.stringify(entry))
          }.width('100%')
        } else if (this.model.letters.ready) {
          this.empty(false)
        }
        this.archiveContinuation(false)
      }.width('100%').padding({ top: 16, bottom: this.bottomClearance, left: 26, right: 26 })
    }.id('star-letters-scroll').width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Off)
      .clipContent(ContentClipMode.BOUNDARY)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  @Builder
  private journeyEmpty() {
    Column({ space: 16 }) {
      Image($r('app.media.icon_compass_thin')).width(64).height(64)
        .objectFit(ImageFit.Contain).fillColor($r('app.color.accent_muted')).accessibilityLevel('no')
      Text('此刻，信箱里只有星光。').fontFamily(this.displayFont).fontSize(21).lineHeight('31.5fp')
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.strong')).textAlign(TextAlign.Center)
      Text('暂时没有消息。新的来信会自动送到，不必守在这里等。').fontSize(13).lineHeight('24.7fp')
        .fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
    }.id('journey-notifications-empty').width('100%').constraintSize({ minHeight: 280 })
      .padding({ top: 32, bottom: 32, left: 20, right: 20 }).justifyContent(FlexAlign.Center)
      .backgroundColor($r('app.color.glass_card_top'))
      .border({ width: 1, radius: STARWARD_RADIUS_PANEL, color: $r('app.color.border') })
  }

  @Builder
  private swipeAccept(id: string) {
    Button(this.journey.readingId === id ? '正在收下…' : '收下', { type: ButtonType.Normal })
      .id(`journey-notification-swipe-accept-${id}`).width(88).height('100%').padding(0)
      .borderRadius({ topRight: STARWARD_RADIUS_PANEL, bottomRight: STARWARD_RADIUS_PANEL }).clip(true)
      .fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.on_accent'))
      .backgroundColor($r('app.color.accent')).enabled(this.journey.readingId.length === 0 && !this.journey.clearingUnread)
      .onClick(() => { void this.journey.markRead(id); })
  }

  @Builder
  private journeyScroll() {
    List({ space: 12, scroller: this.journeyScroller }) {
      if (!this.journey.ready && this.journey.error.length === 0) {
        ListItem() {
          Column({ space: 16 }) {
            if (this.active && this.category === 0 && !this.reducedMotion) {
              StarLettersSkeleton({ animated: true })
              StarLettersSkeleton({ animated: true })
            } else {
              StarLettersSkeleton()
              StarLettersSkeleton()
            }
          }.id('journey-notifications-loading').width('100%').accessibilityText('正在整理旅途来信…')
        }
      }
      if (this.journey.error.length > 0) {
        ListItem() {
          ReadFailureCard({ message: this.journey.error, nodeId: 'journey-notifications-error',
            reducedMotion: this.reducedMotion,
            retryId: 'journey-notifications-error-retry', retryable: this.active && this.category === 0 &&
              !this.journey.loading && this.journey.readingId.length === 0 && !this.journey.clearingUnread,
            retry: () => { void this.refreshMailbox(0); } })
        }
      }
      ForEach(this.journey.entries, (note: GameNotification, index: number) => {
        ListItem() {
          StarwardMailboxRow({ nodeId: `journey-notification-${note.id}`, sentAt: note.sentAt,
            title: note.title || note.popupTitle || '一封新来信', summary: journeyNotificationPreview(note.content),
            source: note.readAt.length === 0 ? '一封新来信' : '已收下',
            icon: note.readAt.length === 0 ? $r('app.media.icon_envelope') : $r('app.media.icon_envelope_open'),
            unread: note.readAt.length === 0, reading: this.journey.readingId.length > 0 || this.journey.clearingUnread,
            actionId: `journey-notification-actions-${note.id}`, motionEnabled: this.active && !this.reducedMotion,
            revealDelay: Math.min(120, index * 70), open: () => this.openJourneyNote(note.id),
            markRead: () => { void this.journey.markRead(note.id); } })
        }.width('100%')
          .swipeAction({ end: note.readAt.length === 0 ? () => this.swipeAccept(note.id) : undefined,
            edgeEffect: SwipeEdgeEffect.None })
        if (this.journey.readErrorId === note.id && this.journey.activeNotificationId !== note.id) {
          ListItem() {
            Column() {
              ErrorNotice({ message: this.journey.readErrorMessage, reducedMotion: this.reducedMotion,
                retryable: this.active && this.category === 0 &&
                this.journey.readingId.length === 0 && !this.journey.clearingUnread,
                retry: () => { if (this.active && this.category === 0) { void this.journey.markRead(note.id); } } })
            }.id(`journey-notification-error-${note.id}`).width('100%')
          }
        }
      }, (note: GameNotification) => JSON.stringify(note))
      if (this.journey.ready && this.journey.error.length === 0 && this.journey.entries.length === 0) {
        ListItem() { this.journeyEmpty() }
      }
      ListItem() { Column() {}.height(this.bottomClearance) }
    }.id('journey-notifications-scroll').width('100%').height('100%').scrollBar(BarState.Off)
      .contentStartOffset(16).padding({ left: 26, right: 26 }).clipContent(ContentClipMode.BOUNDARY)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  @Builder
  private journeyPane() {
    StarwardRefresh({ refreshEnabled: this.active && this.category === 0 && !this.journey.loading &&
      this.journey.readingId.length === 0 && !this.journey.clearingUnread,
      request: () => this.refreshMailbox(0), content: () => { this.journeyScroll() } })
  }

  @Builder
  private archivePane() {
    StarwardRefresh({ refreshEnabled: this.active && this.category === 1 && !this.model.letters.loading,
      request: () => this.refreshMailbox(1), content: () => { this.scrollContent() } })
  }

  @Builder
  private combinationOpenFailure() {
    Column() {
      ErrorNotice({ message: this.model.combinationOpenError, reducedMotion: this.reducedMotion,
        retryable: this.active && this.category === 2 &&
        !this.model.clues.loading && this.model.openingClueId.length === 0,
        retry: () => { void this.retryCombination(); } })
    }.id('session-clues-open-error').width('100%')
  }

  @Builder
  private combinationContent() {
    Scroll(this.combinationScroller) {
      Column({ space: 10 }) {
        if (this.model.clues.loading && !this.model.clues.ready) {
          this.loading(true)
        }
        if (this.model.clues.error.length > 0) {
          ReadFailureCard({ message: this.model.clues.error, nodeId: 'session-clues-error',
            reducedMotion: this.reducedMotion,
            retryable: this.active && this.category === 2 && !this.model.clues.loading,
            retry: () => { void this.refreshMailbox(2); } })
        }
        if (this.combinationEntry !== null && this.model.combinationOpenError.length > 0 &&
          !this.selectedCombinationIsListed()) {
          this.combinationOpenFailure()
        }
        if (this.model.clues.entries.length > 0) {
          Column({ space: 12 }) {
            ForEach(this.model.clues.entries, (entry: SessionClueEntry, index: number) => {
              Column({ space: 4 }) {
                StarwardMailboxRow({ nodeId: `session-clue-${entry.assignmentId}`, sentAt: entry.unlockedAt,
                  title: entry.sessionTitle, source: entry.title, icon: $r('app.media.icon_star_four'),
                  opening: this.active && this.category === 2 && this.combinationClue === null &&
                    this.model.openingClueId === entry.id,
                  motionEnabled: this.active && this.category === 2 && !this.reducedMotion,
                  revealDelay: Math.min(120, index * 70), open: () => { void this.openCombination(entry); } })
                if (this.combinationEntry?.id === entry.id && this.model.combinationOpenError.length > 0) {
                  this.combinationOpenFailure()
                }
              }.width('100%')
            }, (entry: SessionClueEntry) => JSON.stringify(entry))
          }.width('100%')
        } else if (this.model.clues.ready && this.model.clues.error.length === 0 &&
          this.model.combinationOpenError.length === 0) {
          this.empty(true)
        }
        this.archiveContinuation(true)
      }.width('100%').alignItems(HorizontalAlign.Start)
        .padding({ top: 16, bottom: this.bottomClearance, left: 26, right: 26 })
    }.id('session-clues-scroll').width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Off)
      .clipContent(ContentClipMode.BOUNDARY)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  @Builder
  private combinationPane() {
    StarwardRefresh({ refreshEnabled: this.active && this.category === 2 && !this.model.clues.loading &&
      this.model.openingClueId.length === 0 && this.combinationClue === null,
      request: () => this.refreshMailbox(2), content: () => { this.combinationContent() } })
  }

  build() {
    Column() {
      Column() { this.heading() }.width('100%').padding({ left: 20, right: 20 })
      Column() {
        StarwardCapsuleSegment({ items: this.sections, selectedIndex: this.category, reducedMotion: this.reducedMotion,
          nodeId: 'mailbox-segment', selectionChanged: (index: number) => this.categoryChanged(index) })
      }.width('100%').padding({ left: 20, right: 20 }).margin({ bottom: 4 })
      StarwardPaneTabs({ selectedIndex: this.category, reducedMotion: this.reducedMotion, nodeId: 'mailbox-panes',
        selectionChanged: (index: number) => this.categoryChanged(index),
        first: () => { this.journeyPane() }, second: () => { this.archivePane() },
        showThird: true, third: () => { this.combinationPane() }
      }).layoutWeight(1)
      StarwardJourneyNotificationDialog({ note: this.journey.current, playerId: this.playerId,
        active: this.active && this.category === 0,
        displayFont: this.displayFont, reducedMotion: this.reducedMotion,
        pending: this.journey.activeNotificationId.length > 0 && this.journey.readingId.length > 0,
        error: this.journey.readErrorId === this.journey.activeNotificationId ? this.journey.readErrorMessage : '',
        acknowledgeLabel: (this.journey.current?.readAt.length ?? 0) > 0 ? '关闭信件' :
          this.journey.current?.buttonText || '收下这封信', close: (id: string) => this.closeJourneyNote(id),
        acknowledge: (id: string) => { void this.acknowledgeJourneyNote(id); },
        openInternalLink: (href: string) => this.openInternalLink(href) })
      SessionClueArchiveDialog({ clue: this.combinationClue,
        ownerKey: `${this.playerId}:${this.combinationEntry?.id ?? ''}`, active: this.active && this.category === 2,
        scopeActive: this.combinationScopeActive && this.category === 2,
        panelWidth: this.combinationPanelWidth, maxHeight: this.combinationPanelHeight, reducedMotion: this.reducedMotion,
        close: () => { this.combinationClue = null; },
        linkHandoffChanged: (active: boolean) => this.onCombinationLinkHandoff(active),
        revalidateAfterLink: () => { void this.revalidateCombinationAfterLink(); } })
    }.id('star-letters-page').width('100%').height('100%').padding({ top: 16 })
      .opacity(!this.active || this.reducedMotion || this.revealed ? 1 : 0)
      .translate({ y: !this.active || this.reducedMotion || this.revealed ? 0 : 14 })
      .animation(starwardListReveal(this.active && !this.reducedMotion))
      .onAppear(() => {
        try { UIUtils.applySync(() => { this.revealed = true; }); } catch { this.revealed = true; }
      })
  }
}
