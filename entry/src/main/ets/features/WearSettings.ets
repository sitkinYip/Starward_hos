import { MilestoneBookViewModel } from './milestones/MilestoneBookViewModel';
import { WatchDatePicker } from './milestones/WatchDatePicker';
import { WearCompanionViewModel } from './WearCompanionViewModel';
import { InlineError } from '../ui/core/ErrorMessages';
import { STARWARD_RADIUS_PANEL } from '../ui/core/StarwardRadii';
import { StarwardGlassCard } from '../ui/primitives/StarwardGlassCard';
import { StarwardModalBackdropState } from '../ui/primitives/StarwardGlassBackdrop';
import { StarwardSheetHeader, StarwardSheetStyle } from '../ui/primitives/StarwardSheet';
import { SecondaryAction } from '../ui/primitives/SecondaryAction';

@ComponentV2
export struct WearSettings {
  @Require @Param book: MilestoneBookViewModel;
  @Require @Param model: WearCompanionViewModel;
  @Param reducedMotion: boolean = true;
  @Param viewportHeight: number = 640;
  @Param bottomInset: number = 0;
  @BuilderParam icon: () => void;
  @Consumer('starwardModalBackdrop') private backdrop: StarwardModalBackdropState = new StarwardModalBackdropState();
  @Local private open: boolean = false;
  @Local private switchOn: boolean = false;
  private readonly owner: Object = new Object();
  private readonly style = new StarwardSheetStyle();

  @Monitor('model.enabled')
  private reflectSwitch(): void { this.switchOn = this.model.enabled; }

  private async changeSwitch(enabled: boolean): Promise<void> {
    // ArkUI can report the rollback after a denied request as another change.
    if (enabled === this.switchOn) { return; }
    this.switchOn = enabled;
    await this.model.toggle(enabled);
    this.reflectSwitch();
  }

  aboutToDisappear(): void {
    this.open = false;
    this.backdrop.hide(this.owner);
  }

  private options(): SheetOptions {
    return this.style.apply({
      height: SheetSize.FIT_CONTENT, preferType: SheetType.BOTTOM, maskColor: Color.Transparent,
      onWillAppear: () => { if (this.open) { this.backdrop.show(this.owner); } },
      onWillDismiss: (action: DismissSheetAction) => { this.open = false; action.dismiss(); },
      onDisappear: () => { this.backdrop.hide(this.owner); }
    });
  }

  @Builder
  private panel() {
    Column() {
      StarwardSheetHeader({ title: '腕上星环', closeId: 'wear-close', close: () => { this.open = false; } })
      Scroll() {
        Column({ space: 12 }) {
          Row({ space: 12 }) {
            Text('穿戴联动').fontSize(16).fontColor($r('app.color.text')).layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.switchOn }).id('wear-enable')
              .accessibilityText('穿戴联动').selectedColor($r('app.color.accent')).enabled(!this.model.busy)
              .onChange((enabled: boolean) => { void this.changeSwitch(enabled); })
          }.width('100%').constraintSize({ minHeight: 44 })
          Divider().color($r('app.color.border'))
          Row({ space: 12 }) {
            Text('手表纪念日').fontSize(16).fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text')).layoutWeight(1)
            Text(this.model.syncStatus).id('wear-sync-status').fontSize(13)
              .fontColor(this.model.transfer.phase === 'failed' ? $r('app.color.danger_strong') : $r('app.color.muted'))
          }.width('100%')
          WatchDatePicker({ book: this.book })
          if (this.model.state === 'unauthorized') {
            SecondaryAction({ label: '开启穿戴授权', nodeId: 'wear-authorize', reducedMotion: this.reducedMotion,
              actionEnabled: !this.model.busy, action: () => { void this.model.toggle(true); } })
          } else if (this.model.enabled) {
            if (this.model.transfer.phase === 'sent') {
              Text('未收到保存回执，请打开手表应用核对日期。').fontSize(13).fontColor($r('app.color.muted'))
            }
            Row({ space: 12 }) {
              if (this.model.device) {
                Text(this.model.device).fontSize(14).fontColor($r('app.color.muted')).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
              }
              SecondaryAction({ label: this.model.transfer.phase === 'failed' ? '重试同步' :
                this.model.device ? '同步到手表' : '重新连接', nodeId: 'wear-sync',
                reducedMotion: this.reducedMotion, actionEnabled: !this.model.busy, action: () => { void this.model.sync(true); } })
            }.width('100%').justifyContent(FlexAlign.End)
          }
          InlineError({ message: this.model.error, fieldId: 'wear-error' })
        }.width('100%').alignItems(HorizontalAlign.Start)
          .padding({ top: 12, left: 18, right: 18, bottom: 20 + this.bottomInset })
      }.width('100%').height(LayoutPolicy.wrapContent).constraintSize({ maxHeight: Math.max(100, this.viewportHeight * 0.84 - 52) })
        .align(Alignment.Top).scrollBar(BarState.Auto)
    }.width('100%')
  }

  build() {
    StarwardGlassCard() {
      Button({ type: ButtonType.Normal, stateEffect: !this.reducedMotion }) {
        Row({ space: 12 }) {
          this.icon()
          Column({ space: 4 }) {
            Text('腕上星环').fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.text'))
            if (this.model.device) {
              Text(this.model.device).fontSize(13).fontColor($r('app.color.muted'))
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Text(this.model.state === 'connected' ? '已连接' : this.model.state === 'unauthorized' ? '待授权' : '未连接')
            .fontSize(12).fontColor(this.model.device ? $r('app.color.accent_text') : $r('app.color.muted'))
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize('13vp').fontColor([$r('app.color.subtle')])
            .accessibilityLevel('no')
        }.width('100%').padding(14)
      }.id('settings-wear').width('100%').padding(0).constraintSize({ minHeight: 64 })
        .backgroundColor(Color.Transparent).borderRadius(STARWARD_RADIUS_PANEL)
        .onClick(() => { this.reflectSwitch(); this.open = true; })
        .bindSheet(this.open, this.panel(), this.options())
    }
  }
}
