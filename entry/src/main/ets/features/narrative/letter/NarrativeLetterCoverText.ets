import { NarrativeLetterCoverMeta } from '../../../business/NarrativeModels';
import { splitCodePoints } from './NarrativeLetterController';

export interface CeladonBadge {
  text: string;
  fontSize: number;
  lineHeight: number;
  maxLines: number;
}

const BADGE_FRAME_HEIGHT = 14 + 16 + 2 + 22 + 10;
const BADGE_SEAL_HEIGHT = 10 + 26;

export function celadonBadge(badge: string, artworkHeight: number): CeladonBadge {
  const glyphs: string[] = splitCodePoints(badge || '星海素笺');
  const available: number = Math.max(4 * 19.5, Math.min(184, artworkHeight - BADGE_SEAL_HEIGHT) - BADGE_FRAME_HEIGHT);
  const compact: boolean = glyphs.length * 19.5 > available;
  const lineHeight: number = compact ? 15 : 19.5;
  return { text: glyphs.join('\n'), fontSize: compact ? 12 : 15, lineHeight: lineHeight,
    maxLines: Math.floor(available / lineHeight) };
}

export function squareSealGlyph(seal: string, title: string): string {
  return splitCodePoints(seal.trim())[0] || splitCodePoints(title.trim())[0] || '笺';
}

export interface PostmarkLines {
  top: string;
  center: string;
  bottom: string;
}

export function postmarkLines(coverMeta: NarrativeLetterCoverMeta): PostmarkLines {
  return {
    top: coverMeta.seal || '星海邮驿',
    center: coverMeta.stampCenter || 'STARWARD',
    bottom: coverMeta.stampBottom || '实寄信笺'
  };
}
