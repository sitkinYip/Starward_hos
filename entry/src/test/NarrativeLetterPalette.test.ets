import { describe, expect, it } from '@ohos/hypium';
import { NarrativeLetter, NarrativeLetterCoverMeta, NarrativeLetterVariant } from '../main/ets/business/NarrativeModels';
import { CeladonBadge, celadonBadge, PostmarkLines, postmarkLines, squareSealGlyph }
  from '../main/ets/features/narrative/letter/NarrativeLetterCoverText';
import { LetterColors, letterColors, letterCoverSource, LetterDesign, letterPageNumber, lightLetterCanvas }
  from '../main/ets/features/narrative/letter/NarrativeLetterPalette';

const literaryVariants: NarrativeLetterVariant[] = ['celadon', 'nocturne', 'postmark'];

function checkDesign(variant: NarrativeLetterVariant, name: string, voice: string, palette: string[], metrics: number[]): void {
  const colors: LetterColors = letterColors(variant);
  const design: LetterDesign | undefined = colors.design;
  expect(design?.literaryName).assertEqual(name);
  expect(design?.voiceLabel).assertEqual(voice);
  if (design === undefined) { return; }
  expect([colors.canvas, colors.paper, colors.edge, colors.frame, colors.ink, colors.subdued, colors.envelope,
    colors.envelopeInk, colors.envelopeMuted, design.accent, design.highlight, design.hintFill, design.hintInk,
    design.pillFill, design.pillEdge]).assertDeepEquals(palette);
  expect([design.coverRadius, design.paperRadius, design.panelRadius, design.bodySize, design.bodyLine, design.paragraphGap])
    .assertDeepEquals(metrics);
}

export default function narrativeLetterPaletteTests(): void {
  describe('NarrativeLetterPalette', () => {
    it('retainsTheThreeExistingPaperEnvelopeAndSealPalettes', 0, () => {
      const modern: LetterColors = letterColors('modern');
      const classical: LetterColors = letterColors('classical');
      const magic: LetterColors = letterColors('magic');
      expect([modern.paper, modern.envelope, modern.seal].join('|')).assertEqual('#E7DFCC|#D6C8A8|#763F35');
      expect([classical.paper, classical.envelope, classical.seal].join('|')).assertEqual('#E4D2AA|#B93931|#763F35');
      expect([magic.paper, magic.envelope, magic.seal].join('|')).assertEqual('#10211F|#102B28|#23675D');
      expect(modern.design === undefined && classical.design === undefined && magic.design === undefined).assertTrue();
    });

    it('suppliesEachNewDesignWithItsOwnPaperAccentAndVoiceLabel', 0, () => {
      const aurora: LetterColors = letterColors('aurora');
      const editorial: LetterColors = letterColors('editorial');
      const celestial: LetterColors = letterColors('celestial');
      expect([aurora.canvas, aurora.paper, aurora.design?.accent].join('|')).assertEqual('#070A12|#0E1629|#8DB4FF');
      expect([editorial.canvas, editorial.paper, editorial.design?.accent].join('|')).assertEqual('#F3F6FB|#FFFFFF|#2F6BDB');
      expect([celestial.canvas, celestial.paper, celestial.design?.accent].join('|')).assertEqual('#080A0F|#12151C|#E3C27A');
      expect(aurora.design?.voiceLabel).assertEqual('配音伴读中');
      expect(editorial.design?.voiceLabel).assertEqual('原声伴读中');
      expect(celestial.design?.voiceLabel).assertEqual('伴读聆听中');
      expect(aurora.design?.coverRadius).assertEqual(24);
      expect(editorial.design?.coverRadius).assertEqual(20);
      expect(celestial.design?.paperRadius).assertEqual(24);
    });

    it('keepsTheApprovedInkPaperControlAndTypesettingValues', 0, () => {
      checkDesign('celadon', '青瓷松烟', '清音伴读中', ['#EBF0EC', '#F7FAF7', '#C3D2C9', '#B8C9BF', '#253832',
        '#5F736B', '#F7FAF7', '#162621', '#5F736B', '#2E6659', '#3F7F70', '#2E6659', '#F7FAF7', '#F2F7F3', '#C3D2C9'],
        [12, 12, 14, 16, 30.5, 18]);
      checkDesign('nocturne', '暮霭暗香', '夜读伴声中', ['#110F13', '#1A171D', '#3A323D', '#29C49B8C', '#DDD4C8',
        '#988D85', '#1C1820', '#F2ECE4', '#988D85', '#C49B8C', '#DFBBAE', '#24C49B8C', '#F2ECE4', '#EB1D1921', '#3A323D'],
        [18, 18, 16, 16, 30.5, 18]);
      checkDesign('postmark', '远方来邮', '留声伴读中', ['#E6E9EE', '#FAF8F3', '#CDD3DC', '#3D2F4E73', '#25364B',
        '#687688', '#FAF8F3', '#1B2B40', '#687688', '#2F4E73', '#B25951', '#2F4E73', '#FAF8F3', '#F0FAF8F3', '#CDD3DC'],
        [4, 6, 10, 16, 31, 31]);
    });

    it('青瓷题签按码点竖排且长签不挤占方印位置', 0, () => {
      const original: CeladonBadge = celadonBadge('', 180);
      expect(original.text).assertEqual('星\n海\n素\n笺');
      expect(original.fontSize).assertEqual(15);
      expect(original.lineHeight).assertEqual(19.5);
      expect(celadonBadge('山𠮷月', 180).text).assertEqual('山\n𠮷\n月');
      for (const height of [180, 205, 233]) {
        const longBadge: CeladonBadge = celadonBadge('星'.repeat(16), height);
        expect(longBadge.fontSize < original.fontSize).assertTrue();
        expect(longBadge.maxLines >= 4 && longBadge.maxLines * longBadge.lineHeight + 100 <= height).assertTrue();
      }
    });

    it('青瓷方印优先取印文首码点再回退到标题或笺', 0, () => {
      expect(squareSealGlyph('　𠮷祥印 ', '山中来信')).assertEqual('𠮷');
      expect(squareSealGlyph('  ', ' 𠮷祥如意')).assertEqual('𠮷');
      expect(squareSealGlyph('', '　')).assertEqual('笺');
    });

    it('来邮保留完整印文且邮戳三行分别回退', 0, () => {
      const meta: NarrativeLetterCoverMeta = new NarrativeLetterCoverMeta();
      const original: PostmarkLines = postmarkLines(meta);
      expect([original.top, original.center, original.bottom]).assertDeepEquals(['星海邮驿', 'STARWARD', '实寄信笺']);
      meta.seal = '山海驿站';
      meta.stampBottom = '平安抵达';
      const mixed: PostmarkLines = postmarkLines(meta);
      expect([mixed.top, mixed.center, mixed.bottom]).assertDeepEquals(['山海驿站', 'STARWARD', '平安抵达']);
      expect(squareSealGlyph(meta.seal, '信')).assertEqual('山');
      meta.stampCenter = '夜航';
      expect(postmarkLines(meta).center).assertEqual('夜航');
    });

    it('usesLightChromeOnlyOnLightScenesAndPadsBothPageNumbers', 0, () => {
      expect(lightLetterCanvas('celadon')).assertTrue();
      expect(lightLetterCanvas('postmark')).assertTrue();
      expect(lightLetterCanvas('editorial')).assertTrue();
      expect(lightLetterCanvas('nocturne')).assertFalse();
      expect(lightLetterCanvas('celestial')).assertFalse();
      expect(letterPageNumber('aurora', 1)).assertEqual('1');
      for (const variant of literaryVariants.concat('editorial')) {
        expect(letterPageNumber(variant, 1) + ' / ' + letterPageNumber(variant, 2)).assertEqual('01 / 02');
        expect(letterPageNumber(variant, 105)).assertEqual('105');
      }
    });

    it('fallsBackFromExplicitCoverToFirstPaperImageThenTheSceneAndNativeArt', 0, () => {
      for (const variant of literaryVariants.concat('editorial')) {
        const letter: NarrativeLetter = new NarrativeLetter();
        letter.variant = variant;
        expect(letterCoverSource(letter)).assertEqual('');
        letter.pageBackgroundUrl = '/scene.webp';
        expect(letterCoverSource(letter)).assertEqual('/scene.webp');
        letter.backgroundImages = ['', '/second.webp'];
        expect(letterCoverSource(letter)).assertEqual('/scene.webp');
        letter.backgroundImages[0] = '/first.webp';
        expect(letterCoverSource(letter)).assertEqual('/first.webp');
        letter.coverImageUrl = '/cover.webp';
        expect(letterCoverSource(letter)).assertEqual('/cover.webp');
        expect(letterCoverSource(letter, ['/cover.webp'])).assertEqual('/first.webp');
        expect(letterCoverSource(letter, ['/cover.webp', '/first.webp'])).assertEqual('/scene.webp');
        expect(letterCoverSource(letter, ['/cover.webp', '/first.webp', '/scene.webp'])).assertEqual('');
      }
    });
  });
}
