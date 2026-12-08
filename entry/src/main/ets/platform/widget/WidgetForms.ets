import { formBindingData, formProvider } from '@kit.FormKit';
import { fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  currentWidgetJourney, WidgetCompanion, WidgetJourney, WidgetKind, WidgetPayload, WidgetSnapshot, widgetPayload
} from '../../business/WidgetSnapshot';
import { AppEnvironment } from '../AppEnvironment';
import { HostedPrivacy, HostedPrivacyState } from '../network/HostedPrivacy';
import { WidgetForm, WidgetStore } from './WidgetStore';

const FORM_NOT_INSTALLED: number = 16501001;
const FORM_NO_LONGER_OWNED: number = 16501003;
const FORM_ADD_GRACE_MS: number = 2000;

class WidgetBinding {
  readonly widgetPayload: string;

  constructor(widgetPayload: string) { this.widgetPayload = widgetPayload; }
}

class WidgetImageBinding extends WidgetBinding {
  readonly formImages: Record<string, number> = {};

  constructor(widgetPayload: string, key: string, fd: number) {
    super(widgetPayload);
    this.formImages[key] = fd;
  }
}

export function initialWidgetBinding(kind: WidgetKind, wide: boolean): formBindingData.FormBindingData {
  return formBindingData.createFormBindingData(new WidgetBinding(JSON.stringify(widgetPayload(kind, wide, null, 0))));
}

/** Serializes disk commits and System Form Kit delivery across app and extension processes. */
export class WidgetForms {
  private pending: Promise<void> = Promise.resolve();
  private readonly retry: Set<string> = new Set<string>();
  private readonly store: WidgetStore;

  constructor(store: WidgetStore) { this.store = store; }

  reconcile(): Promise<void> {
    return this.enqueue(async () => {
      const previous: WidgetSnapshot | null = this.store.snapshot();
      const current: WidgetSnapshot | null = this.currentSnapshot(previous);
      if (current === null || current !== previous) { await this.commit(previous, current); }
    });
  }

  publish(summary: WidgetSnapshot | null, avatarData: ArrayBuffer | null = null): Promise<void> {
    return this.enqueue(async () => {
      let previous: WidgetSnapshot | null = this.store.snapshot();
      const next: WidgetSnapshot | null = this.currentSnapshot(summary);
      if (previous !== null && next !== null && previous.owner !== next.owner) {
        await this.commit(previous, null);
        previous = null;
      }
      await this.commit(previous, next, avatarData);
    });
  }

  private async commit(previous: WidgetSnapshot | null, next: WidgetSnapshot | null,
    avatarData: ArrayBuffer | null = null): Promise<void> {
    const before: string = JSON.stringify(previous);
    const after: string = JSON.stringify(next);
    if (next !== null && before === after && this.retry.size === 0) { return; }
    const forms: WidgetForm[] = this.store.forms().filter((form: WidgetForm) => !form.temporary);
    try {
      if (next === null || before !== after) { this.store.saveSnapshot(next, avatarData); }
    } catch (error) {
      try {
        this.store.saveSnapshot(null);
      } finally {
        await this.deliver(forms, null, false);
      }
      throw error as Error;
    }
    const changed: WidgetForm[] = forms.filter((form: WidgetForm) => next === null || this.retry.has(form.id) ||
      // Comparing with the old display before its deadline also detects that-only changes.
      JSON.stringify(widgetPayload(form.kind, form.wide, previous, 0)) !==
        JSON.stringify(widgetPayload(form.kind, form.wide, next, 0)));
    await this.deliver(changed, next, true, previous);
    const revokedCompanion: boolean = previous?.companion != null && next?.companion == null;
    const priorAvatar: string = previous?.passport.avatarKey ?? '';
    const removedAvatar: boolean = priorAvatar.length > 0 && priorAvatar !== (next?.passport.avatarKey ?? '');
    if (next === null || revokedCompanion || removedAvatar) {
      const pending: WidgetForm[] = changed.filter((form: WidgetForm) => this.retry.has(form.id) &&
        (next === null || (form.kind === 'companion' && revokedCompanion) || (form.kind === 'passport' && removedAvatar)));
      await this.deliver(pending, next, false);
      if (pending.some((form: WidgetForm) => form.kind === 'passport' && this.retry.has(form.id))) {
        throw new Error('Passport form refresh did not complete');
      }
    }
  }

  async add(form: WidgetForm): Promise<void> {
    await this.enqueue(async () => {
      const forms: WidgetForm[] = this.store.forms().filter((item: WidgetForm) => item.id !== form.id);
      forms.push(form);
      this.store.saveForms(forms);
      if (!form.temporary) { await this.refreshRegistered(form, true); }
    });
    if (this.retry.has(form.id)) {
      await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 250); });
      await this.refresh(form.id, true);
    }
  }

  refresh(id: string, adding: boolean = false): Promise<void> {
    return this.enqueue(async () => {
      const form: WidgetForm | undefined = this.store.forms().find((item: WidgetForm) => item.id === id);
      if (form === undefined || form.temporary) { return; }
      await this.refreshRegistered(form, adding);
    });
  }

  change(id: string, wide?: boolean): Promise<void> {
    return this.enqueue(async () => {
      const forms: WidgetForm[] = this.store.forms();
      const index: number = forms.findIndex((form: WidgetForm) => form.id === id);
      if (index < 0) { return; }
      const previous: WidgetForm = forms[index];
      const form: WidgetForm = new WidgetForm(id, previous.kind, wide ?? previous.wide,
        wide === undefined ? false : previous.temporary, previous.createdAt);
      forms[index] = form;
      this.store.saveForms(forms);
      if (!form.temporary) { await this.refreshRegistered(form, true); }
    });
  }

  remove(id: string): Promise<void> {
    return this.enqueue(async () => { this.prune([id]); });
  }

  private enqueue(task: () => Promise<void>): Promise<void> {
    const running: Promise<void> = this.pending.then(() => this.store.exclusive(task));
    this.pending = running.catch(() => {});
    return running;
  }

  private async refreshRegistered(form: WidgetForm, schedule: boolean): Promise<void> {
    const previous: WidgetSnapshot | null = this.store.snapshot();
    const current: WidgetSnapshot | null = this.currentSnapshot(previous);
    if (current !== previous) { await this.commit(previous, current); }
    await this.deliver([form], current, schedule);
  }

  private currentSnapshot(snapshot: WidgetSnapshot | null): WidgetSnapshot | null {
    if (snapshot === null || (AppEnvironment.hostedPrivacy && HostedPrivacy.getState() !== HostedPrivacyState.ALLOWED)) {
      return null;
    }
    const now: number = Date.now();
    const journey: WidgetJourney = currentWidgetJourney(snapshot.journey, now) ?? snapshot.journey;
    const grant: WidgetCompanion | null = snapshot.companion;
    const companion: WidgetCompanion | null = grant !== null && grant.expiresAt <= now ? null : grant;
    return journey === snapshot.journey && companion === grant ? snapshot :
      new WidgetSnapshot(snapshot.owner, snapshot.demo, journey, snapshot.passport, companion);
  }

  private expiry(kind: WidgetKind, snapshot: WidgetSnapshot | null): number {
    if (kind === 'companion') { return snapshot?.companion?.expiresAt ?? 0; }
    return kind === 'journey' ? snapshot?.journey.endsAt ?? 0 : 0;
  }

  private async deliver(forms: WidgetForm[], snapshot: WidgetSnapshot | null, schedule: boolean,
    previous: WidgetSnapshot | null = null): Promise<void> {
    const codes: number[] = await Promise.all(forms.map((form: WidgetForm) => this.send(form, snapshot,
      schedule && (this.expiry(form.kind, previous) !== this.expiry(form.kind, snapshot) || this.retry.has(form.id)))));
    const removed: string[] = [];
    const now: number = Date.now();
    for (let index: number = 0; index < forms.length; index++) {
      if (codes[index] === FORM_NO_LONGER_OWNED ||
        (codes[index] === FORM_NOT_INSTALLED && now - forms[index].createdAt > FORM_ADD_GRACE_MS)) {
        removed.push(forms[index].id);
      }
    }
    this.prune(removed);
  }

  private async send(form: WidgetForm, snapshot: WidgetSnapshot | null, schedule: boolean): Promise<number> {
    const now: number = Date.now();
    const payload: WidgetPayload = widgetPayload(form.kind, form.wide, snapshot, now);
    try {
      await this.updateBinding(form.id, payload, snapshot);
      this.retry.delete(form.id);
    } catch (error) {
      this.retry.add(form.id);
      const code: number = (error as BusinessError).code ?? 0;
      hilog.warn(0, 'StarwardWidget', 'Form update failed (%{public}d)', code);
      return code;
    }
    const expiry: number = payload.companion?.expiresAt ?? payload.journey?.endsAt ?? 0;
    if (schedule && expiry > now) {
      try {
        await formProvider.setFormNextRefreshTime(form.id, Math.max(5, Math.ceil((expiry - now) / 60000)));
      } catch (error) {
        hilog.warn(0, 'StarwardWidget', 'Form deadline not scheduled (%{public}d)', (error as BusinessError).code ?? 0);
      }
    }
    return 0;
  }

  private async updateBinding(id: string, payload: WidgetPayload, snapshot: WidgetSnapshot | null): Promise<void> {
    const passport = payload.passport;
    const key: string = passport?.avatarKey ?? '';
    if (snapshot !== null && passport !== null && key.length > 0) {
      const avatar: fileIo.File | null = this.store.openPassportAvatar(snapshot);
      if (avatar !== null) {
        try {
          const binding: WidgetImageBinding = new WidgetImageBinding(JSON.stringify(payload), key, avatar.fd);
          await formProvider.updateForm(id, formBindingData.createFormBindingData(binding));
          return;
        } catch (error) {
          const code: number = (error as BusinessError).code ?? 0;
          if (code === FORM_NOT_INSTALLED || code === FORM_NO_LONGER_OWNED) { throw error as Error; }
          hilog.warn(0, 'StarwardWidget', 'Passport image update failed (%{public}d)', code);
        } finally {
          fileIo.closeSync(avatar);
        }
      }
      passport.avatarKey = '';
    }
    await formProvider.updateForm(id, formBindingData.createFormBindingData(new WidgetBinding(JSON.stringify(payload))));
  }

  private prune(ids: string[]): void {
    if (ids.length === 0) { return; }
    this.store.saveForms(this.store.forms().filter((form: WidgetForm) => !ids.includes(form.id)));
    for (const id of ids) { this.retry.delete(id); }
  }
}
