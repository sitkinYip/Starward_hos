import { SegmentButtonV2Items, UIUtils } from '@kit.ArkUI';
import { GameNotification } from '../business/GameNotification';
import { SessionClueEntry, StarLetterEntry } from '../business/StarLetters';
import { StarwardErrorToast } from '../ui/primitives/StarwardErrorToast';
import { StarwardJourneyNotificationDialog } from '../ui/primitives/StarwardJourneyNotificationDialog';
import { starwardListReveal } from '../ui/core/StarwardMotion';
import { StarwardPageHeading } from '../ui/primitives/StarwardPageHeading';
import { StarwardCapsuleSegment, StarwardPaneTabs } from '../ui/primitives/StarwardTabs';
import { JourneyNotificationsViewModel } from './JourneyNotificationsViewModel';
import { SessionClueArchiveDialog } from './SessionClueArchiveDialog';
import { StarLettersViewModel } from './StarLettersViewModel';
import { JourneyInboxPane } from './mailbox/JourneyInboxPane';
import { SessionCluesArchivePane, StarLettersArchivePane } from './mailbox/MailboxArchivePane';
import { MailboxClueReading } from './mailbox/MailboxClueReading';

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
  @Local private clueReading: MailboxClueReading = new MailboxClueReading({
    model: () => this.model, active: () => this.active && this.category === 2,
    hasPanelSpace: () => this.combinationPanelWidth >= 160 && this.combinationPanelHeight >= 120,
    revision: () => this.refreshRevision, handoffChanged: (active: boolean) => this.combinationLinkHandoffChanged(active)
  });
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

  aboutToAppear(): void { this.updateUnreadTab(); }

  aboutToDisappear(): void {
    this.clearRefreshToast();
    this.inboxReadingRevision++;
    this.clueReading.clear();
  }

  @Monitor('active', 'category', 'playerId', 'combinationScopeActive')
  refreshScopeChanged(changes: IMonitor): void {
    this.clearRefreshToast();
    this.inboxReadingRevision++;
    this.clueReading.syncScope(this.combinationScopeActive && this.category === 2 && !changes.dirty.includes('playerId'),
      this.active);
  }

  @Monitor('journey.entries')
  private updateUnreadTab(): void {
    const unread: number = this.journey.unreadCount;
    this.sections[0].text = unread > 0 ? `旅途来信 · ${unread}` : '旅途来信';
    this.sections[0].accessibilityText = unread > 0 ? `旅途来信，${unread} 封未读` : '旅途来信';
  }

  private clearRefreshToast(): void {
    this.refreshRevision++;
    this.refreshToast.dismiss();
  }

  private async refreshMailbox(category: number): Promise<void> {
    if (!this.active || this.category !== category || this.clueReading.clue !== null) { return; }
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

  private async loadMore(category: 1 | 2): Promise<void> {
    if (!this.active || this.category !== category || this.clueReading.clue !== null) { return; }
    await this.model.loadMore(category === 2 ? 'session_clues' : 'star_letters');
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
    try { this.journeyScroller.closeAllSwipeActions(); } catch { /* 原生列表可能正在重新布局。 */ }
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
  private journeyPane() {
    JourneyInboxPane({ journey: this.journey, scroller: this.journeyScroller, displayFont: this.displayFont,
      active: this.active, selected: this.category === 0, bottomClearance: this.bottomClearance,
      reducedMotion: this.reducedMotion, requestRefresh: () => this.refreshMailbox(0),
      openNote: (id: string) => this.openJourneyNote(id) })
  }

  @Builder
  private archivePane() {
    StarLettersArchivePane({ feed: this.model.letters, scroller: this.scroller, displayFont: this.displayFont,
      active: this.active, selected: this.category === 1, bottomClearance: this.bottomClearance,
      reducedMotion: this.reducedMotion, requestRefresh: () => this.refreshMailbox(1),
      loadMore: () => { void this.loadMore(1); }, openLetter: (entry: StarLetterEntry) => {
        if (this.active && this.category === 1) { this.openLetter(entry); }
      } })
  }

  @Builder
  private combinationPane() {
    SessionCluesArchivePane({ model: this.model, scroller: this.combinationScroller, displayFont: this.displayFont,
      active: this.active, selected: this.category === 2, bottomClearance: this.bottomClearance,
      reducedMotion: this.reducedMotion, selectedEntryId: this.clueReading.entry?.id,
      presenting: this.clueReading.clue !== null, requestRefresh: () => this.refreshMailbox(2),
      loadMore: () => { void this.loadMore(2); }, openClue: (entry: SessionClueEntry) => { void this.clueReading.open(entry); },
      retryOpenClue: () => { void this.clueReading.retry(() => this.refreshMailbox(2)); } })
  }

  build() {
    Column() {
      Column() {
        StarwardPageHeading({ title: '来信', nodeId: 'star-letters-heading',
          unreadCount: this.category === 2 ? 0 : this.journey.unreadCount,
          clearingUnread: this.journey.clearingUnread, clearUnread: () => { void this.clearUnread(); } })
          .margin({ bottom: 16 })
      }.width('100%').padding({ left: 20, right: 20 })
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
      SessionClueArchiveDialog({ clue: this.clueReading.clue,
        ownerKey: `${this.playerId}:${this.clueReading.entry?.id ?? ''}`, active: this.active && this.category === 2,
        scopeActive: this.combinationScopeActive && this.category === 2,
        panelWidth: this.combinationPanelWidth, maxHeight: this.combinationPanelHeight, reducedMotion: this.reducedMotion,
        close: () => { this.clueReading.close(); },
        linkHandoffChanged: (active: boolean) => this.clueReading.setLinkHandoff(active),
        revalidateAfterLink: () => { void this.clueReading.revalidateAfterLink(); } })
    }.id('star-letters-page').width('100%').height('100%').padding({ top: 16 })
      .opacity(!this.active || this.reducedMotion || this.revealed ? 1 : 0)
      .translate({ y: !this.active || this.reducedMotion || this.revealed ? 0 : 14 })
      .animation(starwardListReveal(this.active && !this.reducedMotion))
      .onAppear(() => {
        try { UIUtils.applySync(() => { this.revealed = true; }); } catch { this.revealed = true; }
      })
  }
}
