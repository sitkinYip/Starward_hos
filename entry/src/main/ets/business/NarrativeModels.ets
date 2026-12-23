export type NarrativeKind = 'letter' | 'bless';
export type NarrativeLetterVariant = 'modern' | 'classical' | 'magic' | 'aurora' | 'editorial' | 'celestial' |
  'celadon' | 'nocturne' | 'postmark';
export type NarrativeParagraphAlign = 'left' | 'center' | 'right' | 'top' | 'bottom';

export class NarrativeParagraph {
  content: string = '';
  align: NarrativeParagraphAlign = 'left';
  delayMs: number = 0;
  audioUrl: string = '';
}

export class NarrativeLetterCoverMeta {
  badge: string = '';
  seal: string = '';
  footer: string = '';
  lead: string = '';
  route: string = '';
  stampCenter: string = '';
  stampBottom: string = '';
}

export class NarrativeLetter {
  variant: NarrativeLetterVariant = 'modern';
  from: string = '';
  description: string = '';
  hintText: string = '点击开启信件';
  paragraphs: NarrativeParagraph[] = [];
  coverImageUrl: string = '';
  coverMeta: NarrativeLetterCoverMeta = new NarrativeLetterCoverMeta();
  backgroundImages: string[] = [];
  pageBackgroundUrl: string = '';
  mainAudioUrl: string = '';
  typingSpeedMs: number = 60;
}

export class NarrativeBlessLine {
  text: string = '';
  durationMs: number = 3000;
  audioUrl: string = '';
}

export class NarrativeBless {
  from: string = '';
  phrases: NarrativeBlessLine[] = [];
  closingLines: NarrativeBlessLine[] = [];
  mainAudioUrl: string = '';
}

export class NarrativeContent {
  wearableLine: string = '';
  wearableIcon: string = '';
  wearableHaloColor: string = '';
  id: string = '';
  kind: NarrativeKind = 'letter';
  title: string = '';
  letter: NarrativeLetter | null = null;
  bless: NarrativeBless | null = null;

  hasPresentation(): boolean {
    return this.kind === 'letter' ? this.letter !== null : this.bless !== null;
  }
}
