import { GameplayClue } from '../../business/GameplayModels';
import { SessionClueEntry } from '../../business/StarLetters';
import { StarLettersViewModel } from '../StarLettersViewModel';

interface MailboxClueReadingBindings {
  model: () => StarLettersViewModel;
  active: () => boolean;
  hasPanelSpace: () => boolean;
  revision: () => number;
  handoffChanged: (active: boolean) => void;
}

/** 维护已授权的线索阅读及外链交接。 */
@ObservedV2
export class MailboxClueReading {
  @Trace clue: GameplayClue | null = null;
  @Trace entry: SessionClueEntry | null = null;
  private linkHandoff: boolean = false;
  private readonly bindings: MailboxClueReadingBindings;

  constructor(bindings: MailboxClueReadingBindings) { this.bindings = bindings; }

  syncScope(inScope: boolean, foreground: boolean): void {
    if (!inScope || (!foreground && !this.linkHandoff)) { this.clear(); }
  }

  clear(): void {
    this.bindings.model().cancelOpenCombination();
    this.entry = null;
    this.close();
    this.setLinkHandoff(false);
  }

  close(): void { this.clue = null; }

  setLinkHandoff(active: boolean): void {
    if (active === this.linkHandoff) { return; }
    this.linkHandoff = active;
    this.bindings.handoffChanged(active);
  }

  async open(entry: SessionClueEntry): Promise<void> {
    const model: StarLettersViewModel = this.bindings.model();
    if (!this.bindings.active() || this.clue !== null || model.openingClueId.length > 0 ||
      model.clues.loading || !this.bindings.hasPanelSpace()) { return; }
    const revision: number = this.bindings.revision();
    this.entry = entry;
    const clue: GameplayClue | null = await model.openCombination(entry);
    if (this.bindings.active() && revision === this.bindings.revision()) { this.clue = clue; }
  }

  async retry(refresh: () => Promise<void>): Promise<void> {
    const entry: SessionClueEntry | null = this.entry;
    if (entry !== null && this.bindings.model().clues.entries.some((item: SessionClueEntry) => item.id === entry.id)) {
      await this.open(entry);
    } else {
      await refresh();
    }
  }

  async revalidateAfterLink(): Promise<void> {
    const entry: SessionClueEntry | null = this.entry;
    const clue: GameplayClue | null = this.clue;
    if (!this.bindings.active() || entry === null || clue === null) { return; }
    const authorized: GameplayClue | null = await this.bindings.model().openCombination(entry);
    if (this.bindings.active() && this.entry === entry && this.clue === clue &&
      (authorized === null || JSON.stringify(authorized) !== JSON.stringify(clue))) {
      this.close();
    }
  }
}
