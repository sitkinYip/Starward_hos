import { starwardPress, starwardShadow } from '../core/StarwardLighting';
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
      // 图片的空白区域属于全屏画布，由同一个手势组区分单击、双击和捏合。
      if (this.prefix === 'gameplay-video') {
        Button('', { type: ButtonType.Normal, stateEffect: false })
          .id(`${this.prefix}-mask`).width('100%').height('100%').backgroundColor(Color.Transparent)
          .accessibilityLevel('no').onClick(() => this.close())
      }
      Row() {
        if (this.pageCount > 1) {
          StarwardMediaIsland({ islandHeight: 36, passThrough: true }) {
            Text(`${this.pageNumber} / ${this.pageCount}`).id('image-viewer-index').fontFeature("'tnum' 1")
              .fontSize(14).fontWeight(500).fontColor($r('app.color.strong')).maxLines(1)
              .margin({ left: 16, right: 16 }).hitTestBehavior(HitTestMode.None)
          }
        }
        Blank().hitTestBehavior(HitTestMode.None)
        StarwardMediaIsland({ islandWidth: MEDIA_CLOSE_SIZE, islandHeight: MEDIA_CLOSE_SIZE }) {
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.icon_close')).width(22).height(22).fillColor($r('app.color.strong')).accessibilityLevel('no')
          }.id(`${this.prefix}-close`).width(MEDIA_CLOSE_SIZE).height(MEDIA_CLOSE_SIZE).padding(0)
            .backgroundColor(Color.Transparent).clickEffect(starwardPress(this.reducedMotion)).defaultFocus(true)
            .accessibilityText('关闭媒体预览').onClick(() => this.close())
        }
      }.width(this.panelWidth).height(MEDIA_CLOSE_SIZE).position({ x: this.left, y: this.topInset + MEDIA_HEADER_TOP })
        .hitTestBehavior(HitTestMode.None)
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
      .transition(mediaControlTransition(this.reducedMotion))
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
  @Param islandWidth: number | LayoutPolicy = LayoutPolicy.wrapContent;
  @Param islandHeight: number | LayoutPolicy = LayoutPolicy.wrapContent;
  @Param radius: number = STARWARD_RADIUS_ROUND;
  @Param saveControl: boolean = false;
  @Param passThrough: boolean = false;
  @Consumer('mediaBlurAllowed') private blurAllowed: boolean = StarwardMaterial.backgroundBlurAllowed();
  @BuilderParam content: () => void;

  build() {
    Stack() {
      this.content()
    }.id(this.saveControl ? 'image-viewer-save' : '').width(this.islandWidth).height(this.islandHeight)
      .accessibilityText(this.saveControl ? '保存图片到相册' : '')
      .backgroundColor(this.blurAllowed ? Color.Transparent : $r('app.color.raised'))
      .backgroundEffect(this.blurAllowed ? {
        radius: 24, saturation: 1.35, brightness: 1,
        color: this.saveControl ? Color.Transparent : $r('app.color.media_frost')
      } : undefined)
      .border({ width: 1, radius: this.radius, color: $r('app.color.media_rim') })
      .shadow(starwardShadow(this.getUIContext(), { radiusVp: 14, offsetYVp: 4, color: $r('app.color.shadow') }))
      .hitTestBehavior(this.passThrough ? HitTestMode.None : HitTestMode.BLOCK_HIERARCHY)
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
      StarwardMediaIsland({ radius: STARWARD_RADIUS_PANEL }) {
        Column({ space: 6 }) {
          Text(this.prefix === 'image-viewer' ? '图片加载失败' : '视频加载失败').id(`${this.prefix}-error`)
            .fontSize(14).lineHeight(20).fontColor($r('app.color.strong'))
          SecondaryAction({ label: '重新加载', nodeId: `${this.prefix}-retry`, tone: 'soft', minWidth: 96,
            reducedMotion: this.reducedMotion, action: () => this.retry() })
        }.padding({ top: 10, bottom: 10, left: 18, right: 18 })
      }
    } else {
      StarwardMediaIsland({ islandWidth: 52, islandHeight: 52, passThrough: true }) {
        LoadingProgress().id(`${this.prefix}-loading`).width(28).height(28).color($r('app.color.accent'))
          .enableLoading(!this.reducedMotion).accessibilityText(this.prefix === 'image-viewer' ? '正在载入题图' : '正在载入视频')
      }
    }
  }
}
