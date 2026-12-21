import { starwardPress, starwardShadow, StarwardTopEdgeHighlight } from '../core/StarwardLighting';
import { StarwardMaterial } from '../core/StarwardMaterial';
import { STARWARD_RADIUS_PANEL, STARWARD_RADIUS_ROUND } from '../core/StarwardRadii';
import { SecondaryAction } from '../primitives/SecondaryAction';
import { MEDIA_CLOSE_SIZE, MEDIA_HEADER_TOP } from './StarwardMediaLayout';

export function mediaControlTransition(reducedMotion: boolean): TransitionEffect {
  if (reducedMotion) { return TransitionEffect.IDENTITY; }
  return TransitionEffect.asymmetric(
    TransitionEffect.opacity(0).animation({ delay: 70, duration: 180, curve: Curve.EaseOut }),
    TransitionEffect.opacity(0).animation({ duration: 120, curve: Curve.EaseInOut }));
}

@Extend(Stack)
function mediaGlass(blur: boolean, radius: number) {
  .backgroundColor(blur ? $r('app.color.glass_floating') : $r('app.color.raised'))
  .backgroundBlurStyle(blur ? BlurStyle.COMPONENT_THIN : BlurStyle.NONE)
  .border({ width: 1, radius, color: $r('app.color.border_strong') })
  .clip(true)
}

@ComponentV2
export struct StarwardMediaChrome {
  @Require @Param prefix: string;
  @Require @Param left: number;
  @Require @Param topInset: number;
  @Require @Param panelWidth: number;
  @Param pageNumber: number = 1;
  @Param pageCount: number = 1;
  @Param reducedMotion: boolean = true;
  @Event close: () => void = () => {};

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Button('', { type: ButtonType.Normal, stateEffect: false })
        .id(`${this.prefix}-mask`).width('100%').height('100%').backgroundColor(Color.Transparent)
        .accessibilityLevel(this.prefix === 'image-viewer' ? 'auto' : 'no')
        .accessibilityText('关闭媒体预览').onClick(() => this.close())
      Row() {
        if (this.pageCount > 1) {
          Stack() {
            Text(`${this.pageNumber} / ${this.pageCount}`).id('image-viewer-index').fontFeature("'tnum' 1")
              .fontSize(14).fontWeight(500).fontColor($r('app.color.strong')).maxLines(1)
              .margin({ left: 16, right: 16 })
          }.height(36).mediaGlass(StarwardMaterial.backgroundBlurAllowed(), STARWARD_RADIUS_ROUND)
            .hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
        }
        Blank()
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.icon_close')).width(22).height(22).fillColor($r('app.color.strong')).accessibilityLevel('no')
        }.id(`${this.prefix}-close`).width(MEDIA_CLOSE_SIZE).height(MEDIA_CLOSE_SIZE).padding(0)
          .backgroundColor(StarwardMaterial.backgroundBlurAllowed() ? $r('app.color.glass_floating') : $r('app.color.raised'))
          .backgroundBlurStyle(StarwardMaterial.backgroundBlurAllowed() ? BlurStyle.COMPONENT_THIN : BlurStyle.NONE)
          .border({ width: 1, radius: MEDIA_CLOSE_SIZE / 2, color: $r('app.color.border_strong') })
          .shadow(starwardShadow(this.getUIContext(), { radiusVp: 12, offsetYVp: 4, color: $r('app.color.shadow') }))
          .clickEffect(starwardPress(this.reducedMotion)).defaultFocus(true)
          .accessibilityText('关闭媒体预览').onClick(() => this.close())
      }.width(this.panelWidth).height(MEDIA_CLOSE_SIZE).position({ x: this.left, y: this.topInset + MEDIA_HEADER_TOP })
        .transition(mediaControlTransition(this.reducedMotion))
    }.width('100%').height('100%').transition(TransitionEffect.IDENTITY)
  }
}

@ComponentV2
export struct StarwardVideoStage {
  @Require @Param stageWidth: number;
  @Require @Param stageHeight: number;
  @BuilderParam content: () => void;

  build() {
    Stack({ alignContent: Alignment.Top }) {
      this.content()
      StarwardTopEdgeHighlight()
    }.id('gameplay-video-stage')
      .width(this.stageWidth).height(this.stageHeight)
      .backgroundColor($r('app.color.media_cinema'))
      .border({ width: 1, radius: STARWARD_RADIUS_PANEL, color: $r('app.color.border_strong') })
      .clip(true).hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: 26, offsetYVp: 10, color: $r('app.color.shadow_strong') }))
  }
}

@ComponentV2
export struct StarwardMediaIsland {
  @Require @Param islandWidth: number;
  @Require @Param islandHeight: number;
  @BuilderParam content: () => void;

  build() {
    Stack({ alignContent: Alignment.Top }) {
      this.content()
      StarwardTopEdgeHighlight({ radius: 0, lineWidth: this.islandWidth - this.islandHeight - 8 })
    }.width(this.islandWidth).height(this.islandHeight)
      .mediaGlass(StarwardMaterial.backgroundBlurAllowed(), STARWARD_RADIUS_ROUND)
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: 16, offsetYVp: 5, color: $r('app.color.shadow') }))
      .hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
  }
}

@ComponentV2
export struct StarwardMediaFeedback {
  @Require @Param prefix: string;
  @Require @Param failed: boolean;
  @Param reducedMotion: boolean = true;
  @Event retry: () => void = () => {};

  build() {
    if (this.failed) {
      Stack() {
        Column({ space: 6 }) {
          Text(this.prefix === 'image-viewer' ? '图片加载失败' : '视频加载失败').id(`${this.prefix}-error`)
            .fontSize(14).lineHeight(20).fontColor($r('app.color.strong'))
          SecondaryAction({ label: '重新加载', nodeId: `${this.prefix}-retry`, tone: 'soft', minWidth: 96,
            reducedMotion: this.reducedMotion, action: () => this.retry() })
        }.padding({ top: 10, bottom: 10, left: 18, right: 18 })
      }.mediaGlass(StarwardMaterial.backgroundBlurAllowed(), STARWARD_RADIUS_PANEL)
    } else {
      Stack() {
        LoadingProgress().id(`${this.prefix}-loading`).width(28).height(28).color($r('app.color.accent'))
          .enableLoading(!this.reducedMotion).accessibilityText(this.prefix === 'image-viewer' ? '正在载入题图' : '正在载入视频')
      }.width(52).height(52).mediaGlass(StarwardMaterial.backgroundBlurAllowed(), STARWARD_RADIUS_ROUND)
        .hitTestBehavior(HitTestMode.None)
    }
  }
}
