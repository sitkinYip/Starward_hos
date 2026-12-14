import { GameNotification } from '../../business/GameNotification';
import { journeyNotificationPreviewSpans } from '../../business/JourneyNotificationContent';
import { legacyPreviewKey, LegacyRichSpan } from '../../business/LegacyRichContent';
import { ErrorNotice, ReadFailureCard } from '../../ui/core/ErrorMessages';
import { StarwardEmptyState } from '../../ui/primitives/StarwardEmptyState';
import { STARWARD_RADIUS_PANEL } from '../../ui/core/StarwardRadii';
import { StarwardRefresh } from '../../ui/primitives/StarwardRefresh';
import { StarwardStackedSkeleton } from '../../ui/primitives/StarwardSkeleton';
import { JourneyNotificationsViewModel } from '../JourneyNotificationsViewModel';
import { StarwardMailboxRow } from '../StarwardMailboxRow';
import { journeyNotificationKey } from './MailboxKeys';

interface JourneyInboxRow {
  note: GameNotification;
  previewSpans: LegacyRichSpan[];
  previewKey: string;
}

@ComponentV2
export struct JourneyInboxPane {
  @Require @Param journey: JourneyNotificationsViewModel;
  @Require @Param displayFont: string;
  @Require @Param scroller: ListScroller;
  @Param active: boolean = false;
  @Param selected: boolean = false;
  @Param bottomClearance: number = 112;
  @Param reducedMotion: boolean = true;
  @Require @Param requestRefresh: () => Promise<void>;
  @Event openNote: (id: string) => void = () => {};

  @Computed
  get rows(): JourneyInboxRow[] {
    return this.journey.entries.map((note: GameNotification): JourneyInboxRow => {
      const previewSpans: LegacyRichSpan[] = journeyNotificationPreviewSpans(note.content);
      return { note, previewSpans, previewKey: legacyPreviewKey(previewSpans) };
    });
  }

  @Computed
  get interactive(): boolean { return this.active && this.selected; }

  @Computed
  get canRead(): boolean { return this.journey.readingId.length === 0 && !this.journey.clearingUnread; }

  @Builder
  private swipeAccept(id: string) {
    Button(this.journey.readingId === id ? '正在收下…' : '收下', { type: ButtonType.Normal })
      .id(`journey-notification-swipe-accept-${id}`).width(88).height('100%').padding(0)
      .borderRadius({ topRight: STARWARD_RADIUS_PANEL, bottomRight: STARWARD_RADIUS_PANEL }).clip(true)
      .fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.on_accent'))
      .backgroundColor($r('app.color.accent')).enabled(this.canRead)
      .onClick(() => { void this.journey.markRead(id); })
  }

  @Builder
  private content() {
    List({ space: 12, scroller: this.scroller }) {
      if (!this.journey.ready && this.journey.error.length === 0) {
        ListItem() {
          StarwardStackedSkeleton({ nodeId: 'journey-notifications-loading', accessibilityLabel: '正在整理旅途来信…',
            animated: this.interactive && !this.reducedMotion })
        }
      }
      if (this.journey.error.length > 0) {
        ListItem() {
          ReadFailureCard({ message: this.journey.error, nodeId: 'journey-notifications-error',
            reducedMotion: this.reducedMotion, retryId: 'journey-notifications-error-retry',
            retryable: this.interactive && !this.journey.loading && this.canRead,
            retry: () => { void this.requestRefresh(); } })
        }
      }
      ForEach(this.rows, (row: JourneyInboxRow, index: number) => {
        ListItem() {
          StarwardMailboxRow({ nodeId: `journey-notification-${row.note.id}`, sentAt: row.note.sentAt,
            title: row.note.title || row.note.popupTitle || '一封新来信', summarySpans: row.previewSpans,
            source: row.note.readAt.length === 0 ? '一封新来信' : '已收下',
            icon: row.note.readAt.length === 0 ? $r('app.media.icon_envelope') : $r('app.media.icon_envelope_open'),
            unread: row.note.readAt.length === 0, reading: !this.canRead,
            actionId: `journey-notification-actions-${row.note.id}`, motionEnabled: this.active && !this.reducedMotion,
            revealDelay: Math.min(120, index * 70), open: () => this.openNote(row.note.id),
            markRead: () => { void this.journey.markRead(row.note.id); } })
        }.width('100%')
          .swipeAction({ end: row.note.readAt.length === 0 ? () => this.swipeAccept(row.note.id) : undefined,
            edgeEffect: SwipeEdgeEffect.None })
        if (this.journey.readErrorId === row.note.id && this.journey.activeNotificationId !== row.note.id) {
          ListItem() {
            Column() {
              ErrorNotice({ message: this.journey.readErrorMessage, reducedMotion: this.reducedMotion,
                retryable: this.interactive && this.canRead,
                retry: () => { if (this.interactive) { void this.journey.markRead(row.note.id); } } })
            }.id(`journey-notification-error-${row.note.id}`).width('100%')
          }
        }
      }, (row: JourneyInboxRow) => journeyNotificationKey(row.note, row.previewKey))
      if (this.journey.ready && this.journey.error.length === 0 && this.journey.entries.length === 0) {
        ListItem() {
          StarwardEmptyState({ nodeId: 'journey-notifications-empty', title: '此刻，信箱里只有星光。',
            description: '暂时没有消息。新的来信会自动送到，不必守在这里等。', displayFont: this.displayFont })
        }
      }
      ListItem() { Column() {}.height(this.bottomClearance) }
    }.id('journey-notifications-scroll').width('100%').height('100%').scrollBar(BarState.Off)
      .contentStartOffset(16).padding({ left: 26, right: 26 }).clipContent(ContentClipMode.BOUNDARY)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  build() {
    StarwardRefresh({ refreshEnabled: this.interactive && !this.journey.loading && this.canRead,
      request: () => this.requestRefresh(), content: () => { this.content() } })
  }
}
