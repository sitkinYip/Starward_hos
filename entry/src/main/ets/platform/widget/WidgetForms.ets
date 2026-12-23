import { openMilestoneManager } from './MilestoneManager';
import { nextMilestoneTick, selectMilestone } from 'wear_common';
import { photoVariant } from '../../business/DatePhotoPlan';
import { DateFormat } from '../../business/MilestoneBook';
import { formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  clearedSnapshot, WidgetClearMode, currentWidgetJourney, WidgetCompanion, WidgetJourney, WidgetKind, WidgetPayload, WidgetSnapshot, widgetPayload
} from '../../business/WidgetSnapshot';
import { AppEnvironment } from '../AppEnvironment';
import { HostedPrivacy, HostedPrivacyState } from '../network/HostedPrivacy';
import { WidgetForm, WidgetStore } from './WidgetStore';

function formFormat(form: WidgetForm): DateFormat {
  switch (form.dimension) {
    case formInfo.FormDimension.Dimension_4_4: return 'large';
    case formInfo.FormDimension.DIMENSION_6_4: return 'portrait';
    default: return form.wide ? 'wide' : 'square';
  }
}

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
  private publishedMidnight: number = 0;
  private readonly store: WidgetStore;

  constructor(store: WidgetStore) { this.store = store; }

  reconcile(): Promise<void> {
    return this.enqueue(async () => {
      const previous: WidgetSnapshot | null = this.store.snapshot();
      const current: WidgetSnapshot | null = this.currentSnapshot(previous);
      if (current === null || current !== previous) { await this.commit(previous, current); }
    });
  }

  selectedDate(owner: string, id: string): string {
    const form = this.store.forms().find((item: WidgetForm) => item.kind === 'milestone' && !item.temporary &&
      item.id === id && item.dateOwner === owner);
    const snapshot = this.store.snapshot();
    if (!form || snapshot?.owner !== owner || !snapshot.milestones) { return ''; }
    return selectMilestone(snapshot.milestones, form.selectedDate)?.id ?? '';
  }

  async addDate(owner: string, id: string, dimension: number): Promise<boolean> {
    let opened = false;
    await this.enqueue(async () => {
      const snapshot = this.currentSnapshot(this.store.snapshot());
      if (!snapshot?.milestones || snapshot.datesOnly || snapshot.owner !== owner ||
        !selectMilestone(snapshot.milestones, id)) { return; }
      this.store.setPending(owner, id);
      opened = openMilestoneManager(dimension);
      if (!opened) { this.store.cancelPending(); }
    });
    return opened;
  }

  cancelAdd(): Promise<void> { return this.enqueue(async () => this.store.cancelPending()); }

  publish(summary: WidgetSnapshot | null, avatarData: ArrayBuffer | null = null,
    mode: WidgetClearMode = 'hide'): Promise<void> {
    return this.enqueue(async () => {
      let previous: WidgetSnapshot | null = this.store.snapshot();
      let next: WidgetSnapshot | null = this.currentSnapshot(summary ?? clearedSnapshot(previous, mode));
      if (!summary) { this.store.cancelPending(); }
      // A cold start can publish the player before the separate date request has completed.
      if (next && !next.milestones && previous?.owner === next.owner && previous.milestones) {
        next = new WidgetSnapshot(next.owner, next.demo, next.journey, next.passport, next.companion, previous.milestones);
      }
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
    // Also repair missed system refreshes on the first foreground publish of a new day.
    const now = Date.now();
    const midnight = next?.milestones?.items.length ? now + nextMilestoneTick(now) : 0;
    const dateChanged = midnight !== this.publishedMidnight;
    if (next !== null && before === after && !dateChanged && this.retry.size === 0) { return; }
    const registered = this.store.forms();
    let resetSelection = false;
    for (const form of registered) {
      if (form.kind !== 'milestone') { continue; }
      if (!form.dateOwner && (previous || next)) {
        form.dateOwner = previous?.owner ?? next?.owner;
        resetSelection = true;
      }
      if (form.selectedDate && next?.milestones && form.dateOwner === next.owner &&
        !selectMilestone(next.milestones, form.selectedDate)) {
        form.selectedDate = '';
        resetSelection = true;
      }
    }
    const forms = registered.filter((form: WidgetForm) => !form.temporary);
    try {
      if (resetSelection) { this.store.saveForms(registered); }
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
      (form.kind === 'milestone' && (dateChanged || resetSelection ||
        JSON.stringify(previous?.milestones) !== JSON.stringify(next?.milestones))) ||
      // Comparing with the old display before its deadline also detects that-only changes.
      JSON.stringify(widgetPayload(form.kind, form.wide, previous, 0)) !==
        JSON.stringify(widgetPayload(form.kind, form.wide, next, 0)));
    await this.deliver(changed, next, true, previous);
    this.publishedMidnight = midnight;
    const revokedCompanion: boolean = previous?.companion != null && next?.companion == null;
    const priorAvatar: string = previous?.passport.avatarKey ?? '';
    const removedAvatar: boolean = priorAvatar.length > 0 && priorAvatar !== (next?.passport.avatarKey ?? '');
    const removedDate = previous?.milestones !== undefined && JSON.stringify(previous.milestones) !== JSON.stringify(next?.milestones);
    if (next === null || revokedCompanion || removedAvatar || removedDate) {
      const pending: WidgetForm[] = changed.filter((form: WidgetForm) => this.retry.has(form.id) &&
        (next === null || (form.kind === 'milestone' && removedDate) || (form.kind === 'companion' && revokedCompanion) || (form.kind === 'passport' && removedAvatar)));
      await this.deliver(pending, next, false);
      if (pending.some((form: WidgetForm) => (form.kind === 'passport' || form.kind === 'milestone') && this.retry.has(form.id))) {
        throw new Error('Private form refresh did not complete');
      }
    }
  }

  private bindDate(form: WidgetForm): void {
    if (form.kind !== 'milestone' || form.temporary) { return; }
    const snapshot = this.currentSnapshot(this.store.snapshot());
    if (!snapshot || snapshot.datesOnly) { return; }
    form.dateOwner = snapshot.owner;
    if (snapshot.milestones) {
      const pending = this.store.pendingDate(snapshot.owner);
      if (pending && selectMilestone(snapshot.milestones, pending)) { form.selectedDate = pending; }
    }
  }

  async add(form: WidgetForm): Promise<void> {
    await this.enqueue(async () => {
      const registered = this.store.forms();
      const existing = registered.find((item: WidgetForm) => item.id === form.id && item.kind === form.kind);
      const forms = registered.filter((item: WidgetForm) => item.id !== form.id);
      if (existing?.dateOwner && !existing.temporary) {
        // A provider restart can redeliver onAddForm while the picker is open.
        form.dateOwner = existing.dateOwner;
        form.selectedDate = existing.selectedDate;
      } else { this.bindDate(form); }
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

  change(id: string, wide?: boolean, dimension?: number): Promise<void> {
    return this.enqueue(async () => {
      const forms: WidgetForm[] = this.store.forms();
      const index: number = forms.findIndex((form: WidgetForm) => form.id === id);
      if (index < 0) { return; }
      const previous: WidgetForm = forms[index];
      const form: WidgetForm = new WidgetForm(id, previous.kind, wide ?? previous.wide,
        wide === undefined ? false : previous.temporary, previous.createdAt);
      form.selectedDate = previous.selectedDate;
      form.dateOwner = previous.dateOwner;
      form.dimension = dimension ?? previous.dimension;
      if (previous.temporary && !form.temporary) { this.bindDate(form); }
      forms[index] = form;
      this.store.saveForms(forms);
      if (!form.temporary) { await this.refreshRegistered(form, true); }
    });
  }

  remove(id: string): Promise<void> {
    return this.enqueue(async () => {
      const form = this.store.forms().find((item: WidgetForm) => item.id === id);
      if (form?.kind === 'milestone') { this.store.cancelPending(); }
      this.prune([id]);
    });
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
      new WidgetSnapshot(snapshot.owner, snapshot.demo, journey, snapshot.passport, companion, snapshot.milestones);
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
    if (form.kind === 'milestone' && form.dateOwner !== snapshot?.owner) { snapshot = null; }
    const payload: WidgetPayload = widgetPayload(form.kind, form.wide, snapshot, now, form.selectedDate, formFormat(form));
    try {
      await this.updateBinding(form.id, payload, snapshot);
      this.retry.delete(form.id);
    } catch (error) {
      this.retry.add(form.id);
      const code: number = (error as BusinessError).code ?? 0;
      hilog.warn(0, 'StarwardWidget', 'Form update failed (%{public}d)', code);
      return code;
    }
    const expiry: number = payload.milestone?.refreshAt ?? payload.companion?.expiresAt ?? payload.journey?.endsAt ?? 0;
    if ((schedule || form.kind === 'milestone') && expiry > now) {
      try {
        await formProvider.setFormNextRefreshTime(form.id, Math.max(5, Math.ceil((expiry - now) / 60000)));
      } catch (error) {
        hilog.warn(0, 'StarwardWidget', 'Form deadline not scheduled (%{public}d)', (error as BusinessError).code ?? 0);
      }
    }
    return 0;
  }

  /** @throws {Error} The sender records failed host deliveries for retry. */
  private async updateBinding(id: string, payload: WidgetPayload, snapshot: WidgetSnapshot | null): Promise<void> {
    const look = payload.milestone?.look;
    const frame = look?.frames?.[0];
    if (snapshot && look?.photo && frame) {
      const photo = this.store.datePhoto(snapshot.owner, frame);
      if (photo) {
        try {
          const binding = new WidgetImageBinding(JSON.stringify(payload), photoVariant(frame), photo.fd);
          await formProvider.updateForm(id, formBindingData.createFormBindingData(binding));
          return;
        } catch (error) {
          const code = (error as BusinessError).code;
          if (code === FORM_NOT_INSTALLED || code === FORM_NO_LONGER_OWNED) { throw error as Error; }
        } finally { fileIo.closeSync(photo); }
      }
      // Each host has a private copy of the look, so only this delivery drops its photo.
      look.photo = '';
      if (look.frames?.length) { look.frames[0].photo = ''; }
    }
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
