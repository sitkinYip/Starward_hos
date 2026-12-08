export type InternalJourneyTargetKind = 'lobby' | 'rewards' | 'letters' | 'passport' | 'assignment' | 'narrative' | 'invalid';

export class InternalJourneyTarget {
  readonly kind: InternalJourneyTargetKind;
  readonly assignmentId: string;
  readonly contentId: string;

  constructor(kind: InternalJourneyTargetKind, assignmentId: string = '', contentId: string = '') {
    this.kind = kind;
    this.assignmentId = assignmentId;
    this.contentId = contentId;
  }
}

/** 只解析原生来信支持的相对路径，查询参数和锚点不参与路由。 */
export function parseInternalJourneyLink(href: string): InternalJourneyTarget {
  const path: string = href.split(/[?#]/)[0];
  switch (path) {
    case '/': return new InternalJourneyTarget('lobby');
    case '/rewards': return new InternalJourneyTarget('rewards');
    case '/notifications': return new InternalJourneyTarget('letters');
    case '/profile': return new InternalJourneyTarget('passport');
  }
  const story: RegExpMatchArray | null =
    path.match(/^\/play\/([A-Za-z0-9_-]{1,100})\/content\/([A-Za-z0-9_-]{1,100})\/?$/);
  if (story !== null) { return new InternalJourneyTarget('narrative', story[1], story[2]); }
  const assignment: RegExpMatchArray | null = path.match(/^\/play\/([A-Za-z0-9_-]{1,100})\/?$/);
  return assignment === null ? new InternalJourneyTarget('invalid') : new InternalJourneyTarget('assignment', assignment[1]);
}
