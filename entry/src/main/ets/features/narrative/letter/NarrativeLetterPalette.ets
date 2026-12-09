import { NarrativeLetter, NarrativeLetterVariant } from '../../../business/NarrativeModels';
import { STARWARD_RADIUS_CONTROL, STARWARD_RADIUS_PANEL } from '../../../ui/core/StarwardRadii';

export const FONT = 17;
export const LINE = 32.3;
export const PARAGRAPH_GAP = 22.95;
export const VERTICAL_COLUMN = 32.3;
export const VERTICAL_LETTER = 19.04;
export const VERTICAL_PARAGRAPH_GAP = 22;
export const VERTICAL_CARET_WIDTH = 1.36;
export const VERTICAL_CARET_HEIGHT = 17.85;
export const TURN_MS = 920;
export const LETTER_TOUCH_SIZE = 44;

export interface LetterDesign {
  readonly accent: string;
  readonly highlight: string;
  readonly glow: string;
  readonly ornament: string;
  readonly sheen: string;
  readonly panel: string;
  readonly materialTint?: string;
  readonly pillFill: string;
  readonly pillEdge: string;
  readonly hintFill: string;
  readonly hintInk: string;
  readonly coverRadius: number;
  readonly paperRadius: number;
  readonly panelRadius: number;
  readonly coverGutter: number;
  readonly readerGutter: number;
  readonly readerTop: number;
  readonly bodySize: number;
  readonly bodyLine: number;
  readonly paragraphGap: number;
  readonly paperImageOpacity: number;
  readonly voiceLabel: string;
}

export class LetterColors {
  readonly canvas: string;
  readonly paper: string;
  readonly edge: string;
  readonly frame: string;
  readonly ink: string;
  readonly subdued: string;
  readonly envelope: string;
  readonly flap: string;
  readonly fold: string;
  readonly envelopeInk: string;
  readonly envelopeMuted: string;
  readonly seal: string;
  readonly sealEdge: string;
  readonly sealInk: string;
  readonly design?: LetterDesign;

  constructor(canvas: string, paper: string, edge: string, frame: string, ink: string, subdued: string,
    envelope: string, flap: string, fold: string, envelopeInk: string, envelopeMuted: string,
    seal: string, sealEdge: string, sealInk: string, design?: LetterDesign) {
    this.canvas = canvas;
    this.paper = paper;
    this.edge = edge;
    this.frame = frame;
    this.ink = ink;
    this.subdued = subdued;
    this.envelope = envelope;
    this.flap = flap;
    this.fold = fold;
    this.envelopeInk = envelopeInk;
    this.envelopeMuted = envelopeMuted;
    this.seal = seal;
    this.sealEdge = sealEdge;
    this.sealInk = sealInk;
    this.design = design;
  }
}

export const MODERN = new LetterColors('#12130F', '#E7DFCC', '#A89B7E', '#94B49558', '#302D28', '#675F50',
  '#D6C8A8', '#E0D3B4', '#CBBB98', '#433C2E', '#756A56', '#763F35', '#94574B', '#E4C9A8');
export const CLASSICAL = new LetterColors('#12130F', '#E4D2AA', '#AD9061', '#949D392F', '#352820', '#685443',
  '#B93931', '#C8453A', '#CBBB98', '#F0CF9E', '#1E120B', '#763F35', '#94574B', '#E4C9A8');
export const MAGIC = new LetterColors('#070D0D', '#10211F', '#46756C', '#9461A99B', '#DCEBE5', '#A9C0B8',
  '#102B28', '#153A35', '#CBBB98', '#D6E8E1', '#89AFA6', '#23675D', '#6FB6AA', '#D6F3E9');

const AURORA = new LetterColors('#070A12', '#0E1629', '#4C536783', '#425D76A0', '#DCE6FA', '#8A94AD',
  '#131F38', '#131F38', '#0E1629', '#EEF3FF', '#8A94AD', '#0E1629', '#8DB4FF', '#B5D0FF', {
    accent: '#8DB4FF', highlight: '#B5D0FF', glow: '#648DB4FF', ornament: '#428DB4FF', sheen: '#537996C4',
    panel: '#182337', materialTint: '#B2131F38', pillFill: '#CB26364D', pillEdge: '#455A75',
    hintFill: '#CC344C70', hintInk: '#EEF3FF', coverRadius: STARWARD_RADIUS_PANEL, paperRadius: STARWARD_RADIUS_PANEL,
    panelRadius: STARWARD_RADIUS_PANEL, coverGutter: 30, readerGutter: 24, readerTop: 24,
    bodySize: 17, bodyLine: 27, paragraphGap: 19, paperImageOpacity: 0.15, voiceLabel: '配音伴读中'
  });

const EDITORIAL = new LetterColors('#F3F6FB', '#FFFFFF', '#DCE3EE', '#DCE3EE', '#1F2937', '#5A6478',
  '#FFFFFF', '#FFFFFF', '#F3F6FB', '#111827', '#5A6478', '#F3F6FB', '#DCE3EE', '#2F6BDB', {
    accent: '#2F6BDB', highlight: '#1F56BE', glow: '#1C2F6BDB', ornament: '#9DB4D5', sheen: '#E4EBF6',
    panel: '#FFFFFF', pillFill: '#F8FAFD', pillEdge: '#D0DAE9', hintFill: '#111827', hintInk: '#FFFFFF',
    coverRadius: 20, paperRadius: STARWARD_RADIUS_CONTROL, panelRadius: STARWARD_RADIUS_CONTROL,
    coverGutter: 22, readerGutter: 20, readerTop: 14, bodySize: 17, bodyLine: 28,
    paragraphGap: 16, paperImageOpacity: 0.10, voiceLabel: '原声伴读中'
  });

const CELESTIAL = new LetterColors('#080A0F', '#12151C', '#665E4D33', '#805D5039', '#EAE3D4', '#9C907A',
  '#15171E', '#15171E', '#12151C', '#F4EFE4', '#9C907A', '#12151C', '#D9BA76', '#E3C27A', {
    accent: '#E3C27A', highlight: '#D9BA76', glow: '#36E3C27A', ornament: '#519B8454', sheen: '#36796A4C',
    panel: '#12151C', pillFill: '#B81D1D21', pillEdge: '#5B5038', hintFill: '#49796A4C', hintInk: '#F3D899',
    coverRadius: STARWARD_RADIUS_PANEL, paperRadius: STARWARD_RADIUS_PANEL, panelRadius: STARWARD_RADIUS_PANEL,
    coverGutter: 24, readerGutter: 19, readerTop: 14, bodySize: 18, bodyLine: 35,
    paragraphGap: 22, paperImageOpacity: 0.10, voiceLabel: '伴读聆听中'
  });

export function letterColors(variant: NarrativeLetterVariant): LetterColors {
  switch (variant) {
    case 'classical': return CLASSICAL;
    case 'magic': return MAGIC;
    case 'aurora': return AURORA;
    case 'editorial': return EDITORIAL;
    case 'celestial': return CELESTIAL;
    default: return MODERN;
  }
}

export function editorialCoverSource(letter: NarrativeLetter): string {
  return letter.coverImageUrl || letter.backgroundImages[0] || letter.pageBackgroundUrl;
}
