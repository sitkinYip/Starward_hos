import { NarrativeLetterVariant } from '../../../business/NarrativeModels';

export const FONT = 17;
export const LINE = 32.3;
export const PARAGRAPH_GAP = 22.95;
export const VERTICAL_COLUMN = 32.3;
export const VERTICAL_LETTER = 19.04;
export const VERTICAL_PARAGRAPH_GAP = 22;
export const VERTICAL_CARET_WIDTH = 1.36;
export const VERTICAL_CARET_HEIGHT = 17.85;
export const TURN_MS = 920;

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

  constructor(canvas: string, paper: string, edge: string, frame: string, ink: string, subdued: string,
    envelope: string, flap: string, fold: string, envelopeInk: string, envelopeMuted: string,
    seal: string, sealEdge: string, sealInk: string) {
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
  }
}

export const MODERN = new LetterColors('#12130F', '#E7DFCC', '#A89B7E', '#94B49558', '#302D28', '#675F50',
  '#D6C8A8', '#E0D3B4', '#CBBB98', '#433C2E', '#756A56', '#763F35', '#94574B', '#E4C9A8');
export const CLASSICAL = new LetterColors('#12130F', '#E4D2AA', '#AD9061', '#949D392F', '#352820', '#685443',
  '#B93931', '#C8453A', '#CBBB98', '#F0CF9E', '#1E120B', '#763F35', '#94574B', '#E4C9A8');
export const MAGIC = new LetterColors('#070D0D', '#10211F', '#46756C', '#9461A99B', '#DCEBE5', '#A9C0B8',
  '#102B28', '#153A35', '#CBBB98', '#D6E8E1', '#89AFA6', '#23675D', '#6FB6AA', '#D6F3E9');

export function letterColors(variant: NarrativeLetterVariant): LetterColors {
  if (variant === 'classical') { return CLASSICAL; }
  return variant === 'magic' ? MAGIC : MODERN;
}
