import { readBoundedText } from '../storage/BoundedTextFile';
import { bookDateId, DateFrame } from '../../business/MilestoneBook';
import { openDatePhoto } from '../storage/MilestoneStore';
import { util } from '@kit.ArkTS';
import { fileIo } from '@kit.CoreFileKit';
import {
  validWidgetAvatarData, validWidgetSnapshot, WIDGET_AVATAR_MAX_BYTES, widgetAvatarKey, WidgetKind,
  WidgetSnapshot, widgetFormId
} from '../../business/WidgetSnapshot';
import { preferenceKey } from '../storage/AccountPreferenceKey';
import { AppEnvironment } from '../AppEnvironment';

const FILE_MISSING: number = 13900002;
const FILE_EXISTS: number = 13900015;
const SUMMARY_FILE: string = 'summary.json';
const FORMS_FILE: string = 'forms.json';
const AVATAR_DIRECTORY: string = 'passport-avatar';

export function isWidgetKind(name: Object | undefined): boolean {
  return name === 'journey' || name === 'passport' || name === 'companion' || name === 'milestone';
}

export class WidgetForm {
  readonly id: string;
  readonly kind: WidgetKind;
  readonly wide: boolean;
  readonly temporary: boolean;
  readonly createdAt: number;
  selectedDate?: string;
  dateOwner?: string;
  dimension?: number;

  constructor(id: string, kind: WidgetKind, wide: boolean, temporary: boolean, createdAt: number = Date.now()) {
    this.id = id;
    this.kind = kind;
    this.wide = wide;
    this.temporary = temporary;
    this.createdAt = createdAt;
  }
}

class StoredWidgetSnapshot {
  readonly scope: string;
  readonly summary: WidgetSnapshot;

  constructor(scope: string, summary: WidgetSnapshot) {
    this.scope = scope;
    this.summary = summary;
  }
}

/** Both provider processes use the application filesDir and take the same lock before reading or writing. */
export class WidgetStore {
  private readonly root: string;
  private readonly directory: string;
  private readonly scope: string;
  private readonly digest: (parts: string[]) => string;

  constructor(filesDir: string, digest: (parts: string[]) => string = preferenceKey) {
    this.root = filesDir;
    this.directory = filesDir + '/starward-widgets-v1';
    this.digest = digest;
    this.scope = this.environmentScope();
  }

  private environmentScope(): string {
    if (AppEnvironment.configurationError.length > 0) { return ''; }
    try {
      return this.digest([AppEnvironment.endpoint || 'mock', AppEnvironment.caData,
        AppEnvironment.hostedPrivacy.toString()]);
    } catch {
      return '';
    }
  }

  owner(playerId: string): string {
    if (this.scope.length === 0) { return ''; }
    try { return this.digest([this.scope, playerId]); } catch { return ''; }
  }

  /** @throws If the shared lock or the transaction cannot complete. */
  async exclusive(task: () => Promise<void>): Promise<void> {
    try {
      fileIo.mkdirSync(this.directory);
    } catch (error) {
      if ((error as BusinessError).code !== FILE_EXISTS) { throw error as Error; }
    }
    try {
      const lock: fileIo.File = fileIo.openSync(this.directory + '/provider.lock',
        fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
      try {
        await lock.lock(true);
        await task();
      } finally {
        fileIo.closeSync(lock);
      }
    } catch (error) {
      throw error as Error;
    }
  }

  snapshot(): WidgetSnapshot | null {
    try {
      const text: string = readBoundedText(this.directory + '/' + SUMMARY_FILE, 524288);
      const stored: StoredWidgetSnapshot = JSON.parse(text) as StoredWidgetSnapshot;
      const summary: WidgetSnapshot = stored.summary;
      if (Object.keys(stored).length !== 2 || this.scope.length === 0 || stored.scope !== this.scope ||
        !validWidgetSnapshot(summary) ||
        summary.owner.match(/^[A-Za-z0-9+/]{43}=$/)?.[0] !== summary.owner) { return null; }
      return summary;
    } catch {
      return null;
    }
  }

  saveSnapshot(summary: WidgetSnapshot | null, avatarData: ArrayBuffer | null = null): void {
    if (summary === null || this.scope.length === 0) {
      try {
        this.discard(SUMMARY_FILE);
        this.discard(SUMMARY_FILE + '.tmp');
      } finally {
        this.discardPassportAvatar();
      }
    } else {
      if (!validWidgetSnapshot(summary)) { throw new Error('Invalid widget summary'); }
      this.savePassportAvatar(summary, avatarData);
      this.write(SUMMARY_FILE, JSON.stringify(new StoredWidgetSnapshot(this.scope, summary)));
    }
  }

  private avatarFile(summary: WidgetSnapshot): string {
    const key: string = summary.passport.avatarKey ?? '';
    const owner: string = summary.owner;
    if (this.scope.length === 0 || !widgetAvatarKey(key) || owner.match(/^[A-Za-z0-9+/]{43}=$/)?.[0] !== owner) {
      return '';
    }
    return AVATAR_DIRECTORY + '/' + owner.replace(/\+/g, '-').replace(/\//g, '_').slice(0, -1) + '-' + key;
  }

  private boundedAvatar(stat: fileIo.Stat): boolean {
    return stat.isFile() && stat.size > 0 && stat.size <= WIDGET_AVATAR_MAX_BYTES;
  }

  private savePassportAvatar(summary: WidgetSnapshot, data: ArrayBuffer | null): void {
    const name: string = this.avatarFile(summary);
    if (name.length > 0) {
      try {
        if (this.boundedAvatar(fileIo.statSync(this.directory + '/' + name))) { return; }
      } catch {
        // Missing images can be installed by an authenticated App publication.
      }
    }
    this.discardPassportAvatar();
    if (name.length === 0 || data === null || !validWidgetAvatarData(data)) { return; }
    try {
      fileIo.mkdirSync(this.directory + '/' + AVATAR_DIRECTORY);
      this.write(name, data);
    } catch {
      this.discardPassportAvatar();
    }
  }

  private discardPassportAvatar(): void {
    try {
      fileIo.rmdirSync(this.directory + '/' + AVATAR_DIRECTORY);
    } catch (error) {
      if ((error as BusinessError).code !== FILE_MISSING) { throw error as Error; }
    }
  }

  /** Called under the provider lock. The caller owns the returned file. */
  openPassportAvatar(summary: WidgetSnapshot): fileIo.File | null {
    const name: string = this.avatarFile(summary);
    if (name.length === 0) { return null; }
    let file: fileIo.File | null = null;
    try {
      file = fileIo.openSync(this.directory + '/' + name,
        fileIo.OpenMode.READ_ONLY | fileIo.OpenMode.NOFOLLOW | fileIo.OpenMode.NONBLOCK);
      if (!this.boundedAvatar(fileIo.statSync(file.fd))) { return null; }
      const opened: fileIo.File = file;
      file = null;
      return opened;
    } catch {
      return null;
    } finally {
      if (file !== null) { fileIo.closeSync(file); }
    }
  }

  forms(): WidgetForm[] {
    try {
      const forms: WidgetForm[] = JSON.parse(readBoundedText(this.directory + '/' + FORMS_FILE, 262144)) as WidgetForm[];
      return forms.filter((form: WidgetForm) => form !== null && widgetFormId(form.id) === form.id &&
        isWidgetKind(form.kind) && typeof form.wide === 'boolean' && typeof form.temporary === 'boolean' &&
        (form.dateOwner === undefined || (typeof form.dateOwner === 'string' && /^[A-Za-z0-9+/]{43}=$/.test(form.dateOwner))) &&
        Number.isSafeInteger(form.createdAt) && (form.selectedDate === undefined || form.selectedDate === '' ||
          bookDateId(form.selectedDate)));
    } catch {
      return [];
    }
  }

  datePhoto(owner: string, frame: DateFrame): fileIo.File | null {
    return openDatePhoto(this.root, owner, frame);
  }

  setPending(owner: string, id: string): void {
    this.write('date-add.json', JSON.stringify({ owner, id, expires: Date.now() + 120000 }));
  }

  cancelPending(): void { this.discard('date-add.json'); }

  // The picker creates several real instances in one batch, then discards all but the chosen size.
  pendingDate(owner: string): string {
    try {
      const value = JSON.parse(readBoundedText(this.directory + '/date-add.json', 1024)) as Record<string, Object>;
      if (value['owner'] !== owner || !Number.isSafeInteger(value['expires']) || Number(value['expires']) < Date.now() ||
        !bookDateId(value['id'] as string)) { return ''; }
      return value['id'] as string;
    } catch { return ''; }
  }

  saveForms(forms: WidgetForm[]): void {
    this.write(FORMS_FILE, JSON.stringify(forms));
  }

  private write(name: string, value: string | ArrayBuffer): void {
    const target: string = this.directory + '/' + name;
    const temporary: string = target + '.tmp';
    const bytes: ArrayBuffer =
      typeof value === 'string' ? new util.TextEncoder().encodeInto(value).buffer as ArrayBuffer : value;
    try {
      const file: fileIo.File = fileIo.openSync(temporary,
        fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      try {
        if (fileIo.writeSync(file.fd, bytes) !== bytes.byteLength) {
          throw new Error('Incomplete widget state write');
        }
        fileIo.fsyncSync(file.fd);
      } finally {
        fileIo.closeSync(file);
      }
      fileIo.renameSync(temporary, target);
    } catch (error) {
      this.discard(name + '.tmp');
      throw error as Error;
    }
  }

  private discard(name: string): void {
    try {
      fileIo.unlinkSync(this.directory + '/' + name);
    } catch (error) {
      if ((error as BusinessError).code !== FILE_MISSING) { throw error as Error; }
    }
  }
}
