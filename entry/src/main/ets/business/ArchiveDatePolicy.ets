export type ArchiveDateMode = 'actual' | 'custom' | 'hidden';

/** The day belongs to the adventure and has no time or UTC offset. */
export class ArchiveDatePolicy {
  readonly mode: ArchiveDateMode;
  readonly date?: string;

  constructor(mode: ArchiveDateMode = 'actual', date?: string) {
    this.mode = mode;
    if (mode === 'custom') { this.date = date; }
  }

  key(): string {
    return this.date ?? this.mode;
  }
}
