import { photoVariant, preparedFrames } from '../../business/DatePhotoPlan';
import { DateDraft } from './DateDraft';
import { DayRules, validDayRules, MilestoneCalendar, validCalendarDay } from 'wear_common';
import { BookEntry, withDateLook, WatchDateChoice, DateFormat, DateFrame, DateLook, datePhotoKeys,
  localDateId, LOCAL_DATE_LIMIT, makeBook, syncBook, validBookEntry, validTextColor } from '../../business/MilestoneBook';
import { GameFailure } from '../../business/Models';
import { createRequestIdentity } from '../../platform/network/RequestIdentity';
import { pickMilestonePhoto } from '../../platform/media/MilestonePhoto';
import { MilestoneStore } from '../../platform/storage/MilestoneStore';

function newKey(prefix: string): string {
  return prefix + createRequestIdentity().replace(/-/g, '').toLowerCase();
}

export interface DateFormActions {
  add: (owner: string, id: string, dimension: number) => Promise<boolean>;
  cancel: () => void;
  selection: (owner: string, formId: string) => string;
}

@ObservedV2
export class MilestoneBookViewModel {
  @Trace watchId: string = '';
  watchChanged: () => void = () => {};
  @Trace favorites: string[] = [];
  @Trace items: BookEntry[] = [];
  @Trace selectedId: string = '';
  @Trace private originRow: string = '';
  @Trace listStart: number = 0;
  @Trace openRevision: number = 0;
  @Trace draft: DateDraft | null = null;
  @Trace notice: string = '';
  @Trace syncError: string = '';
  @Trace refreshing: boolean = false;
  @Trace storageError: string = '';
  private owner: string = '';
  private store?: MilestoneStore;
  private forms?: DateFormActions;
  private changed: () => void = () => {};
  private initialized = false;
  private calendarCurrent = false;
  private importing = false;

  attach(store: MilestoneStore, forms: DateFormActions): void {
    this.store = store;
    this.forms = forms;
  }

  bind(owner: string, changed: () => void): void {
    this.reset();
    this.owner = owner;
    this.changed = changed;
    if (!owner || !this.store) { return; }
    try {
      const cached = this.store.load(owner);
      this.favorites = this.store.favorites(owner);
      this.items = (cached?.calendar.items ?? []) as BookEntry[];
      this.watchId = cached?.watchId ?? '';
      this.initialized = cached !== undefined;
      void this.store.sweep(owner, this.items).catch(() => {});
    } catch {
      this.storageError = '本机纪念日读取失败，已暂停写入以保护原记录。请重新打开应用。';
    }
  }

  reset(): void {
    this.cancelEdit();
    this.selectedId = '';
    this.originRow = '';
    this.listStart = 0;
    this.items = [];
    this.watchId = '';
    this.favorites = [];
    this.owner = '';
    this.initialized = false;
    this.calendarCurrent = false;
    this.changed = () => {};
    this.notice = '';
    this.syncError = '';
    this.refreshing = false;
    this.storageError = '';
  }

  watchEntry(): BookEntry | undefined {
    if (!this.owner) { return undefined; }
    if (this.watchId) { return this.items.find((item: BookEntry) => item.id === this.watchId); }
    return this.items.find((item: BookEntry) => !localDateId(item.id));
  }

  watchChoice(): WatchDateChoice {
    return { entry: this.watchEntry(), pinned: !!this.watchId, current: this.calendarCurrent };
  }

  @Computed
  get watchTarget(): string {
    return this.watchId || this.items.find((item: BookEntry) => !localDateId(item.id))?.id || '';
  }

  selectWatch(id: string): string {
    if (!this.owner || !this.store || this.storageError) { return '暂时无法保存手表选择，请重新打开应用。'; }
    if (id && !this.items.some((item: BookEntry) => item.id === id)) { return '这条日期已不可用，请重新选择。'; }
    if (this.watchId === id) { return ''; }
    // Selection alone never republishes desktop forms or sweeps photos.
    try { this.store.save(this.owner, makeBook(this.items), id); }
    catch { return '未能保存手表选择，请检查存储空间后重试。'; }
    this.watchId = id;
    this.watchChanged();
    return '';
  }

  snapshot(): MilestoneCalendar | undefined {
    return this.initialized ? makeBook(this.items) : undefined;
  }

  selected(): BookEntry | undefined {
    return this.items.find((item: BookEntry) => item.id === this.selectedId);
  }

  // A desktop launch has no source row in this window. Never match it to
  // a recycled cell, even if the same entry was open before backgrounding.
  get fromList(): boolean { return !!this.selectedId && this.originRow === this.selectedId; }

  openRow(id: string): void {
    if (!this.owner || this.draft || this.selectedId || !this.items.some((item: BookEntry) => item.id === id)) { return; }
    this.originRow = id;
    this.selectedId = id;
  }

  open(formId: string = ''): void {
    // Reusing the destination must dismiss its previous sheet, even when
    // the tapped form points at the same date.
    this.openRevision++;
    this.originRow = '';
    this.listStart = 0;
    this.cancelEdit();
    this.notice = '';
    this.selectedId = formId && this.owner ? this.forms?.selection(this.owner, formId) ?? '' : '';
    if (!this.selected()) { this.selectedId = ''; }
  }

  sync(cloud: MilestoneCalendar): void {
    if (!this.owner) { return; }
    const book = syncBook(this.items, cloud);
    const first = !this.calendarCurrent;
    this.calendarCurrent = true;
    if (this.initialized && JSON.stringify(book.items) === JSON.stringify(this.items)) {
      if (first) { this.watchChanged(); }
      return;
    }
    const retained = book.items.some((item: BookEntry) => item.id === this.watchId);
    this.commit(book, true, retained ? this.watchId : '');
    if (this.draft?.id && !book.items.some((item: BookEntry) => item.id === this.draft?.id)) {
      this.cancelEdit();
      this.notice = '这条纪念日已停止同步。';
    }
  }

  private commit(book: MilestoneCalendar, remote: boolean = false, watchId: string = this.watchId): boolean {
    if (!this.owner) { return false; }
    try {
      if (this.storageError || (!remote && !this.store)) { throw new Error('Journal unavailable'); }
      this.store?.save(this.owner, book, watchId);
      const used = new Set<string>();
      for (const item of book.items) {
        const look = (item as BookEntry).look;
        for (const key of datePhotoKeys(look)) { used.add(key); }
        for (const frame of preparedFrames(look)) { used.add(photoVariant(frame)); }
      }
      for (const old of this.items) {
        for (const frame of preparedFrames(old.look)) {
          if (!used.has(photoVariant(frame))) { this.store?.discardFrame(this.owner, frame); }
        }
        for (const key of datePhotoKeys(old.look)) {
          if (!used.has(key)) { this.store?.discard(this.owner, key); }
        }
      }
    } catch {
      if (!remote) { return false; }
      this.syncError = '同步结果暂未保存到本机，请检查存储空间后重试。';
    }
    this.initialized = true;
    this.items = book.items as BookEntry[];
    this.watchId = watchId;
    this.watchChanged();
    if (!this.selected()) { this.selectedId = ''; this.originRow = ''; }
    this.changed();
    return true;
  }

  edit(item?: BookEntry): void {
    if (!this.owner || this.storageError) { return; }
    this.cancelEdit();
    this.notice = '';
    this.draft = new DateDraft(item);
    this.draft.onWatch = !!item && item.id === this.watchId;
  }

  cancelEdit(): void {
    for (const key of this.draft?.staged ?? []) { this.store?.discard(this.owner, key); }
    this.draft = null;
  }

  saveFavorites(values: string[], draft: DateDraft): void {
    if (!this.owner || this.draft !== draft || !this.store) { return; }
    const colors = values.filter((value: string) => /^#?[a-fA-F0-9]{8}$/.test(value)).slice(0, 72)
      .map((value: string) => '#' + value.slice(-8));
    try {
      this.store.saveFavorites(this.owner, colors);
      this.favorites = colors;
    } catch { draft.error = '颜色收藏未保存，请检查本机存储空间。'; }
  }

  resetLook(): void {
    if (!this.draft) { return; }
    const look = new DateLook();
    if (this.draft.look.watchIcon !== undefined) { look.watchIcon = this.draft.look.watchIcon; }
    if (this.draft.look.rules) { look.rules = this.draft.look.rules; }
    this.draft.look = look;
    this.draft.ink = this.draft.look.color;
    this.draft.error = '';
  }

  private discardUnused(draft: DateDraft): void {
    const used = draft.usedPhotos();
    for (const key of draft.staged) {
      if (!used.includes(key)) { this.store?.discard(this.owner, key); }
    }
    draft.staged = draft.staged.filter((key: string) => used.includes(key));
  }

  finishFraming(keep: boolean): void {
    if (!this.draft?.framing) { return; }
    this.draft.endFraming(keep);
    this.discardUnused(this.draft);
  }

  back(): boolean {
    if (this.draft?.framing) { this.finishFraming(false); return true; }
    if (this.draft) { this.cancelEdit(); return true; }
    if (this.selectedId) {
      // Direct opens do not build a hidden list. Start it near the target on
      // back, preserving the existing scroller for in-app opens.
      if (!this.fromList) {
        this.listStart = Math.max(0, this.items.findIndex((item: BookEntry) => item.id === this.selectedId) - 1);
      }
      this.selectedId = '';
      this.originRow = '';
      this.notice = '';
      return true;
    }
    return false;
  }

  async save(screenWidthPx: number = 1440): Promise<boolean> {
    const draft = this.draft;
    if (!draft || draft.framing || draft.preparing || !this.owner) { return false; }
    let item = draft.preview();
    const rules = new DayRules(item.type, draft.rules());
    rules.today = rules.today.trim();
    rules.before = rules.before.trim();
    rules.after = rules.after.trim();
    rules.ordinal = rules.ordinal.trim();
    rules.unit = rules.unit.trim();
    if (!validDayRules(rules)) { draft.error = '请检查自定义文案的长度和特殊字符。'; return false; }
    const look = new DateLook(draft.look);
    look.rules = rules;
    item.look = look;
    if (draft.local() && !item.label) { draft.error = '给这个日子起个名字吧。'; return false; }
    if (!validCalendarDay(item.date)) { draft.error = '请选择有效日期。'; return false; }
    if (!validTextColor(draft.ink)) { draft.error = '请输入六位色值，例如 #FFFFFF。'; return false; }
    const next = this.items.slice();
    if (!item.id) {
      if (next.filter((entry: BookEntry) => localDateId(entry.id)).length >= LOCAL_DATE_LIMIT) {
        draft.error = '本机已保存 128 条日期，请先删除不需要的记录。';
        return false;
      }
      item.id = newKey('local_');
      next.push(item);
    } else {
      const index = next.findIndex((entry: BookEntry) => entry.id === item.id);
      if (index < 0) { draft.error = '这条日期已不存在。'; return false; }
      if (!draft.local()) {
        const current = next[index];
        item = withDateLook(current, look);
      }
      next[index] = item;
    }
    if (!validBookEntry(item)) { draft.error = '名称最多 24 个字符，请去掉换行和特殊控制符。'; return false; }
    const watch = draft.onWatch ? item.id : this.watchId === item.id ? '' : this.watchId;
    const previous = this.items.find((entry: BookEntry) => entry.id === item.id);
    const existing = preparedFrames(previous?.look).map((frame: DateFrame) => photoVariant(frame));
    const pending = preparedFrames(item.look).filter((frame: DateFrame) => !existing.includes(photoVariant(frame)));
    if (pending.length) {
      if (!await this.saveFrames(draft, pending, screenWidthPx, makeBook(next), watch)) { return false; }
    } else if (!this.commit(makeBook(next), false, watch)) {
      draft.error = '未能保存，请检查本机存储空间。';
      return false;
    }
    const used = datePhotoKeys(item.look);
    draft.staged = draft.staged.filter((key: string) => !used.includes(key));
    this.cancelEdit();
    this.selectedId = item.id;
    return true;
  }

  // New image paths stay private to the draft until every required output is
  // ready. A refresh, cancellation or account change invalidates that snapshot.
  private async saveFrames(draft: DateDraft, frames: DateFrame[], width: number, next: MilestoneCalendar,
    watch: string): Promise<boolean> {
    const store = this.store;
    const owner = this.owner;
    const items = this.items;
    const look = draft.look;
    const choice = this.watchId;
    if (!store || this.importing) { draft.error = '正在处理照片，请稍后重试。'; return false; }
    const current = (): boolean => this.draft === draft && owner === this.owner && items === this.items &&
      this.watchId === choice && draft.look === look;
    const started: DateFrame[] = [];
    let saved = false;
    this.importing = true;
    draft.preparing = true;
    draft.error = '';
    try {
      for (const frame of frames) {
        started.push(frame);
        await store.renderFrame(owner, frame, width, current);
        if (!current()) { draft.error = '日期或设置有更新，请确认后再次保存。'; return false; }
      }
      saved = this.commit(next, false, watch);
      if (!saved) { draft.error = '未能保存，请检查本机存储空间。'; }
      return saved;
    } catch (error) {
      draft.error = error instanceof GameFailure ? error.message : '生成卡片照片失败，原背景已保留。请重试。';
      return false;
    } finally {
      if (!saved) {
        for (const frame of started) { store.discardFrame(owner, frame); }
      }
      draft.preparing = false;
      this.importing = false;
    }
  }

  remove(id: string): void {
    if (!localDateId(id) || id !== this.selectedId) { return; }
    const next = this.items.filter((item: BookEntry) => item.id !== id);
    if (this.commit(makeBook(next), false, this.watchId === id ? '' : this.watchId)) { this.cancelEdit(); this.notice = ''; }
    else if (this.draft) { this.draft.error = '删除失败，请稍后再试。'; }
  }

  // Reuse the prepared list image while the larger local file decodes.
  // Independently chosen photos must never flash in the wrong layout.
  cover(item: BookEntry): string {
    if (!item.look || !this.owner) { return ''; }
    const full = new DateFrame('full', item.look);
    const row = new DateFrame('list', item.look);
    if (!row.photo || row.photo !== full.photo || photoVariant(row) === photoVariant(full)) { return ''; }
    return this.image(item, 'list');
  }

  image(item: BookEntry, format: DateFormat, editing: boolean = false, common: boolean = false): string {
    if (!item.look) { return ''; }
    const frame = new DateFrame(format, item.look, common);
    return this.store?.image(this.owner, frame, editing, frame.photo === item.look.photo) ?? '';
  }

  async pickPhoto(): Promise<void> {
    const draft = this.draft;
    const store = this.store;
    const owner = this.owner;
    if (!owner || !draft || !store || draft.preparing) { return; }
    if (this.importing) { draft.error = '正在释放上一张照片，请稍后重试。'; return; }
    this.importing = true;
    draft.preparing = true;
    draft.error = '';
    const mode = draft.framing;
    const target = mode === 'single' ? draft.target : undefined;
    const current = (): boolean => this.owner === owner && this.draft === draft &&
      draft.framing === mode && (!target || draft.target === target);
    try {
      const uri = await pickMilestonePhoto();
      if (!uri || !current()) { return; }
      const key = newKey('day2_');
      await store.importPhoto(owner, key, uri, current);
      if (!current()) { store.discard(owner, key); return; }
      draft.staged.push(key);
      draft.replacePhoto(key);
      this.discardUnused(draft);
    } catch (error) {
      if (current()) { draft.error = error instanceof GameFailure ? error.message : '照片处理失败，原背景已保留，请尝试其他照片。'; }
    } finally {
      draft.preparing = false;
      this.importing = false;
    }
  }

  cancelAdd(): void { this.forms?.cancel(); }

  async add(id: string, dimension: number): Promise<boolean> {
    const owner = this.owner;
    if (!owner || !this.forms || !this.items.some((entry: BookEntry) => entry.id === id)) { return false; }
    try { return await this.forms.add(owner, id, dimension) && owner === this.owner; } catch { return false; }
  }
}
