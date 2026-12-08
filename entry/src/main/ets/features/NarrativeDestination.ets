import { AvatarImage, Player } from '../business/Models';
import { StarwardCanvasBackdrop } from '../ui/primitives/StarwardCanvasBackdrop';
import { StarwardMaterial, StarwardTitleSurface } from '../ui/core/StarwardMaterial';
import { StarwardQuestAvatar } from '../ui/primitives/StarwardQuestHeaderMotion';
import { NarrativePage } from './NarrativePage';
import { NarrativeViewModel } from './NarrativeViewModel';
import { starwardAuthBrand } from './session/AuthPage';

@ComponentV2
export struct NarrativeDestination {
  @Require @Param model: NarrativeViewModel;
  @Require @Param routeParam: Object;
  @Require @Param player: Player;
  @Require @Param gate: string;
  @Require @Param topInset: number;
  @Require @Param bottomInset: number;
  @Param avatar: AvatarImage | null = null;
  @Param narrativeFont: string = 'serif';
  @Param displayFont: string = 'sans-serif';
  @Param foreground: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event decodeFailed: (avatar: AvatarImage) => void = () => {};
  @Event close: () => boolean = () => false;
  @Event goHome: () => void = () => {};
  @Env(WritableEnvKey.FONT_SCALE) private fontScale: number;

  @Builder
  private narrativeStatusHeader() {
    Row({ space: 12 }) {
      StarwardQuestAvatar({ name: this.player.displayName, avatar: this.avatar,
        motionEnabled: this.foreground && !this.reducedMotion,
        decodeFailed: (avatar: AvatarImage) => this.decodeFailed(avatar) })
      Column() {
        Text(this.player.displayName).fontFamily(this.displayFont).fontSize(22).lineHeight('30fp')
          .fontColor($r('app.color.strong')).margin({ top: 6 }).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`Lv.${this.player.level.order} · ${this.player.level.name}`).fontFeature("'tnum' 1")
          .fontSize(11).lineHeight('13.2fp').fontColor($r('app.color.accent_muted')).margin({ top: 5 })
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.width('100%').constraintSize({ minHeight: this.detailTitleHeight() }).padding({ bottom: 10 })
      .alignItems(VerticalAlign.Center)
  }

  private detailTitleHeight(): number {
    // 跟随窗口字体缩放更新标题高度。
    if (!Number.isFinite(this.fontScale) || this.fontScale <= 0) {
      return 78.6;
    }
    const context = this.getUIContext();
    // 原生标题的高度包含段位底部留白。
    return Math.max(68.6, context.px2vp(context.fp2px(57.6)) + 11) + 10;
  }

  @Builder
  private archiveBrand() {
    starwardAuthBrand()
  }

  @Builder
  private narrativeTitle() {
    if (this.model.route?.source === 'star-letters') {
      StarwardTitleSurface({ titleHeight: 84, topInset: this.topInset, reducedMotion: this.reducedMotion,
        titleContent: () => { this.archiveBrand() } })
    } else {
      StarwardTitleSurface({ titleHeight: this.detailTitleHeight(), horizontalGutter: 12,
        topInset: this.topInset + 24, titleContent: () => { this.narrativeStatusHeader() } })
    }
  }

  @Builder
  private canvasBackdrop() {
    StarwardCanvasBackdrop()
  }

  build() {
    NavDestination() {
      if (this.gate === 'home' && this.model.route !== null) {
        NarrativePage({ model: this.model, displayFont: this.narrativeFont, foreground: this.foreground,
          reducedMotion: this.reducedMotion, topInset: this.topInset, bottomInset: this.bottomInset,
          returnToQuest: () => { this.close(); }, returnHome: () => {
            if (this.model.route?.source !== 'quest') {
              this.close();
            } else {
              this.goHome();
            }
          } })
      }
    }.systemTransition(this.reducedMotion ? NavigationSystemTransitionType.NONE : NavigationSystemTransitionType.FADE)
      .title({ builder: this.narrativeTitle,
        height: (this.model.route?.source === 'star-letters' ? 84 : this.detailTitleHeight() + 24) + this.topInset },
        StarwardMaterial.titleOptions())
      .hideTitleBar(this.model.content !== null).hideBackButton(true)
      .backgroundColor($r('app.color.canvas')).background(this.canvasBackdrop())
      .onBackPressed(() => this.close())
      .onWillDisappear(() => {
        if (this.model.route === this.routeParam) { this.model.close(); }
      })
  }
}
