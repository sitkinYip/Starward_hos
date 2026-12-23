import { common } from '@kit.AbilityKit';
import { WearAccountStore } from 'wear_common';
import { ScopedPreferences } from '../storage/ScopedPreferences';
import { createRequestIdentity } from '../network/RequestIdentity';

export class WearPreferences implements WearAccountStore {
  private readonly store: ScopedPreferences;

  constructor(context: common.UIAbilityContext) {
    this.store = new ScopedPreferences(context, 'starward_wear_v1');
  }

  /** @throws {Error} The caller keeps synchronization disabled when the store is unavailable. */
  scope(owner: string): string {
    const key = 'scope.' + owner;
    const known = this.store.get(key, '');
    if (typeof known === 'string' && known) { return known; }
    const scope = createRequestIdentity();
    this.store.saveSync(key, scope);
    return scope;
  }

  /** @throws {Error} Requires a readable account store. */
  enabled(scope: string): boolean { return this.store.get('enabled.' + scope, false) === true; }

  /** @throws {Error} Requires a writable account store. */
  enable(scope: string, value: boolean): void { this.store.saveSync('enabled.' + scope, value); }

  /** @throws {Error} A display claim must persist before the request. */
  claim(scope: string, key: string): string {
    const name = 'claim.' + scope + '.' + key;
    const known = this.store.get(name, '');
    if (typeof known === 'string' && known) { return known; }
    const value = createRequestIdentity();
    this.store.saveSync(name, value);
    return value;
  }

  /** @throws {Error} Do not discard unreadable receipts. */
  pending(scope: string): string[] {
    const raw = this.store.get('outbox.' + scope, '');
    if (typeof raw !== 'string') { throw new Error('无法读取展示回执'); }
    return raw ? raw.split(',') : [];
  }

  /** @throws {Error} The caller stops delivery on read failure. */
  completed(scope: string, key: string): boolean {
    return this.store.get('done.' + scope + '.' + key, false) === true || this.pending(scope).includes(key);
  }

  // The same durable write suppresses another presentation and schedules the server receipt.
  /** @throws {Error} Keep the watch pending until the local record is durable. */
  complete(scope: string, key: string): void {
    const keys = this.pending(scope);
    if (!keys.includes(key)) { this.store.saveSync('outbox.' + scope, keys.concat([key]).join(',')); }
  }

  /** @throws {Error} A failed save leaves the receipt retryable. */
  confirm(scope: string, key: string): void {
    this.store.saveSync('done.' + scope + '.' + key, true);
    const remaining = this.pending(scope).filter((pending: string) => pending !== key);
    this.store.saveSync('outbox.' + scope, remaining.join(','));
  }
}
