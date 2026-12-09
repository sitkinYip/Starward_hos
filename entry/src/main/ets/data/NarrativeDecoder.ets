import { NarrativeBless, NarrativeBlessLine, NarrativeContent, NarrativeLetter, NarrativeLetterVariant, NarrativeParagraph,
  NarrativeParagraphAlign } from '../business/NarrativeModels';
import { GameFailure } from '../business/Models';
import { JsonReader } from './JsonReader';

function invalid(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '服务返回了不兼容的剧情内容，请重试或联系管理员。');
}

const reader: JsonReader = new JsonReader(invalid);

function text(value: Object, max: number, fallback?: string): string {
  if (value === undefined && fallback !== undefined) { return fallback; }
  const content: string = reader.text(value, false, max);
  if (fallback === undefined && content.trim().length === 0) { throw invalid(); }
  return content;
}

function integer(value: Object, fallback: number, min: number, max: number): number {
  return value === undefined ? fallback : reader.integer(value, max, min);
}

function media(value: Object): string {
  const source: string = text(value, 4000, '').trim();
  // Match the input boundary shared by the native image/audio loaders. They validate and resolve the destination at load time.
  if (/[\s\\\u0000-\u001f\u007f]/.test(source)) { return ''; }
  return /^(?:https:\/\/[^/?#@]+(?:[/?#]|$)|\/(?!\/))/i.test(source) ? source : '';
}

function paragraph(value: Object): NarrativeParagraph {
  const source: Record<string, Object> = reader.record(value);
  const align: string = reader.oneOf(text(source['align'], 6, 'left'), ['left', 'center', 'right', 'top', 'bottom']);
  const result: NarrativeParagraph = new NarrativeParagraph();
  result.content = text(source['content'], 16000);
  result.align = align as NarrativeParagraphAlign;
  result.delayMs = integer(source['delayMs'], 0, 0, 600000);
  result.audioUrl = media(source['audioUrl']);
  return result;
}

function letter(payload: Record<string, Object>): NarrativeLetter {
  const variant: string = reader.oneOf(payload['variant'], ['modern', 'classical', 'magic', 'aurora', 'editorial', 'celestial']);
  const result: NarrativeLetter = new NarrativeLetter();
  result.variant = variant as NarrativeLetterVariant;
  result.from = text(payload['from'], 200, '');
  result.description = text(payload['description'], 2000, '');
  result.hintText = text(payload['hintText'], 200, result.hintText);
  result.coverImageUrl = media(payload['coverImageUrl']);
  result.paragraphs = reader.array(payload['paragraphs'], 100, 1).map(paragraph);
  result.backgroundImages = payload['backgroundImages'] === undefined ? [] :
    reader.array(payload['backgroundImages'], 30).map(media);
  result.pageBackgroundUrl = media(payload['pageBackgroundUrl']);
  result.mainAudioUrl = media(payload['mainAudioUrl']);
  result.typingSpeedMs = integer(payload['typingSpeedMs'], 60, 1, 2000);
  return result;
}

function blessLine(value: Object): NarrativeBlessLine {
  const line: Record<string, Object> = reader.record(value);
  const result: NarrativeBlessLine = new NarrativeBlessLine();
  result.text = text(line['text'], 16000);
  result.durationMs = integer(line['durationMs'], 3000, 0, 600000);
  result.audioUrl = media(line['audioUrl']);
  return result;
}

function bless(payload: Record<string, Object>): NarrativeBless {
  const result: NarrativeBless = new NarrativeBless();
  result.from = text(payload['from'], 200, '');
  result.phrases = reader.array(payload['phrases'], 100, 1).map(blessLine);
  result.closingLines = payload['closingLines'] === undefined ? [] :
    reader.array(payload['closingLines'], 100).map(blessLine);
  result.mainAudioUrl = media(payload['mainAudioUrl']);
  return result;
}

/** Decodes the payload of an authorized narrative detail response. */
export function decodeNarrative(body: string): NarrativeContent {
  const source: Record<string, Object> = reader.parse(body);
  const payload: Record<string, Object> = reader.record(source['payload']);
  const result: NarrativeContent = new NarrativeContent();
  result.id = text(source['id'], 100);
  result.title = text(source['title'], 200);
  const kind: Object = source['kind'];
  if (kind === 'letter') {
    result.letter = letter(payload);
  } else if (kind === 'bless') {
    result.kind = 'bless';
    result.bless = bless(payload);
  } else {
    throw invalid();
  }
  return result;
}
