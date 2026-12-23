import { dateArtworkTransition, dateControls, dateEditorTransition, dateInk, moveDateCard } from './DateMotion';
import { starwardPress } from '../../ui/core/StarwardLighting';
import { StarwardCanvasBackdrop } from '../../ui/primitives/StarwardCanvasBackdrop';
import { ImmersiveSurfaces } from '../../platform/window/ImmersiveSurfaces';
import { BookEntry, dayName, localDateId } from '../../business/MilestoneBook';
import { StarwardTitleSurface } from '../../ui/core/StarwardMaterial';
import { StarwardKeyboard } from '../../ui/core/StarwardKeyboard';
import { STARWARD_RADIUS_CONTROL, STARWARD_RADIUS_PANEL } from '../../ui/core/StarwardRadii';
import { DateArtwork } from '../../ui/primitives/DateArtwork';
import { PrimaryAction } from '../../ui/primitives/PrimaryAction';
import { SecondaryAction } from '../../ui/primitives/SecondaryAction';
import { StarwardRefresh } from '../../ui/primitives/StarwardRefresh';
import { StarwardSheetStyle } from '../../ui/primitives/StarwardSheet';
import { DateFormSheet } from './DateFormSheet';
import { DateFramingEditor } from './DateFramingEditor';
import { DateEditor } from './DateEditor';
import { WearCompanionViewModel } from '../WearCompanionViewModel';
import { MilestoneBookViewModel } from './MilestoneBookViewModel';

@ComponentV2
export struct MilestonePage {
  @Require @Param wear: WearCompanionViewModel;
  @Require @Param book: MilestoneBookViewModel;
  @Require @Param now: number;
  @Require @Param pageWidth: number;
  @Require @Param pageHeight: number;
  @Param topInset: number = 0;
  @Param bottomInset: number = 0;
  @Param leftInset: number = 0;
  @Param rightInset: number = 0;
  @Param keyboard: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param request: () => Promise<void> = async () => {};
  @Event close: () => void = () => {};
  @Local private formId: string = '';
  @Local private adding: boolean = false;
  private readonly sheetStyle = new StarwardSheetStyle();
  private readonly list = new Scroller();
  private lease: number = 0;

  private releaseBars(): void {
    if (this.lease) { ImmersiveSurfaces.release(this.lease); this.lease = 0; }
  }

  aboutToDisappear(): void { this.releaseBars(); this.book.cancelEdit(); }

  @Computed
  get selected(): BookEntry | undefined { return this.book.selected(); }

  @Monitor('book.openRevision')
  private dismissPreviousSheet(): void {
    this.adding = false;
  }

  private addDate(id: string): void {
    this.formId = id;
    this.adding = true;
  }

  private sheetOptions(): SheetOptions {
    const options = this.sheetStyle.apply({
      height: 570 + this.bottomInset, preferType: SheetType.BOTTOM,
      onWillDismiss: (action: DismissSheetAction) => { this.adding = false; action.dismiss(); },
      onDisappear: () => { this.adding = false; this.formId = ''; }
    });
    options.backgroundColor = $r('app.color.glass_card_top');
    return options;
  }

  @Builder
  private formSheet() {
    DateFormSheet({ book: this.book, now: this.now, entryId: this.formId, bottomInset: this.bottomInset,
      reducedMotion: this.reducedMotion, close: () => { this.adding = false; } })
  }

  @Builder
  private backButton(full: boolean) {
    Button({ type: ButtonType.Normal }) {
      Image($r('app.media.icon_arrow_left')).width(20).height(20)
        .fillColor(full ? Color.White : $r('app.color.accent_text')).objectFit(ImageFit.Contain).accessibilityLevel('no')
    }.id('day-back').width(44).height(44).padding(0).borderRadius(full ? 22 : STARWARD_RADIUS_CONTROL)
      .backgroundColor(full ? '#75071831' : $r('app.color.accent_faint')).accessibilityText('返回')
      .onClick(() => { StarwardKeyboard.dismiss(this.getUIContext()); this.close(); })
  }

  @Builder
  private titleContent() {
    Row({ space: 10 }) {
      this.backButton(false)
      Text(this.book.draft?.framing === 'shared' ? '裁剪共用背景' : this.book.draft?.framing ? '分别取景' :
        this.book.draft ? (this.book.draft.id ? '编辑纪念日' : '新建日期') : '纪念日')
        .fontSize(23).fontWeight(FontWeight.Medium).fontColor($r('app.color.strong')).layoutWeight(1)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.book.draft) {
        PrimaryAction({ label: this.book.draft.preparing ? '处理中' : this.book.draft.framing ? '完成' : '保存',
          nodeId: 'day-save', fullWidth: false, minHeight: 44, fontSize: 15,
          actionEnabled: !this.book.draft.preparing, reducedMotion: this.reducedMotion, action: () => {
            StarwardKeyboard.dismiss(this.getUIContext());
            if (this.book.draft?.framing) { this.book.finishFraming(true); }
            else { void this.book.save(this.getUIContext().vp2px(this.pageWidth)); }
          } })
      } else if (this.book.items.length) {
        SecondaryAction({ label: '新建', nodeId: 'day-new', tone: 'soft', actionEnabled: !this.book.storageError,
          reducedMotion: this.reducedMotion, action: () => this.book.edit() })
      }
    }.width('100%').padding({ left: this.leftInset, right: this.rightInset })
  }

  @Builder
  private empty() {
    Stack({ alignContent: Alignment.BottomStart }) {
      Image($r('app.media.milestone_fjord_thumb')).objectFit(ImageFit.Cover).width('100%').height('100%')
        .accessibilityLevel('no')
      Column().width('100%').height('100%').linearGradient({ angle: 180,
        colors: [[Color.Transparent, 0.3], ['#E3081937', 1]] })
      Column({ space: 10 }) {
        Text('记下重要的日子').fontSize(23).fontWeight(FontWeight.Medium).fontColor(Color.White)
        Text('倒数下一次相见，也记得相遇的那一天。').fontColor('#E1EDFF').fontSize(14).lineHeight('21fp')
        PrimaryAction({ label: '新建日期', nodeId: 'day-new', fullWidth: false, fontSize: 15, minHeight: 46,
          actionEnabled: !this.book.storageError, reducedMotion: this.reducedMotion, action: () => this.book.edit() })
          .margin({ top: 10 })
      }.width('100%').alignItems(HorizontalAlign.Start).padding(24)
    }.id('day-empty').width('100%').height(348).borderRadius(STARWARD_RADIUS_PANEL).clip(true)
  }

  @Builder
  private addAction(id: string) {
    Button({ type: ButtonType.Normal }) {
      Column({ space: 6 }) {
        Image($r('app.media.icon_desktop')).width(22).height(22).fillColor(Color.White)
        Text('添加到桌面').fontSize(13).fontColor(Color.White)
      }
    }.id('day-swipe-add').width(98).height(108).padding(0).margin({ right: 12 })
      .borderRadius(STARWARD_RADIUS_PANEL).backgroundColor($r('app.color.accent'))
      .accessibilityText('添加到桌面').onClick(() => this.addDate(id))
  }

  @Builder
  private datesList() {
    List({ space: 14, scroller: this.list, initialIndex: this.book.listStart }) {
      if (!this.book.items.length) {
        ListItem() { this.empty() }
      }
      if (this.book.storageError || this.book.syncError || this.book.notice) {
        ListItem() {
          Row({ space: 8 }) {
            Text(this.book.storageError || this.book.syncError || this.book.notice).layoutWeight(1)
              .fontSize(13).lineHeight('20fp').fontColor(this.book.storageError ? $r('app.color.danger_strong') : $r('app.color.muted'))
            if (this.book.syncError && !this.book.storageError) {
              SecondaryAction({ label: '重试', nodeId: 'day-retry', reducedMotion: this.reducedMotion,
                actionEnabled: !this.book.refreshing, action: () => { void this.request(); } })
            }
          }.width('100%')
        }
      }
      Repeat<BookEntry>(this.book.items)
        .each((row: RepeatItem<BookEntry>) => {
          ListItem() {
            Column({ space: 7 }) {
              Stack() {
                DateArtwork({ item: row.item, now: this.now, format: 'list', source: this.book.image(row.item, 'list') })
              }.width('100%').height(140).borderRadius(STARWARD_RADIUS_PANEL).clip(true)
                .id('day-row-' + row.index)
                .clickEffect(starwardPress(this.reducedMotion))
                .geometryTransition(this.reducedMotion ? '' : 'day-art-' + row.item.id, { follow: false })
                .onClick(() => {
                  const id = row.item.id;
                  moveDateCard(this.getUIContext(), this.reducedMotion, true, () => this.book.openRow(id));
                })
              if (this.book.watchTarget === row.item.id && (this.wear.enabled || !!this.book.watchId)) {
                Row({ space: 4 }) {
                  SymbolGlyph($r('sys.symbol.watch')).fontSize('14vp').fontColor([$r('app.color.accent_text')])
                  Text((this.book.watchId ? '手表已选' : '手表默认') + ' · ' + this.wear.syncStatus)
                    .fontSize(12).fontColor($r('app.color.accent_text'))
                }.id('day-wear-selection').padding({ left: 6 })
              }
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.width('100%').swipeAction({ start: () => this.addAction(row.item.id), edgeEffect: SwipeEdgeEffect.None })
        }).key((entry: BookEntry) => entry.id).virtualScroll()
      if (this.book.items.length) {
        ListItem() {
          Text('右滑卡片可添加到桌面').fontSize(13).fontColor($r('app.color.muted')).width('100%')
            .textAlign(TextAlign.Center).padding({ top: 4, bottom: 8 })
        }
      }
    }.id('day-list').width('100%').height('100%').padding({ left: 18 + this.leftInset, right: 18 + this.rightInset })
      .scrollBar(BarState.Off).contentStartOffset(20).contentEndOffset(this.bottomInset + 22)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true }).cachedCount(2)
  }

  @Builder
  private fullscreen() {
    if (this.selected) {
      if (this.book.fromList && !this.reducedMotion) {
        Column().width('100%').height('100%').backgroundColor('#66061126')
          .transition(TransitionEffect.OPACITY).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
      }
      Stack() {
        // Only the rounded viewport changes aspect ratio. Keep the artwork at
        // its final size so a portrait does not stretch into a landscape row.
        Stack() {
          DateArtwork({ item: this.selected, source: this.book.image(this.selected, 'full'), now: this.now,
            placeholder: this.book.cover(this.selected), inkTransition: dateInk(this.reducedMotion, this.book.fromList),
            format: 'full', top: this.topInset, bottom: this.bottomInset,
            side: Math.max(this.leftInset, this.rightInset) })
        }.width('100%').height('100%')
          .constraintSize({ minWidth: this.pageWidth, minHeight: this.pageHeight })
      }.width('100%').height('100%').borderRadius(0).clip(true).id('day-detail')
        .geometryTransition(this.reducedMotion ? '' : 'day-art-' + this.selected.id)
        .transition(dateArtworkTransition(this.reducedMotion, this.book.fromList))
        .accessibilityDescription(dayName(this.selected))
        .accessibilityLevel(this.book.draft ? 'no-hide-descendants' : 'auto')
      if (!this.book.draft) {
        Column() {
          Row({ space: 10 }) {
            this.backButton(true)
            Blank()
            Button(localDateId(this.selected.id) ? '编辑' : '编辑外观').id('day-edit').height(44)
              .fontSize(15).fontColor(Color.White).backgroundColor('#75071831').enabled(!this.book.storageError)
              .onClick(() => this.book.edit(this.selected))
          }.width('100%')
          Blank()
          Button({ type: ButtonType.Capsule }) {
            Row({ space: 9 }) {
              Image($r('app.media.icon_desktop')).width(20).height(20).fillColor('#12223D')
              Text('添加到桌面').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#12223D')
            }
          }.id('day-add').height(52).padding({ left: 25, right: 25 }).backgroundColor('#F0F7FAFF')
            .onClick(() => this.addDate(this.book.selectedId))
        }.width('100%').height('100%').padding({ left: 18 + this.leftInset, right: 18 + this.rightInset,
          top: 10 + this.topInset, bottom: 22 + this.bottomInset })
          .id('day-actions').transition(dateControls(this.reducedMotion, this.book.fromList))
          .onAppear(() => { this.releaseBars(); this.lease = ImmersiveSurfaces.acquire('dark'); })
          .onDisAppear(() => this.releaseBars())
      }
    }
  }

  @Builder
  private overview() {
    Column() {
      Stack() {
        if (!this.selected && !this.book.draft) {
          StarwardTitleSurface({ titleHeight: 60, horizontalGutter: 16, topInset: this.topInset,
            reducedMotion: this.reducedMotion, titleContent: () => { this.titleContent() } })
            .transition(this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.OPACITY)
        }
      }.width('100%').height(this.topInset + 60)
      Stack() {
        StarwardRefresh({ refreshEnabled: !this.book.refreshing, request: this.request }) {
          this.datesList()
        }
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%')
      .hitTestBehavior(this.selected || this.book.draft ? HitTestMode.BLOCK_DESCENDANTS : HitTestMode.Default)
      .accessibilityLevel(this.selected || this.book.draft ? 'no-hide-descendants' : 'auto')
  }

  @Builder
  private editor() {
    if (this.book.draft) {
      Stack() {
        StarwardCanvasBackdrop()
        Column() {
          StarwardTitleSurface({ titleHeight: 60, horizontalGutter: 16, topInset: this.topInset,
            reducedMotion: this.reducedMotion, titleContent: () => { this.titleContent() } })
          Stack() {
            DateEditor({ book: this.book, draft: this.book.draft, keyboard: this.keyboard, now: this.now,
              reducedMotion: this.reducedMotion, bottomInset: this.bottomInset })
              .enabled(!this.book.draft.preparing)
              .hitTestBehavior(this.book.draft.framing ? HitTestMode.BLOCK_DESCENDANTS : HitTestMode.Default)
              .accessibilityLevel(this.book.draft.framing ? 'no-hide-descendants' : 'auto')
            if (this.book.draft.framing) {
              Stack() {
                StarwardCanvasBackdrop()
                DateFramingEditor({ book: this.book, draft: this.book.draft, now: this.now,
                  pageWidth: this.pageWidth, pageHeight: this.pageHeight, reducedMotion: this.reducedMotion,
                  topInset: this.topInset, bottomInset: this.bottomInset, sideInsets: this.leftInset + this.rightInset })
              }.width('100%').height('100%').id('day-framing-layer')
                .transition(dateEditorTransition(this.reducedMotion, TransitionEdge.BOTTOM))
            }
          }.layoutWeight(1).width('100%').clip(true).padding({ left: this.leftInset, right: this.rightInset })
        }.width('100%').height('100%')
      }.width('100%').height('100%').id('day-editor-layer')
        .transition(dateEditorTransition(this.reducedMotion, TransitionEdge.END))
    }
  }

  build() {
    Stack() {
      // Keep the virtual list and its scroll/gesture state only when it is the source.
      if (!this.selected || this.book.fromList) { this.overview() }
      this.fullscreen()
      this.editor()
    }.width('100%').height('100%').bindSheet(this.adding!!, this.formSheet(), this.sheetOptions())
  }
}
