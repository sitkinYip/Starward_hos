type LegacyRichKind = 'text' | 'image' | 'video';
type LegacyRichMode = 'content' | 'clueBody' | 'cluePreview';

export class LegacyRichSpan {
  readonly text: string;
  readonly highlight: boolean;
  readonly linkTarget: string;

  constructor(text: string, highlight: boolean = false, linkTarget: string = '') {
    this.text = text;
    this.highlight = highlight;
    this.linkTarget = linkTarget;
  }
}

export class LegacyRichBlock {
  readonly kind: LegacyRichKind;
  readonly spans: LegacyRichSpan[];
  readonly url: string;
  readonly poster: string;

  constructor(kind: LegacyRichKind, spans: LegacyRichSpan[] = [], url: string = '', poster: string = '') {
    this.kind = kind;
    this.spans = spans;
    this.url = url;
    this.poster = poster;
  }
}

export function isLegacyInternalLink(href: string): boolean {
  return href.startsWith('/') && !href.startsWith('//') && !/[\\\u0000-\u001f\u007f]/.test(href);
}

function destination(raw: string): string {
  const href: string = raw.trim();
  if (/[\\\u0000-\u001f\u007f]/.test(href)) { return ''; }
  return isLegacyInternalLink(href) || /^https?:\/\/[^/?#\s@]+(?:[/?#]|$)/i.test(href) ? href : '';
}

function mediaDestination(raw: string, mode: LegacyRichMode): string {
  const href: string = destination(raw);
  return mode === 'clueBody' && /^http:/i.test(href) ? '' : href;
}

/** Group adjacent spans for native wrapping, keeping separate media blocks in authored order. */
export function legacyRichBlocks(content: string, mode: LegacyRichMode = 'content'): LegacyRichBlock[] {
  const tokens: RegExp = /\[\[[\s\S]*?\]\]|\(\([\s\S]*?\|\|[\s\S]*?\)\)(?!\))|\{\{[\s\S]*?\}\}|<<[\s\S]*?>>/g;
  const blocks: LegacyRichBlock[] = [];
  let spans: LegacyRichSpan[] = [];
  const append = (text: string, highlight: boolean = false, href: string = ''): void => {
    if (text.length > 0) { spans.push(new LegacyRichSpan(text.replace(/\r\n/g, '\n'), highlight, href)); }
  };
  let from: number = 0;
  let match: RegExpExecArray | null = tokens.exec(content);
  while (match !== null) {
    const token: string = match[0];
    const image: boolean = token.startsWith('{{');
    const video: boolean = token.startsWith('<<');
    const value: string = token.slice(2, -2);
    const separator: number = value.indexOf('||');
    const before: string = content.slice(from, match.index);
    let media: string = '';
    if ((image || video) && mode !== 'cluePreview') {
      media = mediaDestination(image || separator < 0 ? value : value.slice(0, separator), mode);
    }
    append(media.length > 0 && mode === 'clueBody' ? before.replace(/\r?\n$/, '') : before);
    if (token.startsWith('[[')) {
      append(value, true);
    } else if (token.startsWith('((')) {
      const label: string = value.slice(0, separator);
      append(label || token, false, label.length > 0 && mode !== 'cluePreview' ?
        destination(value.slice(separator + 2)) : '');
    } else if (media.length > 0) {
      if (spans.length > 0) { blocks.push(new LegacyRichBlock('text', spans)); }
      spans = [];
      const poster: string = video && separator >= 0 ? mediaDestination(value.slice(separator + 2), mode) : '';
      blocks.push(new LegacyRichBlock(image ? 'image' : 'video', [], media, poster));
    }
    from = match.index + token.length;
    if (mode !== 'content' && (media.length > 0 || ((image || video) && /\r?\n$/.test(before)))) {
      // The media block supplies its own vertical spacing. Keep the other authored blank lines.
      if (content.startsWith('\r\n', from)) { from += 2; } else if (content.startsWith('\n', from)) { from++; }
    }
    match = tokens.exec(content);
  }
  append(content.slice(from));
  if (spans.length > 0) { blocks.push(new LegacyRichBlock('text', spans)); }
  return blocks;
}

export function legacyImageSources(blocks: LegacyRichBlock[]): string[] {
  return blocks.filter((block: LegacyRichBlock) => block.kind === 'image')
    .map((block: LegacyRichBlock) => block.url);
}

function appendPreviewSpan(spans: LegacyRichSpan[], text: string, highlight: boolean): void {
  if (text.length === 0) { return; }
  const lastIndex: number = spans.length - 1;
  if (lastIndex >= 0 && !highlight && !spans[lastIndex].highlight) {
    spans[lastIndex] = new LegacyRichSpan(`${spans[lastIndex].text}${text}`, false);
    return;
  }
  spans.push(new LegacyRichSpan(text, highlight));
}

function truncatePreviewSpans(spans: LegacyRichSpan[], maxLength: number): LegacyRichSpan[] {
  if (maxLength <= 0) { return spans; }
  const result: LegacyRichSpan[] = [];
  let remaining: number = maxLength;

  for (const span of spans) {
    if (remaining <= 0) { break; }
    if (span.text.length <= remaining) {
      result.push(span);
      remaining -= span.text.length;
      continue;
    }
    let cut: number = remaining;
    // 避免在 UTF-16 代理对中间截断表情符号等增补字符
    if (cut > 0) {
      const lastCode: number = span.text.charCodeAt(cut - 1);
      if (lastCode >= 0xd800 && lastCode <= 0xdbff) { cut -= 1; }
    }
    if (cut > 0) {
      result.push(new LegacyRichSpan(span.text.slice(0, cut), span.highlight));
    }
    remaining = 0;
  }

  while (result.length > 0) {
    const lastIndex: number = result.length - 1;
    const last: LegacyRichSpan = result[lastIndex];
    const trimmed: string = last.text.replace(/\s+$/, '');
    if (trimmed.length === 0) {
      result.pop();
      continue;
    }
    if (trimmed.length < last.text.length) {
      result[lastIndex] = new LegacyRichSpan(trimmed, last.highlight);
    }
    break;
  }
  return result;
}

/** 将旧版富文本标记解析为列表摘要可用的内联片段（保留高亮、去链接交互、隐藏媒体）。 */
export function legacyPreviewSpans(content: string, preserveLineBreaks: boolean = false,
  maxLength: number = 0): LegacyRichSpan[] {
  if (content.length === 0) { return []; }
  const spans: LegacyRichSpan[] = [];
  let pendingBreak: boolean = false;
  let pendingSpace: boolean = false;

  const markBreak = (): void => {
    if (spans.length === 0) { return; }
    if (preserveLineBreaks) {
      pendingBreak = true;
      pendingSpace = false;
    } else {
      pendingSpace = true;
    }
  };

  const markSeparator = (): void => {
    if (spans.length > 0 && !pendingBreak) { pendingSpace = true; }
  };

  const feedInlineLine = (line: string, highlight: boolean): void => {
    const hasLeading: boolean = /^[ \t\f\v]/.test(line);
    const hasTrailing: boolean = /[ \t\f\v]$/.test(line);
    const body: string = line.replace(/[ \t\f\v]+/g, ' ').trim();
    if (body.length === 0) {
      markSeparator();
      return;
    }
    if (spans.length > 0) {
      if (pendingBreak) {
        appendPreviewSpan(spans, '\n', false);
        pendingBreak = false;
        pendingSpace = false;
      } else if (pendingSpace || hasLeading) {
        appendPreviewSpan(spans, ' ', false);
        pendingSpace = false;
      }
    }
    appendPreviewSpan(spans, body, highlight);
    if (hasTrailing) { pendingSpace = true; }
  };

  const feedText = (raw: string, highlight: boolean): void => {
    if (!preserveLineBreaks) {
      const hasLeading: boolean = /^\s/.test(raw);
      const hasTrailing: boolean = /\s$/.test(raw);
      const body: string = raw.replace(/\s+/g, ' ').trim();
      if (body.length === 0) {
        markSeparator();
        return;
      }
      if (spans.length > 0 && (pendingSpace || hasLeading)) {
        appendPreviewSpan(spans, ' ', false);
        pendingSpace = false;
      }
      appendPreviewSpan(spans, body, highlight);
      if (hasTrailing) { pendingSpace = true; }
      return;
    }

    const lines: string[] = raw.replace(/\r\n/g, '\n').split('\n');
    for (let index: number = 0; index < lines.length; index++) {
      if (index > 0) { markBreak(); }
      feedInlineLine(lines[index], highlight);
    }
  };

  for (const block of legacyRichBlocks(content)) {
    if (block.kind !== 'text') {
      markSeparator();
      continue;
    }
    for (const span of block.spans) {
      feedText(span.text, span.highlight);
    }
  }

  return truncatePreviewSpans(spans, maxLength);
}

export function legacyPreviewPlainText(spans: LegacyRichSpan[]): string {
  return spans.map((span: LegacyRichSpan) => span.text).join('');
}

/** 序列化列表摘要的文本与高亮边界，供 ForEach 键值精确感知富文本变更。 */
export function legacyPreviewKey(spans: LegacyRichSpan[]): string {
  return spans.map((span: LegacyRichSpan) => `${span.highlight ? 'H' : 'P'}:${span.text.length}:${span.text}`).join('');
}
