import { readBoundedText } from './BoundedTextFile';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { MilestoneCalendar } from 'wear_common';
import { photoVariant, preparedFrames, preparedPhoto } from '../../business/DatePhotoPlan';
import { DATE_FORMATS, DateFrame, datePhotoKeys, validCalendar, validDatePhoto, BookEntry } from '../../business/MilestoneBook';
import { FORM_PHOTO_BYTES, prepareMilestonePhoto, renderMilestoneFrame } from '../media/MilestonePhoto';

function directory(root: string, owner: string): string {
  if (!/^[A-Za-z0-9+/]{43}=$/.test(owner)) { throw new Error('Unknown date owner'); }
  return root + '/milestones-v1/' + owner.replace(/\+/g, '-').replace(/\//g, '_').slice(0, -1);
}

function photoPath(root: string, owner: string, key: string): string {
  if (!validDatePhoto(key)) { throw new Error('Invalid photo key'); }
  return directory(root, owner) + '/' + key;
}

function framePath(root: string, owner: string, frame: DateFrame): string {
  if (!validDatePhoto(frame.photo) || !DATE_FORMATS.includes(frame.slot)) { throw new Error('Invalid frame'); }
  return directory(root, owner) + '/' + photoVariant(frame) + '.jpg';
}

export function openDatePhoto(root: string, owner: string, frame: DateFrame): fileIo.File | null {
  let file: fileIo.File | undefined;
  try {
    const base = photoPath(root, owner, frame.photo);
    const path = preparedPhoto(frame) ? framePath(root, owner, frame) :
      base + (fileIo.accessSync(base + '_full.jpg') ? '_full.jpg' : '_form.jpg');
    file = fileIo.openSync(path,
      fileIo.OpenMode.READ_ONLY | fileIo.OpenMode.NOFOLLOW | fileIo.OpenMode.NONBLOCK);
    const stat = fileIo.statSync(file.fd);
    if (stat.isFile() && stat.size > 0 && stat.size <= FORM_PHOTO_BYTES) { return file; }
  } catch { /* Missing image falls back to the built-in background. */ }
  if (file) { try { fileIo.closeSync(file); } catch { /* Already inaccessible. */ } }
  return null;
}

export class DateJournal {
  calendar: MilestoneCalendar;
  watchId: string;
  constructor(calendar: MilestoneCalendar, watchId: string = '') {
    this.calendar = calendar;
    this.watchId = watchId;
  }
}

function validJournal(value: DateJournal): boolean {
  return !!value && Object.keys(value).length === 2 && validCalendar(value.calendar) &&
    (value.watchId === '' || value.calendar.items.some((item: BookEntry) => item.id === value.watchId));
}

// Only the authenticated app writes this owner-scoped journal. Forms read the separate published projection.
export class MilestoneStore {
  private readonly root: string;
  constructor(root: string) { this.root = root; }

  /** @throws {Error} The view model suspends edits until the journal is readable. */
  load(owner: string): DateJournal | undefined {
    const dir = directory(this.root, owner);
    const parent = this.root + '/milestones-v1';
    if (!fileIo.accessSync(parent)) { fileIo.mkdirSync(parent); }
    if (!fileIo.accessSync(dir)) { fileIo.mkdirSync(dir); }
    const path = dir + '/calendar.json';
    const text = this.read(path, 524288);
    if (text === undefined) { return undefined; }
    const parsed = JSON.parse(text) as DateJournal;
    if (validJournal(parsed)) { return parsed; }
    const calendar = parsed as Object as MilestoneCalendar;
    if (!validCalendar(calendar)) { throw new Error('Damaged date journal'); }
    return new DateJournal(calendar);
  }

  save(owner: string, calendar: MilestoneCalendar, watchId: string = ''): void {
    const data = new DateJournal(calendar, watchId);
    if (!validJournal(data)) { throw new Error('Invalid date journal'); }
    this.write(directory(this.root, owner) + '/calendar.json', JSON.stringify(data));
  }

  favorites(owner: string): string[] {
    try {
      const path = directory(this.root, owner) + '/colors.json';
      const values = JSON.parse(this.read(path, 2048) ?? '[]') as string[];
      return Array.isArray(values) ? values.filter((color: string) =>
        typeof color === 'string' && /^#[a-fA-F0-9]{8}$/.test(color)).slice(0, 72) : [];
    } catch { return []; }
  }

  saveFavorites(owner: string, values: string[]): void {
    this.write(directory(this.root, owner) + '/colors.json', JSON.stringify(values));
  }

  /** @throws {Error} Unexpected I/O errors must not be treated as an empty journal. */
  protected read(path: string, limit: number): string | undefined {
    return fileIo.accessSync(path) ? readBoundedText(path, limit) : undefined;
  }

  protected write(path: string, text: string): void {
    const bytes = new util.TextEncoder().encodeInto(text).buffer as ArrayBuffer;
    if (bytes.byteLength < text.length) { throw new Error('Incomplete UTF-8 encoding'); }
    const temp = path + '.tmp';
    try {
      const file = fileIo.openSync(temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY);
      try {
        if (fileIo.writeSync(file.fd, bytes) !== bytes.byteLength) { throw new Error('Incomplete date journal'); }
        fileIo.fsyncSync(file.fd);
      } finally {
        fileIo.closeSync(file);
      }
      fileIo.renameSync(temp, path);
    } catch (error) {
      try { fileIo.unlinkSync(temp); } catch { /* No partial file. */ }
      throw error as Error;
    }
  }

  image(owner: string, frame: DateFrame, editing: boolean, shared: boolean): string {
    if (!owner || !validDatePhoto(frame.photo)) { return ''; }
    if (!editing && preparedPhoto(frame)) { return fileUri.getUriFromPath(framePath(this.root, owner, frame)); }
    // A legacy independent photo may have only a thumbnail or a form JPEG.
    const suffix = frame.photo.startsWith('day2_') || shared || frame.slot === 'full' ? '_full.jpg' :
      frame.slot === 'list' ? '_thumb.jpg' : '_form.jpg';
    return fileUri.getUriFromPath(photoPath(this.root, owner, frame.photo) + suffix);
  }

  async importPhoto(owner: string, key: string, uri: string, current: () => boolean): Promise<void> {
    const base = photoPath(this.root, owner, key);
    try {
      await prepareMilestonePhoto(uri, base, current);
    } catch (error) {
      this.discard(owner, key);
      throw error as Error;
    }
  }

  /** @throws {Error} The save operation discards incomplete outputs and retains the previous journal. */
  async renderFrame(owner: string, frame: DateFrame, width: number, current: () => boolean): Promise<void> {
    await renderMilestoneFrame(photoPath(this.root, owner, frame.photo) + '_full.jpg',
      framePath(this.root, owner, frame), frame, width, current);
  }

  discardFrame(owner: string, frame: DateFrame): void {
    if (owner && preparedPhoto(frame)) {
      void fileIo.unlink(framePath(this.root, owner, frame)).catch(() => {});
    }
  }

  discard(owner: string, key: string): void {
    if (!owner || !validDatePhoto(key)) { return; }
    const base = photoPath(this.root, owner, key);
    for (const suffix of key.startsWith('day2_') ? ['_full.jpg'] : ['_full.jpg', '_thumb.jpg', '_form.jpg']) {
      void fileIo.unlink(base + suffix).catch(() => {});
    }
  }

  // Remove only our own unreferenced files left by a process interruption.
  /** @throws {Error} The best-effort sweep may be retried on the next launch. */
  async sweep(owner: string, items: BookEntry[]): Promise<void> {
    const dir = directory(this.root, owner);
    const names = await fileIo.listFile(dir);
    const used = new Set<string>();
    for (const item of items) {
      for (const key of datePhotoKeys(item.look)) { used.add(key); }
      for (const frame of preparedFrames(item.look)) { used.add(photoVariant(frame)); }
    }
    for (const name of names) {
      const match = /^(day2?_[0-9a-f]{32})_(thumb|form|full)\.jpg$/.exec(name) ??
        /^(day2_[0-9a-f]{32}_(list|square|wide|large|portrait)_\d+_(fit|\d+_\d+))\.jpg$/.exec(name);
      if (!match || used.has(match[1])) { continue; }
      const path = dir + '/' + name;
      const stat = await fileIo.stat(path);
      if (stat.mtime * 1000 < Date.now() - 86400000) { await fileIo.unlink(path); }
    }
  }
}
