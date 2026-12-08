import { SessionClueEntry, StarLetterEntry } from '../../business/StarLetters';
import { ErrorNotice, ReadFailureCard } from '../../ui/core/ErrorMessages';
import { SecondaryAction } from '../../ui/primitives/SecondaryAction';
import { StarwardEmptyState } from '../../ui/primitives/StarwardEmptyState';
import { StarwardRefresh } from '../../ui/primitives/StarwardRefresh';
import { StarwardStackedSkeleton } from '../../ui/primitives/StarwardSkeleton';
import { MailboxCategoryState, MailboxFeedState, StarLettersViewModel } from '../StarLettersViewModel';
import { StarwardMailboxRow } from '../StarwardMailboxRow';
import { sessionClueKey, starLetterKey } from './MailboxKeys';

interface MailboxContinuationLabels {
  errorId: string;
  moreId: string;
  moreAccessibility: string;
  endId: string;
}

const LETTERS_CONTINUATION: MailboxContinuationLabels = {
  errorId: 'star-letters-page-error', moreId: 'star-letters-load-more', moreAccessibility: '加载更多信笺',
  endId: 'star-letters-end'
};

const CLUES_CONTINUATION: MailboxContinuationLabels = {
  errorId: 'session-clues-page-error', moreId: 'session-clues-load-more', moreAccessibility: '加载更多场次线索',
  endId: 'session-clues-end'
};

@ComponentV2
struct MailboxArchiveContinuation {
  @Require @Param feed: MailboxFeedState;
  @Require @Param labels: MailboxContinuationLabels;
  @Param canContinue: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event loadMore: () => void = () => {};

  build() {
    if (this.feed.pageError.length > 0) {
      Column() {
        ErrorNotice({ message: this.feed.pageError, reducedMotion: this.reducedMotion,
          retryable: this.canContinue && !this.feed.loading, retry: () => this.loadMore() })
      }.id(this.labels.errorId).width('100%')
    } else if (this.feed.nextCursor !== null && this.feed.error.length === 0) {
      SecondaryAction({ label: this.feed.loadingMore ? '正在加载…' : '加载更多', nodeId: this.labels.moreId,
        tone: 'soft', fullWidth: true, reducedMotion: this.reducedMotion,
        accessibilityLabel: this.feed.loadingMore ? '正在加载…' : this.labels.moreAccessibility,
        actionEnabled: this.canContinue && !this.feed.loading, action: () => this.loadMore() })
    } else if (this.feed.reachedEnd && this.feed.error.length === 0) {
      Text('没有更多了').id(this.labels.endId)
        .width('100%').fontSize(13).fontColor($r('app.color.muted')).textAlign(TextAlign.Center).padding(10)
    }
  }
}

@ComponentV2
export struct StarLettersArchivePane {
  @Require @Param feed: MailboxCategoryState<StarLetterEntry>;
  @Require @Param displayFont: string;
  @Require @Param scroller: Scroller;
  @Param active: boolean = false;
  @Param selected: boolean = false;
  @Param bottomClearance: number = 112;
  @Param reducedMotion: boolean = true;
  @Require @Param requestRefresh: () => Promise<void>;
  @Event loadMore: () => void = () => {};
  @Event openLetter: (entry: StarLetterEntry) => void = () => {};

  @Computed
  get interactive(): boolean { return this.active && this.selected; }

  private isFinale(entry: StarLetterEntry): boolean {
    return entry.origin === 'finale' && entry.sessionTitle.length > 0;
  }

  private summary(entry: StarLetterEntry): string {
    const summary: string = entry.description.trim();
    return summary === entry.title.trim() || summary === entry.sessionTitle.trim() ? '' : summary;
  }

  @Builder
  private content() {
    Scroll(this.scroller) {
      Column({ space: 10 }) {
        if (this.feed.loading && !this.feed.ready) {
          StarwardStackedSkeleton({ nodeId: 'star-letters-loading', accessibilityLabel: '正在收集旅途中的信笺…',
            animated: this.active && !this.reducedMotion })
        }
        if (this.feed.error.length > 0) {
          ReadFailureCard({ message: this.feed.error, nodeId: 'star-letters-error',
            reducedMotion: this.reducedMotion, retryable: this.interactive && !this.feed.loading,
            retry: () => { void this.requestRefresh(); } })
        } else if (this.feed.entries.length > 0) {
          Column({ space: 12 }) {
            ForEach(this.feed.entries, (entry: StarLetterEntry, index: number) => {
              StarwardMailboxRow({ nodeId: `star-letter-${entry.id}`, sentAt: entry.sentAt,
                title: this.isFinale(entry) ? entry.sessionTitle : entry.title,
                source: this.isFinale(entry) ? entry.title : entry.sessionTitle, summary: this.summary(entry),
                icon: $r('app.media.icon_sparkle'), motionEnabled: this.active && !this.reducedMotion,
                revealDelay: Math.min(120, index * 70), open: () => this.openLetter(entry) })
            }, (entry: StarLetterEntry) => starLetterKey(entry))
          }.width('100%')
        } else if (this.feed.ready) {
          StarwardEmptyState({ nodeId: 'star-letters-empty', title: '还没有抵达的星海信笺',
            description: '在场次中获得的信件与祝福，会珍藏在这里。', displayFont: this.displayFont })
        }
        MailboxArchiveContinuation({ feed: this.feed, labels: LETTERS_CONTINUATION, canContinue: this.interactive,
          reducedMotion: this.reducedMotion, loadMore: () => this.loadMore() })
      }.width('100%').padding({ top: 16, bottom: this.bottomClearance, left: 26, right: 26 })
    }.id('star-letters-scroll').width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Off)
      .clipContent(ContentClipMode.BOUNDARY)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  build() {
    StarwardRefresh({ refreshEnabled: this.interactive && !this.feed.loading,
      request: () => this.requestRefresh(), content: () => { this.content() } })
  }
}

@ComponentV2
export struct SessionCluesArchivePane {
  @Require @Param model: StarLettersViewModel;
  @Require @Param displayFont: string;
  @Require @Param scroller: Scroller;
  @Param active: boolean = false;
  @Param selected: boolean = false;
  @Param presenting: boolean = false;
  @Param selectedEntryId: string | undefined = undefined;
  @Param bottomClearance: number = 112;
  @Param reducedMotion: boolean = true;
  @Require @Param requestRefresh: () => Promise<void>;
  @Event loadMore: () => void = () => {};
  @Event openClue: (entry: SessionClueEntry) => void = () => {};
  @Event retryOpenClue: () => void = () => {};

  @Computed
  get interactive(): boolean { return this.active && this.selected; }

  @Computed
  get canLoad(): boolean { return this.interactive && this.model.openingClueId.length === 0; }

  private selectedEntryIsListed(): boolean {
    return this.model.clues.entries.some((entry: SessionClueEntry) => entry.id === this.selectedEntryId);
  }

  @Builder
  private openFailure() {
    Column() {
      ErrorNotice({ message: this.model.combinationOpenError, reducedMotion: this.reducedMotion,
        retryable: this.canLoad && !this.model.clues.loading, retry: () => this.retryOpenClue() })
    }.id('session-clues-open-error').width('100%')
  }

  @Builder
  private content() {
    Scroll(this.scroller) {
      Column({ space: 10 }) {
        if (this.model.clues.loading && !this.model.clues.ready) {
          StarwardStackedSkeleton({ nodeId: 'session-clues-loading', accessibilityLabel: '正在读取场次线索…',
            animated: this.active && !this.reducedMotion })
        }
        if (this.model.clues.error.length > 0) {
          ReadFailureCard({ message: this.model.clues.error, nodeId: 'session-clues-error',
            reducedMotion: this.reducedMotion, retryable: this.interactive && !this.model.clues.loading,
            retry: () => { void this.requestRefresh(); } })
        }
        if (this.selectedEntryId !== undefined && this.model.combinationOpenError.length > 0 &&
          !this.selectedEntryIsListed()) {
          this.openFailure()
        }
        if (this.model.clues.entries.length > 0) {
          Column({ space: 12 }) {
            ForEach(this.model.clues.entries, (entry: SessionClueEntry, index: number) => {
              Column({ space: 4 }) {
                StarwardMailboxRow({ nodeId: `session-clue-${entry.assignmentId}`, sentAt: entry.unlockedAt,
                  title: entry.sessionTitle, source: entry.title, icon: $r('app.media.icon_star_four'),
                  opening: this.interactive && !this.presenting && this.model.openingClueId === entry.id,
                  motionEnabled: this.interactive && !this.reducedMotion,
                  revealDelay: Math.min(120, index * 70), open: () => this.openClue(entry) })
                if (this.selectedEntryId === entry.id && this.model.combinationOpenError.length > 0) {
                  this.openFailure()
                }
              }.width('100%')
            }, (entry: SessionClueEntry) => sessionClueKey(entry))
          }.width('100%')
        } else if (this.model.clues.ready && this.model.clues.error.length === 0 &&
          this.model.combinationOpenError.length === 0) {
          StarwardEmptyState({ nodeId: 'session-clues-empty', title: '还没有可回看的场次线索',
            description: '通关后，已解锁的本场线索会显示在这里。', displayFont: this.displayFont })
        }
        MailboxArchiveContinuation({ feed: this.model.clues, labels: CLUES_CONTINUATION,
          canContinue: this.canLoad, reducedMotion: this.reducedMotion, loadMore: () => this.loadMore() })
      }.width('100%').alignItems(HorizontalAlign.Start)
        .padding({ top: 16, bottom: this.bottomClearance, left: 26, right: 26 })
    }.id('session-clues-scroll').width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Off)
      .clipContent(ContentClipMode.BOUNDARY)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  build() {
    StarwardRefresh({ refreshEnabled: this.canLoad && !this.model.clues.loading && !this.presenting,
      request: () => this.requestRefresh(), content: () => { this.content() } })
  }
}
