import { AvatarImage, AssignmentSummary } from '../../business/Models';
import { ReadFailureCard } from '../../ui/core/ErrorMessages';
import { STARWARD_LOBBY_TITLE_HEIGHT, StarwardLobbyHeader } from './StarwardLobbyHeader';
import { StarwardMaterial } from '../../ui/core/StarwardMaterial';
import { StarwardPageHeading } from '../../ui/primitives/StarwardPageHeading';
import { STARWARD_RADIUS_PANEL } from '../../ui/core/StarwardRadii';
import { StarwardRefresh } from '../../ui/primitives/StarwardRefresh';
import { StarwardSyncNotice } from '../../ui/primitives/StarwardSyncNotice';
import { StarwardJourneyTabs, StarwardSyncNote } from '../../ui/primitives/StarwardTabs';
import { AppSessionViewModel } from '../AppSessionViewModel';
import { StarwardJourneyCard, StarwardJourneyLoading } from '../StarwardJourneyCard';
import { assignmentCardKey } from '../mailbox/MailboxKeys';
import { assignmentLevelLabel, assignmentTimeLabel } from './AssignmentLabels';

@ComponentV2
export struct LobbySyncNoticeBanner {
  @Require @Param vm: AppSessionViewModel;
  @Require @Param leftInset: number;
  @Require @Param rightInset: number;
  @Require @Param reducedMotion: boolean;

  build() {
    Column() {
      StarwardSyncNotice({ nodePrefix: 'lobby-sync-notice', reducedMotion: this.reducedMotion,
        dismiss: () => this.vm.dismissLobbySyncNotice() })
    }.width('100%').alignItems(HorizontalAlign.Center)
      .padding({ left: 16 + this.leftInset, right: 16 + this.rightInset })
      .hitTestBehavior(HitTestMode.Transparent)
  }
}

@ComponentV2
export struct LobbyPage {
  @Require @Param vm: AppSessionViewModel;
  @Require @Param unreadAssignmentIds: string[];
  @Require @Param viewportWidth: number;
  @Require @Param topInset: number;
  @Require @Param leftInset: number;
  @Require @Param rightInset: number;
  @Require @Param bottomClearance: number;
  @Param history: boolean = false;
  @Param selected: boolean = false;
  @Param active: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event historyChanged: (history: boolean) => void = () => {};
  @Event openAssignment: (id: string) => void = () => {};
  @Event clearUnread: () => void = () => {};
  @Event openPassport: () => void = () => {};
  private readonly lobbyTitlePaths: NavPathStack = new NavPathStack();

  private visibleItems(history: boolean): AssignmentSummary[] {
    return this.vm.items.filter((item: AssignmentSummary) => history ?
      item.status === 'completed' || item.status === 'cancelled' :
      item.status === 'assigned' || item.status === 'active');
  }

  @Builder
  emptyState(history: boolean) {
    Column({ space: 16 }) {
      Image($r('app.media.icon_compass_thin')).width(64).height(64).fillColor($r('app.color.accent_muted'))
        .objectFit(ImageFit.Contain).accessibilityLevel('no')
      Text(history ? '故事的第一页，还空着。' : '下一场奇遇，正在酝酿。')
        .fontSize(21).fontWeight(FontWeight.Medium).lineHeight('31.5fp')
        .fontColor($r('app.color.strong')).textAlign(TextAlign.Center)
      Text(history ? '完成一场冒险，就会在这里留下你的足迹。' :
        '还没有待玩场次。找游戏管理员领取你的旅程，新的邀请会自动出现在这里。')
        .fontSize(13).lineHeight('24.7fp').fontColor($r('app.color.muted')).textAlign(TextAlign.Center)
    }.id(history ? 'journey-history-empty' : 'journey-current-empty').width('100%')
      .constraintSize({ minHeight: 280 }).padding({ top: 32, bottom: 32, left: 20, right: 20 })
      .justifyContent(FlexAlign.Center)
      .backgroundColor($r('app.color.accent_faint')).borderRadius(STARWARD_RADIUS_PANEL)
  }

  @Builder
  journeyScroll(history: boolean) {
    Scroll() {
      Column({ space: 14 }) {
        if (this.vm.listBusy && !this.vm.lobbyHasList) {
          StarwardJourneyLoading({ animated: history === this.history && this.active && !this.reducedMotion })
        } else if (!this.vm.lobbyHasList) {
          ReadFailureCard({ message: this.vm.listError, reducedMotion: this.reducedMotion,
            retry: () => { void this.vm.refresh(); } })
        }
        if (this.vm.lobbyHasList && this.visibleItems(history).length === 0) {
          this.emptyState(history)
        }
        // 场次卡按服务端列表确定身份，时钟更新沿用原卡片。
        ForEach(this.visibleItems(history), (item: AssignmentSummary, index: number) => {
          StarwardJourneyCard({ item, rank: this.vm.player.level.order, now: this.vm.now,
            unread: !history && this.unreadAssignmentIds.includes(item.id),
            levelLabel: assignmentLevelLabel(item), order: index,
            opensAtText: item.startsAt.length > 0 ? assignmentTimeLabel(item.startsAt) : '',
            closesAtText: item.endsAt.length > 0 ? assignmentTimeLabel(item.endsAt) : '',
            active: history === this.history && this.active, reducedMotion: this.reducedMotion,
            open: (id: string) => this.openAssignment(id) })
        }, (item: AssignmentSummary, index: number) => assignmentCardKey(item, index))
        StarwardSyncNote({ tailClearance: this.bottomClearance })
      }.width('100%').padding({ left: 24, right: 24, top: 16 })
    }.id(history ? 'history-scroll' : 'current-scroll').width('100%').height('100%')
      .scrollBar(BarState.Off).align(Alignment.Top).clipContent(ContentClipMode.BOUNDARY)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
  }

  @Builder
  journeyList(history: boolean) {
    StarwardRefresh({ refreshEnabled: this.vm.gate === 'home' && !this.vm.listBusy,
      request: async () => { await this.vm.refresh(); },
      content: () => { this.journeyScroll(history) }
    })
  }

  @Builder
  currentJourneys() {
    this.journeyList(false)
  }

  @Builder
  pastJourneys() {
    this.journeyList(true)
  }

  build() {
    Navigation(this.lobbyTitlePaths) {
      Column() {
        Column() {
          StarwardPageHeading({ title: '启程', nodeId: 'journey-heading', unreadCount: this.unreadAssignmentIds.length,
            clearUnread: () => this.clearUnread() })
        }.width('100%').padding({ left: 18, right: 18 }).margin({ bottom: 14 })
        StarwardJourneyTabs({ selectedCategory: this.history ? 1 : 0, reducedMotion: this.reducedMotion,
          categoryChanged: (index: number) => this.historyChanged(index === 1),
          currentJourneys: () => { this.currentJourneys() }, pastJourneys: () => { this.pastJourneys() }
        }).layoutWeight(1)
      }.width('100%').height('100%')
        .padding({ top: 16 + STARWARD_LOBBY_TITLE_HEIGHT + this.topInset })
    }.mode(NavigationMode.Stack).hideBackButton(true)
      .title({ builder: this.lobbyTitle, height: STARWARD_LOBBY_TITLE_HEIGHT + this.topInset },
        StarwardMaterial.overlayTitleOptions())
      .width('100%').height('100%').backgroundColor(Color.Transparent)
  }

  @Builder
  lobbyTitle() {
    StarwardLobbyHeader({ player: this.vm.player, avatar: this.vm.avatarImage, reducedMotion: this.reducedMotion,
      selected: this.selected, viewportWidth: this.viewportWidth,
      topInset: this.topInset, leftInset: this.leftInset, rightInset: this.rightInset,
      openPassport: () => this.openPassport(), decodeFailed: (avatar: AvatarImage) => this.vm.reportAvatarDecodeFailure(avatar)
    })
  }
}
