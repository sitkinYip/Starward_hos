import { describe, expect, it } from '@ohos/hypium';
import { LegacyRichBlock, LegacyRichSpan, legacyImageSources, legacyPreviewPlainText, legacyPreviewSpans,
  legacyRichBlocks } from '../main/ets/business/LegacyRichContent';
import { JourneyNotificationBlock, journeyNotificationBlocks,
  journeyNotificationHasLink, journeyNotificationHasMedia,
  journeyNotificationPreview, journeyNotificationPreviewSpans } from '../main/ets/business/JourneyNotificationContent';
import { StarLetterEntry, starLetterSummarySpans } from '../main/ets/business/StarLetters';

export default function journeyNotificationContentTests(): void {
  describe('JourneyNotificationContent', () => {
    it('groups images from one quest body in authored order and retains repeated image locations', 0, () => {
      const blocks: LegacyRichBlock[] = legacyRichBlocks('题面\r\n\n[[重点]]((护照||/profile))' +
        '{{/图一.png}}<<https://media.example/show.mp4||javascript:alert(1)>>{{/图二.png}}{{/图一.png}}');
      expect(blocks[0].spans[0].text).assertEqual('题面\n\n');
      expect(blocks[0].spans[2].linkTarget).assertEqual('/profile');
      expect(blocks[2].kind).assertEqual('video');
      expect(blocks[2].poster).assertEqual('');
      expect(legacyImageSources(blocks)).assertDeepEquals(['/图一.png', '/图二.png', '/图一.png']);
    });

    it('retains rich spans and ordered media without exposing URLs in the row preview', 0, () => {
      const content: string = '信件\r\n[[关键]]((查看||/profile)){{/photo.png}}' +
        '<<https://media.example/reply.mp4||/cover.png>> 后续';
      const blocks: JourneyNotificationBlock[] = journeyNotificationBlocks(content);
      expect(blocks.length).assertEqual(4);
      expect(blocks[0].spans[0].text).assertEqual('信件\n');
      expect(blocks[0].spans[1].highlight).assertTrue();
      expect(blocks[0].spans[2].linkTarget).assertEqual('/profile');
      expect(blocks[1].kind).assertEqual('image');
      expect(blocks[1].url).assertEqual('/photo.png');
      expect(blocks[2].kind).assertEqual('video');
      expect(blocks[2].poster).assertEqual('/cover.png');
      expect(journeyNotificationPreview(content)).assertEqual('信件 关键查看 后续');
      expect(journeyNotificationPreview('{{/photo.png}}')).assertEqual('打开查看来信内容');
    });

    it('keeps unsafe link labels inert and drops invalid media destinations', 0, () => {
      const blocks: JourneyNotificationBlock[] = journeyNotificationBlocks(
        '((旧链接||javascript:alert(1)))((外站||//media.example))((带凭据||https://user@example.test/))' +
          '{{file://local/picture.png}}<<javascript:alert(1)>>');
      expect(blocks.length).assertEqual(1);
      expect(blocks[0].spans[0].text).assertEqual('旧链接');
      expect(blocks[0].spans[0].linkTarget).assertEqual('');
      expect(blocks[0].spans[1].linkTarget).assertEqual('');
      expect(blocks[0].spans[2].linkTarget).assertEqual('');
    });

    it('only authorizes exact attachments and links from the current letter revision', 0, () => {
      const first: JourneyNotificationBlock[] = journeyNotificationBlocks(
        '{{/one.png}}<<https://media.example/video.mp4||/first-poster.png>>((阅读||/profile))');
      const revised: JourneyNotificationBlock[] = journeyNotificationBlocks(
        '{{/two.png}}<<https://media.example/video.mp4||/second-poster.png>>((阅读||/rewards))');
      expect(journeyNotificationHasMedia(first, 'image', '/one.png')).assertTrue();
      expect(journeyNotificationHasMedia(revised, 'image', '/one.png')).assertFalse();
      expect(journeyNotificationHasMedia(revised, 'image', '/second-poster.png')).assertFalse();
      expect(journeyNotificationHasMedia(revised, 'video', 'https://media.example/video.mp4',
        '/second-poster.png')).assertTrue();
      expect(journeyNotificationHasMedia(revised, 'video', 'https://media.example/video.mp4',
        '/first-poster.png')).assertFalse();
      expect(journeyNotificationHasLink(first, '/profile')).assertTrue();
      expect(journeyNotificationHasLink(revised, '/profile')).assertFalse();
    });

    it('preserves highlights and line breaks for star letter summaries while hiding media and duplicates', 0, () => {
      const letter: StarLetterEntry = new StarLetterEntry();
      letter.title = '神秘来信';
      letter.sessionTitle = '鬼怪 孤单又灿烂的神';
      letter.description = '{{/cover.png}}\n[[似乎很重要]]\r\n\r\n请到达((目的地||https://example.com))取出柜子的东西后再看<<https://video.example/a.mp4>>';
      const spans: LegacyRichSpan[] = starLetterSummarySpans(letter);
      expect(spans.length).assertEqual(2);
      expect(spans[0].text).assertEqual('似乎很重要');
      expect(spans[0].highlight).assertTrue();
      expect(spans[1].text).assertEqual('\n请到达目的地取出柜子的东西后再看');
      expect(spans[1].highlight).assertFalse();
      expect(spans.every((span: LegacyRichSpan) => span.linkTarget.length === 0)).assertTrue();

      // 与标题或场次名重复（含高亮包裹）或仅含媒体时隐藏摘要
      const duplicated: StarLetterEntry = new StarLetterEntry();
      duplicated.title = '神秘来信';
      duplicated.sessionTitle = '场次甲';
      duplicated.description = '[[神秘来信]]';
      expect(starLetterSummarySpans(duplicated).length).assertEqual(0);

      const mediaOnly: StarLetterEntry = new StarLetterEntry();
      mediaOnly.title = '神秘来信';
      mediaOnly.description = '{{/only.png}}';
      expect(starLetterSummarySpans(mediaOnly).length).assertEqual(0);
    });

    it('splits multiline highlights, drops blank highlights, and truncates safely on surrogate boundaries', 0, () => {
      const multiline: LegacyRichSpan[] = legacyPreviewSpans('[[第一行\n第二行]]\n前[[   ]]后{{/img.png}}尾', true);
      expect(multiline.length).assertEqual(4);
      expect(multiline[0].text).assertEqual('第一行');
      expect(multiline[0].highlight).assertTrue();
      expect(multiline[1].text).assertEqual('\n');
      expect(multiline[1].highlight).assertFalse();
      expect(multiline[2].text).assertEqual('第二行');
      expect(multiline[2].highlight).assertTrue();
      expect(multiline[3].text).assertEqual('\n前 后 尾');
      expect(multiline[3].highlight).assertFalse();

      const journeySpans: LegacyRichSpan[] = journeyNotificationPreviewSpans(
        '信件\r\n[[关键]]((查看||/profile)){{/photo.png}} 后续');
      expect(journeySpans.length).assertEqual(3);
      expect(journeySpans[0].text).assertEqual('信件 ');
      expect(journeySpans[1].text).assertEqual('关键');
      expect(journeySpans[1].highlight).assertTrue();
      expect(journeySpans[2].text).assertEqual('查看 后续');
      expect(legacyPreviewPlainText(journeySpans)).assertEqual('信件 关键查看 后续');

      const fallbackSpans: LegacyRichSpan[] = journeyNotificationPreviewSpans('{{/photo.png}}');
      expect(fallbackSpans.length).assertEqual(1);
      expect(fallbackSpans[0].text).assertEqual('打开查看来信内容');
      expect(fallbackSpans[0].highlight).assertFalse();

      // 代理对边界截断不产生半个字符，且裁剪尾部空白
      const emojiCut: LegacyRichSpan[] = legacyPreviewSpans('甲[[🌟星光]]', false, 2);
      expect(legacyPreviewPlainText(emojiCut)).assertEqual('甲');
      const spaceTrim: LegacyRichSpan[] = legacyPreviewSpans('甲乙 [[🌟星光]]', false, 4);
      expect(legacyPreviewPlainText(spaceTrim)).assertEqual('甲乙');
    });
  });
}
