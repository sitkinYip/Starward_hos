import { isLegacyInternalLink, LegacyRichSpan } from '../../business/LegacyRichContent';
import { externalClueLinkHref } from '../../platform/network/ExternalClueLink';

/** Preserve normal text wrapping and tap only the linked text run. */
@ComponentV2
export struct StarwardClueParagraph {
  @Require @Param spans: LegacyRichSpan[];
  @Require @Param paragraphId: string;
  @Require @Param color: ResourceColor;
  @Param textSize: number = 16;
  @Param textWeight: number = 400;
  @Param alignment: TextAlign = TextAlign.Start;
  @Param lineHeight: string = '30.4fp';
  @Param active: boolean = true;
  @Param allowInternal: boolean = false;
  @Param highlightText: ResourceColor = $r('app.color.clue_mark_text');
  @Param highlightSurface: ResourceColor = $r('app.color.clue_mark_surface');
  @Param linkColor: ResourceColor = $r('app.color.accent_text');
  @Event openLink: (href: string) => void = () => {};

  build() {
    Text() {
      ForEach(this.spans, (span: LegacyRichSpan) => {
        if (span.highlight) {
          Span(span.text).fontColor(this.highlightText)
            .textBackgroundStyle({ color: this.highlightSurface })
        } else if ((this.allowInternal && isLegacyInternalLink(span.linkTarget)) ||
          externalClueLinkHref(span.linkTarget).length > 0) {
          Span(span.text).fontColor(this.linkColor)
            .decoration({ type: TextDecorationType.Underline, color: this.linkColor })
            .accessibilityText(span.text)
            .onClick(() => { if (this.active) { this.openLink(span.linkTarget); } })
        } else {
          Span(span.text)
        }
      }, (span: LegacyRichSpan, index: number) => `${index}:${span.text}:${span.highlight}:${span.linkTarget}`)
    }.id(this.paragraphId).width('100%').fontSize(this.textSize).fontWeight(this.textWeight).lineHeight(this.lineHeight)
      .fontColor(this.color).textAlign(this.alignment).wordBreak(WordBreak.BREAK_WORD)
  }
}
