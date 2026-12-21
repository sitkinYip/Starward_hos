import { StarwardImageOrigins } from './StarwardImageOrigins';
import { legacyImageSources } from '../../business/LegacyRichContent';
import { JourneyNotificationBlock } from '../../business/JourneyNotificationContent';
import { QuestionImageCache } from '../../platform/media/QuestionImageCache';
import { STARWARD_RADIUS_CONTROL } from '../core/StarwardRadii';
import { StarwardClueParagraph } from './StarwardClueParagraph';
import { StarwardQuestionImages } from './StarwardQuestionImages';
import { StarwardVideoPoster } from './StarwardVideoPoster';

@ComponentV2
export struct StarwardHomeLetterContent {
  @Require @Param blocks: JourneyNotificationBlock[];
  @Require @Param owner: string;
  @Require @Param current: () => boolean;
  @Require @Param imageCache: QuestionImageCache;
  @Param active: boolean = false;
  @Param reducedMotion: boolean = true;
  @Param gold: boolean = false;
  @Param centered: boolean = false;
  private readonly origins: StarwardImageOrigins = new StarwardImageOrigins();
  @Event openImage: (index: number, origins: StarwardImageOrigins) => void = () => {};
  @Event openVideo: (index: number) => void = () => {};
  @Event openLink: (href: string) => void = () => {};

  private ownsMedia(owner: string): boolean { return owner === this.owner && this.current(); }

  build() {
    Column() {
      ForEach(this.blocks, (block: JourneyNotificationBlock, index: number) => {
        if (block.kind === 'image') {
          StarwardQuestionImages({ sources: [block.url], origins: this.origins,
            firstOrdinal: legacyImageSources(this.blocks.slice(0, index)).length, ownerKey: this.owner,
            ownerIsCurrent: (owner: string) => this.ownsMedia(owner), imageCache: this.imageCache,
            active: this.active, groupId: `home-letter-image-${index}`, imageLabel: '首页信配图', previewHint: '轻触查看大图',
            maxHeight: 300, reducedMotion: this.reducedMotion, opened: () => this.openImage(index, this.origins) })
            .margin({ top: 12, bottom: 12 })
        } else if (block.kind === 'video') {
          StarwardVideoPoster({ source: block.poster, ownerKey: this.owner, ownerIsCurrent: (owner: string) => this.ownsMedia(owner),
            imageCache: this.imageCache, active: this.active, nodeId: `home-letter-body-video-${index}`,
            playLabel: '播放首页信视频', placeholderLabel: '播放视频', maxHeight: 300,
            play: () => this.openVideo(index) }).margin({ top: 12, bottom: 12 })
            .borderRadius(STARWARD_RADIUS_CONTROL).clip(true)
        } else {
          StarwardClueParagraph({ spans: block.spans, paragraphId: `home-letter-paragraph-${index}`,
            alignment: this.centered ? TextAlign.Center : TextAlign.Start,
            color: this.gold ? $r('app.color.home_letter_paper_text') : $r('app.color.text'),
            active: this.active, allowInternal: true, textSize: 16, lineHeight: '29fp',
            highlightText: this.gold ? $r('app.color.home_letter_gold_text') : $r('app.color.highlight_text'),
            highlightSurface: this.gold ? $r('app.color.home_letter_gold_tint') : $r('app.color.highlight_surface'),
            linkColor: this.gold ? $r('app.color.home_letter_gold_text') : $r('app.color.accent_text'),
            openLink: (href: string) => this.openLink(href) })
        }
      }, (_block: JourneyNotificationBlock, index: number) => index.toString())
    }.id('home-letter-content').width('100%').alignItems(HorizontalAlign.Start)
  }
}
