import { describe, expect, it } from '@ohos/hypium';
import { NarrativeLetter } from '../main/ets/business/NarrativeModels';
import { editorialCoverSource, LetterColors, letterColors } from '../main/ets/features/narrative/letter/NarrativeLetterPalette';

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

    it('fallsBackFromExplicitCoverToFirstPaperImageThenTheScene', 0, () => {
      const letter: NarrativeLetter = new NarrativeLetter();
      expect(editorialCoverSource(letter)).assertEqual('');
      letter.pageBackgroundUrl = '/scene.webp';
      expect(editorialCoverSource(letter)).assertEqual('/scene.webp');
      letter.backgroundImages = ['', '/second.webp'];
      expect(editorialCoverSource(letter)).assertEqual('/scene.webp');
      letter.backgroundImages[0] = '/first.webp';
      expect(editorialCoverSource(letter)).assertEqual('/first.webp');
      letter.coverImageUrl = '/cover.webp';
      expect(editorialCoverSource(letter)).assertEqual('/cover.webp');
    });
  });
}
