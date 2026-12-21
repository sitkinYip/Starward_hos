import { StarwardImageOrigins } from '../../../ui/media/StarwardImageOrigins';
import { curves } from '@kit.ArkUI';
import { QuestionImageCache } from '../../../platform/media/QuestionImageCache';
import { ManagedQuestionImage, recordQuestionImage } from '../../../ui/media/ManagedQuestionImage';
import { StarwardVideoPoster } from '../../../ui/media/StarwardVideoPoster';
import { STARWARD_RADIUS_BADGE, STARWARD_RADIUS_CONTROL } from '../../../ui/core/StarwardRadii';
import { SecondaryAction } from '../../../ui/primitives/SecondaryAction';

/** The platform owns Radio selection; its content modifier supplies the brand layout. */
class ChoiceRadioStyle implements ContentModifier<RadioConfiguration> {
  text: string;
  nodeId: string;
  reducedMotion: boolean;
  reselect: () => void;

  constructor(text: string, nodeId: string, reducedMotion: boolean, reselect: () => void) {
    this.text = text;
    this.nodeId = nodeId;
    this.reducedMotion = reducedMotion;
    this.reselect = reselect;
  }

  applyContent(): WrappedBuilder<[RadioConfiguration]> { return wrapBuilder(choiceRadioContent); }
}

@Builder
function choiceRadioContent(config: RadioConfiguration) {
  Row() {
    Row() {
      Text(config.value).id((config.contentModifier as ChoiceRadioStyle).nodeId + '-key')
        .width(28).height(28).textAlign(TextAlign.Center).fontSize(13).fontWeight(FontWeight.Bold)
        .fontColor(config.checked ? $r('app.color.on_accent') : $r('app.color.accent_text'))
        .backgroundColor(config.checked ? $r('app.color.accent') : $r('app.color.accent_soft'))
        .border({ width: 1, radius: STARWARD_RADIUS_BADGE,
          color: config.checked ? $r('app.color.accent') : $r('app.color.accent_border') })
        .scale({ x: config.checked ? 1.04 : 1, y: config.checked ? 1.04 : 1 })
        .animation({ duration: (config.contentModifier as ChoiceRadioStyle).reducedMotion ? 0 : 240,
          curve: curves.cubicBezierCurve(0.34, 1.38, 0.64, 1) })
    }.width(38).flexShrink(0)
    Text((config.contentModifier as ChoiceRadioStyle).text)
      .id((config.contentModifier as ChoiceRadioStyle).nodeId + '-text').layoutWeight(1)
      .fontSize(16).fontColor(config.checked ? $r('app.color.strong') : $r('app.color.text'))
  }.id((config.contentModifier as ChoiceRadioStyle).nodeId + '-header')
    .width('100%').constraintSize({ minHeight: 54 }).padding({ top: 8, bottom: 8, left: 14, right: 14 })
    .alignItems(VerticalAlign.Center).enabled(config.enabled)
    .onClick(() => {
      if (!config.enabled) { return; }
      if (config.checked) { (config.contentModifier as ChoiceRadioStyle).reselect(); }
      else { config.triggerChange(true); }
    })
}

/** One option retains its Radio and its independently owned thumbnail across selection and Refresh. */
@ComponentV2
export struct StarwardChoiceOption {
  @Require @Param optionKey: string;
  @Require @Param text: string;
  @Require @Param group: string;
  @Require @Param radioId: string;
  @Require @Param cardId: string;
  @Require @Param imageId: string;
  @Require @Param videoId: string;
  @Require @Param ownerKey: string;
  @Require @Param ownerIsCurrent: (key: string) => boolean;
  @Require @Param imageCache: QuestionImageCache;
  @Param imageSource: string = '';
  @Param videoSource: string = '';
  @Param videoPlayable: boolean = false;
  @Param selected: boolean = false;
  @Param editable: boolean = false;
  @Param mediaEnabled: boolean | undefined = undefined;
  @Param reducedMotion: boolean = true;
  @Event chosen: () => void = () => {};
  private readonly origins: StarwardImageOrigins = new StarwardImageOrigins();
  @Event opened: (origins: StarwardImageOrigins) => void = () => {};
  @Event videoOpened: () => void = () => {};
  @Local private image: ManagedQuestionImage = new ManagedQuestionImage(undefined, (state, status, value, hit) => {
    recordQuestionImage(this.imageId, state, status, value, hit);
  });

  aboutToAppear(): void {
    this.image.mount();
    this.loadImage();
  }

  aboutToDisappear(): void { this.origins.update(0, 0); this.image.unmount(); }

  private canOpenMedia(): boolean {
    return this.mediaEnabled ?? this.editable;
  }

  @Monitor('imageSource', 'ownerKey', 'videoSource')
  imageChanged(): void { this.loadImage(); }

  private loadImage(): void {
    const owner: string = this.ownerKey;
    const source: string = this.imageSource;
    void this.image.load({ source, cache: this.imageCache,
      isCurrent: () => owner === this.ownerKey && source === this.imageSource && this.videoSource.length === 0 &&
        this.ownerIsCurrent(owner) });
  }

  @Builder
  thumbnail() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (this.image.value !== undefined && this.image.state === 'ready') {
        // Keep photo pixels outside the native Button's disabled-opacity layer.
        // The sibling Button still owns the entire thumbnail's interaction.
        if (this.origins.transitionId(0)) {
          Image(this.image.value.pixels).width('100%').height(129).objectFit(ImageFit.Cover)
            .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
            .transition(TransitionEffect.IDENTITY)
        }
        Image(this.image.value.pixels).id(this.imageId + '-pixels').width('100%').height(129)
          .objectFit(ImageFit.Cover)
          .geometryTransition(this.reducedMotion ? '' : this.origins.transitionId(0), { follow: true })
          .transition(this.reducedMotion ? TransitionEffect.IDENTITY : TransitionEffect.OPACITY)
          .draggable(false).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        Button({ type: ButtonType.Normal }) {
          Column() {}.width('100%').height(129).accessibilityLevel('no')
        }.id(this.imageId + '-open').width('100%').height(129).padding(0).borderRadius(0)
          .backgroundColor(Color.Transparent).enabled(this.canOpenMedia())
          .accessibilityText(`查看选项 ${this.optionKey} 图片`).onClick(() => {
            if (this.canOpenMedia() && this.image.state === 'ready' && this.image.value !== undefined &&
              this.ownerIsCurrent(this.ownerKey)) {
              this.opened(this.origins);
            }
          })
      } else if (this.image.state === 'loading') {
        LoadingProgress().id(this.imageId + '-loading').width(24).height(24).align(Alignment.Center)
          .color($r('app.color.accent')).enableLoading(!this.reducedMotion).accessibilityText('正在载入题图')
      } else if (this.image.state === 'failed') {
        Column({ space: 4 }) {
          Text('图片加载失败').id(this.imageId + '-error').fontSize(13).lineHeight('22.1fp')
            .fontColor($r('app.color.muted'))
          SecondaryAction({ label: '重新加载', nodeId: this.imageId + '-retry', tone: 'soft', minWidth: 88, fontSize: 13,
            reducedMotion: this.reducedMotion, actionEnabled: this.canOpenMedia(),
            accessibilityLabel: `重新加载选项 ${this.optionKey} 图片`, action: () => {
              if (this.canOpenMedia() && this.image.state === 'failed' && this.ownerIsCurrent(this.ownerKey)) {
                this.loadImage();
              }
            } })
        }.width('100%').align(Alignment.Center)
      }
    }.id(this.imageId + '-frame').width('100%').height(130).backgroundColor($r('app.color.media_surface'))
      .onVisibleAreaChange([0], (_visible: boolean, ratio: number) => this.origins.update(0, ratio))
      .border({ width: { top: 1, left: 0, right: 0, bottom: 0 }, color: $r('app.color.border_strong') })
  }

  build() {
    Column() {
      Radio({ value: this.optionKey, group: this.group }).id(this.radioId).checked(this.selected)
        .contentModifier(new ChoiceRadioStyle(this.text, this.radioId, this.reducedMotion, () => this.chosen()))
        .width('100%').constraintSize({ minHeight: 54 }).margin(0).padding(0).enabled(this.editable)
        .accessibilityText(`${this.optionKey} ${this.text}`).onChange((checked: boolean) => {
          if (checked && this.editable) { this.chosen(); }
        })
      // The media action stays available independently of the Radio selection.
      if (this.videoSource.length > 0) {
        StarwardVideoPoster({ source: this.imageSource, ownerKey: this.ownerKey, ownerIsCurrent: this.ownerIsCurrent,
          imageCache: this.imageCache, nodeId: this.videoId, playLabel: `播放选项 ${this.optionKey} 视频`,
          option: true, playable: this.canOpenMedia() && this.videoPlayable, play: () => this.videoOpened() })
      } else if (this.imageSource.length > 0) {
        this.thumbnail()
      }
    }.id(this.cardId).width('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor(this.selected ? $r('app.color.accent_soft') : $r('app.color.input'))
      .border({ width: 1, color: this.selected ? $r('app.color.accent') : $r('app.color.border_strong'),
        radius: STARWARD_RADIUS_CONTROL })
      .animation({ duration: this.reducedMotion ? 0 : 240, curve: Curve.EaseOut })
      .clip(true)
  }
}
