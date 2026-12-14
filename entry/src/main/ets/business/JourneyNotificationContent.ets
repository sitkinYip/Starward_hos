import { LegacyRichBlock, LegacyRichSpan, legacyPreviewPlainText, legacyPreviewSpans, legacyRichBlocks }
  from './LegacyRichContent';
export { LegacyRichBlock as JourneyNotificationBlock } from './LegacyRichContent';

const JOURNEY_PREVIEW_MAX_LENGTH: number = 160;
const JOURNEY_MEDIA_FALLBACK: string = '打开查看来信内容';

export function journeyNotificationBlocks(content: string): LegacyRichBlock[] {
  return legacyRichBlocks(content);
}

export function journeyNotificationHasMedia(blocks: LegacyRichBlock[], kind: 'image' | 'video',
  source: string, poster: string = ''): boolean {
  return source.length > 0 && blocks.some((block: LegacyRichBlock) => block.kind === kind && block.url === source &&
    (kind === 'image' || block.poster === poster));
}

export function journeyNotificationHasLink(blocks: LegacyRichBlock[], href: string): boolean {
  return href.length > 0 && blocks.some((block: LegacyRichBlock) => block.kind === 'text' &&
    block.spans.some((span: LegacyRichSpan) => span.linkTarget === href));
}

/** 生成旅途来信列表摘要片段（支持高亮样式，纯媒体内容回退提示语）。 */
export function journeyNotificationPreviewSpans(content: string): LegacyRichSpan[] {
  const spans: LegacyRichSpan[] = legacyPreviewSpans(content, false, JOURNEY_PREVIEW_MAX_LENGTH);
  return spans.length > 0 ? spans : [new LegacyRichSpan(JOURNEY_MEDIA_FALLBACK)];
}

export function journeyNotificationPreview(content: string): string {
  return legacyPreviewPlainText(journeyNotificationPreviewSpans(content));
}
