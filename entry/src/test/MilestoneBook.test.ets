import { annualTarget, annualLabel, DayRules, decodeWearPacket, encodeWearPacket, MilestoneCalendar, milestoneDays, milestonePrefix,
  WearAwakeningStateMachine, WearCompanionConfig, WearFinale, WearP2pPacket, WearSyncProfile, wearDisplay } from 'wear_common';
import { describe, expect, it } from '@ohos/hypium';
import { fileIo } from '@kit.CoreFileKit';
import { PhotoRegion, PhotoSize, photoVariant, preparedFrames } from '../main/ets/business/DatePhotoPlan';
import { DateCropGeometry } from '../main/ets/business/DateCropGeometry';
import { BookEntry, DATE_FORMATS, DateCrop, DateFrame, DateLook, DateText, datePhotoKeys, dateText, formattedDay,
  dateShadowTint, dayNumber, formLook, makeBook, syncBook, validCalendar, validLook } from '../main/ets/business/MilestoneBook';
import { widgetMilestone, validWidgetMilestone } from '../main/ets/business/WidgetMilestone';
import { decodeMilestones } from '../main/ets/data/MilestoneDecoder';
import { applyWatchDate } from '../main/ets/business/WearDate';
import { GameFailure } from '../main/ets/business/Models';
import { clearedSnapshot, readWidgetPayload, validWidgetSnapshot, WidgetJourney, WidgetPassport,
  WidgetSnapshot, widgetPayload } from '../main/ets/business/WidgetSnapshot';
import { sessionClearMode } from '../main/ets/features/AppSessionViewModel';
import { DateDraft } from '../main/ets/features/milestones/DateDraft';
import { MilestoneBookViewModel } from '../main/ets/features/milestones/MilestoneBookViewModel';
import { MilestoneStore } from '../main/ets/platform/storage/MilestoneStore';

const FIRST = 'A'.repeat(43) + '=';
const SECOND = 'B'.repeat(43) + '=';
const LOCAL = 'local_' + 'a'.repeat(32);
const MIDNIGHT = Date.parse('2025-12-22T16:00:00Z');

function dateEntry(local: boolean = true): BookEntry {
  const look = new DateLook();
  look.showWeekday = true;
  look.rules = new DayRules('anniversary');
  look.rules.includeStart = false;
  look.rules.today = '相见的日子';
  return { id: local ? LOCAL : 'first001first00', label: local ? '一起去看海' : '出发', date: '2025-12-23',
    type: 'anniversary', look };
}

// Previewer has a stubbed TextEncoder and no readTextSync. Keep the journal, validation,
// owner paths and ViewModel intact, replacing only the final text I/O in this test.
class PreviewDateStore extends MilestoneStore {
  readonly discarded: string[] = [];
  discard(_owner: string, key: string): void { this.discarded.push(key); }
  private readonly files = new Map<string, string>();
  protected read(path: string, _limit: number): string | undefined { return this.files.get(path); }
  protected write(path: string, text: string): void { this.files.set(path, text); }
}

// The host-side FileUri preview stub returns an empty string for all sandbox paths.
class CoverTestStore extends PreviewDateStore {
  image(_owner: string, frame: DateFrame, _editing: boolean, _shared: boolean): string {
    return photoVariant(frame);
  }
}

class FrameTestStore extends PreviewDateStore {
  readonly rendered: string[] = [];
  readonly removed: string[] = [];
  failAt: number = -1;
  onRender: () => void = () => {};
  async renderFrame(_owner: string, frame: DateFrame, _width: number, _current: () => boolean): Promise<void> {
    this.rendered.push(photoVariant(frame));
    this.onRender();
    if (this.rendered.length === this.failAt) { throw new Error('Interrupted write'); }
  }
  discardFrame(_owner: string, frame: DateFrame): void { this.removed.push(photoVariant(frame)); }
}

export default function milestoneBookTests(): void {
  describe('MilestoneBook', () => {
    it('returnsToTheSameRowOnlyForInAppOpens', 0, async () => {
      const root = fileIo.mkdtempSync('/tmp/starward-day-open-XXXXXX');
      const store = new PreviewDateStore(root);
      const vm = new MilestoneBookViewModel();
      const cloud = dateEntry(false);
      try {
        store.save(FIRST, makeBook([cloud, dateEntry()]));
        vm.attach(store, { add: async () => false, cancel: () => {},
          selection: (owner: string, form: string) => owner === FIRST && form === '10' ? LOCAL : '' });
        vm.bind(FIRST, () => {});
        vm.openRow('missing');
        expect(vm.selectedId).assertEqual('');
        vm.openRow(LOCAL);
        vm.openRow(cloud.id);
        expect(vm.selectedId).assertEqual(LOCAL);
        expect(vm.fromList).assertTrue();
        vm.edit(vm.selected());
        vm.draft?.beginFraming('single');
        expect(vm.back()).assertTrue();
        expect(vm.draft?.framing).assertEqual('');
        expect(await vm.save()).assertTrue();
        expect(vm.fromList).assertTrue();
        expect(vm.back()).assertTrue();
        expect(vm.back()).assertFalse();
        vm.openRow(cloud.id);
        vm.sync(makeBook([]));
        expect(vm.selectedId).assertEqual('');
        expect(vm.fromList).assertFalse();
        vm.openRow(LOCAL);
        vm.open('10');
        expect(vm.selectedId).assertEqual(LOCAL);
        expect(vm.fromList).assertFalse();
        const firstOpen = vm.openRevision;
        vm.open('10');
        expect(vm.openRevision).assertEqual(firstOpen + 1);
        const latest: BookEntry[] = [];
        for (let index = 0; index < 12; index++) {
          const event = dateEntry(false);
          event.id = index.toString().padStart(15, '0');
          latest.push(event);
        }
        vm.sync(makeBook(latest));
        expect(vm.back()).assertTrue();
        expect(vm.listStart).assertEqual(11);
        expect(vm.back()).assertFalse();
        vm.open('11');
        expect(vm.selectedId).assertEqual('');
        expect(vm.listStart).assertEqual(0);
        vm.openRow(LOCAL);
        vm.bind(SECOND, () => {});
        vm.open('10');
        expect(vm.selectedId).assertEqual('');
        expect(vm.fromList).assertFalse();
      } finally { vm.reset(); fileIo.rmdirSync(root); }
    });

    it('neverUsesAnIndependentListPhotoForAFullScreenPlaceholder', 0, () => {
      const root = fileIo.mkdtempSync('/tmp/starward-day-cover-XXXXXX');
      const store = new CoverTestStore(root);
      const vm = new MilestoneBookViewModel();
      const item = dateEntry();
      const look = new DateLook();
      look.photo = 'day2_' + 'a'.repeat(32);
      item.look = look;
      try {
        vm.attach(store, { add: async () => false, cancel: () => {}, selection: () => '' });
        vm.bind(FIRST, () => {});
        expect(vm.cover(item)).assertEqual(vm.image(item, 'list'));
        expect(vm.cover(item) !== vm.image(item, 'full')).assertTrue();
        const full = new DateFrame('full', look);
        full.photo = 'day2_' + 'b'.repeat(32);
        look.frames = [full];
        expect(vm.cover(item)).assertEqual('');
        full.photo = '';
        expect(vm.cover(item)).assertEqual('');
        look.frames = [];
        vm.reset();
        expect(vm.cover(item)).assertEqual('');
      } finally { vm.reset(); fileIo.rmdirSync(root); }
    });

    it('rollsAnnualTargetsOnlyAfterTheArrivalDayInBeijing', 0, () => {
      const arrival = Date.parse('2027-02-05T16:00:00Z');
      const date = '2024-02-10';
      expect(annualLabel(date, 'lunar')).assertEqual('每年农历正月初一');
      expect(annualTarget(date, 'lunar', arrival - 1)).assertEqual('2027-02-06');
      expect(annualTarget(date, 'lunar', arrival + 86399999)).assertEqual('2027-02-06');
      expect(annualTarget(date, 'lunar', arrival + 86400000)).assertEqual('2028-01-26');
      expect(annualTarget('2024-02-29', 'solar', arrival)).assertEqual('2027-02-28');
      expect(annualTarget('2024-02-29', 'solar', arrival + 30 * 86400000)).assertEqual('2028-02-29');
      expect(annualTarget('2024-01-01', 'solar', arrival)).assertEqual('2028-01-01');
      expect(annualLabel('2025-07-25', 'lunar')).assertEqual('每年农历闰六月初一');
      expect(annualTarget('2025-07-25', 'lunar', MIDNIGHT)).assertEqual('2026-07-14');
      expect(annualTarget('2024-02-09', 'lunar', MIDNIGHT)).assertEqual('2026-02-16');
      expect(annualTarget(date, undefined, arrival)).assertEqual(date);
    });

    it('keepsTheSameAnnualRuleAcrossSyncAppearanceAndIndividualForms', 0, () => {
      const body = '{"player":"p","v":1,"defaultId":"first001first00","items":[' +
        '{"id":"first001first00","label":"春节","type":"countdown","repeat":"lunar","date":"2024-02-10"}]}';
      const cloud = decodeMilestones(body, 'p');
      const previous = dateEntry(false);
      const draft = new DateDraft(dateEntry());
      draft.setType('countdown', 'solar');
      draft.date = '2024-01-01';
      const book = syncBook([previous, draft.preview()], cloud);
      expect(validCalendar(book)).assertTrue();
      expect(book.items[0].repeat).assertEqual('lunar');
      expect(book.items[1].repeat).assertEqual('solar');
      expect(new DateDraft(book.items[1] as BookEntry).repeat).assertEqual('solar');
      const view = widgetMilestone(book, '', MIDNIGHT, 'wide');
      expect(validWidgetMilestone(view)).assertTrue();
      expect(view.look?.showWeekday).assertTrue();
      expect(view.repeat).assertEqual('lunar');
      expect(view.date).assertEqual('2024-02-10');
      expect(widgetMilestone(book, LOCAL, MIDNIGHT).repeat).assertEqual('solar');
      draft.setType('anniversary');
      expect(draft.preview().repeat === undefined).assertTrue();
      view.type = 'anniversary';
      expect(validWidgetMilestone(view)).assertFalse();
      for (const invalid of [body.replace('lunar', 'monthly'), body.replace('countdown', 'anniversary'),
        body.replace('2024-02-10', '1899-12-31')]) {
        let failed = false;
        try { decodeMilestones(invalid, 'p'); } catch { failed = true; }
        expect(failed).assertTrue();
      }
    });

    it('countsAnnualWatchDaysOfflineAndDowngradesForOldReceivers', 0, () => {
      const draft = new DateDraft(dateEntry());
      draft.setType('countdown', 'lunar');
      draft.date = '2024-02-10';
      draft.setRule((rules: DayRules) => { rules.today = '新年快乐'; rules.includeStart = true; });
      const item = draft.preview();
      const arrival = Date.parse('2027-02-05T16:00:00Z');
      expect(dayNumber(item, arrival - 1)).assertEqual(-2);
      expect(dayNumber(item, arrival)).assertEqual(0);
      const profile = new WearSyncProfile();
      applyWatchDate(profile, { pinned: true, current: true, entry: item }, new WearCompanionConfig(), '');
      const packet = WearP2pPacket.profile('one', profile);
      const decoded = decodeWearPacket(JSON.stringify(packet), 'phone') as Object as WearSyncProfile;
      expect(decoded.repeat).assertEqual('lunar');
      const state = new WearAwakeningStateMachine('one');
      expect(wearDisplay(decoded, state, arrival, false, 0, new WearFinale()).primary).assertEqual('新年快乐');
      expect(wearDisplay(decoded, state, arrival + 86400000, false, 0, new WearFinale()).primary)
        .assertEqual(Math.abs(dayNumber(item, arrival + 86400000)).toString());
      const old = WearP2pPacket.profile('one', profile, true, true, true, false);
      expect(old.repeat === undefined).assertTrue();
      expect(old.milestoneDate).assertEqual(annualTarget(item.date, 'lunar', Date.now()));
      expect(WearP2pPacket.profile('one', profile, false, false, false, false).milestoneDate).assertEqual('');
      expect(decodeWearPacket(JSON.stringify(packet).replace('lunar', 'monthly'), 'phone') === null).assertTrue();
    });

    it('keepsShadowsIndependentOfInkLayoutAndBackground', 0, () => {
      const draft = new DateDraft(dateEntry());
      expect(validLook(draft.look)).assertTrue();
      expect(dateShadowTint(draft.look)).assertEqual('#73091528');
      draft.color('#D17D00');
      expect(dateShadowTint(draft.look)).assertEqual('#73091528');
      draft.change((look: DateLook) => {
        look.shade = 14;
        look.shadeColor = '#221144';
        look.blur = 26;
        look.shadowColor = '#BC127F';
        look.shadowStrength = 50;
      });
      const previous = draft.preview();
      draft.layout(true);
      draft.color('#FFFFFF');
      expect(dateShadowTint(draft.look)).assertEqual('#80BC127F');
      draft.change((look: DateLook) => { look.shadowStrength = 0; });
      expect(dateShadowTint(draft.look)).assertEqual('#00BC127F');
      expect(draft.look.shade).assertEqual(14);
      expect(draft.look.shadeColor).assertEqual('#221144');
      expect(draft.look.blur).assertEqual(26);
      expect(previous.look?.shadowStrength).assertEqual(50);
      for (const format of DATE_FORMATS) {
        const host = formLook(draft.look, format);
        expect(validLook(host)).assertTrue();
        expect(host.shadowStrength).assertEqual(0);
        expect(host.shadowColor).assertEqual('#BC127F');
      }
      draft.change((look: DateLook) => { look.shadowStrength = 100; });
      expect(dateShadowTint(draft.look)).assertEqual('#ffBC127F');
      const snapshot = new WidgetSnapshot(FIRST, false, new WidgetJourney(), new WidgetPassport(), null,
        makeBook([draft.preview()]));
      const wire = JSON.stringify(widgetPayload('milestone', true, snapshot, MIDNIGHT));
      const restored: DateLook = readWidgetPayload(wire, 'milestone').milestone?.look ?? new DateLook();
      expect(restored.shadowStrength).assertEqual(100);
      expect(restored.shadowColor).assertEqual('#BC127F');
      const profile = new WearSyncProfile();
      applyWatchDate(profile, { pinned: true, current: true, entry: draft.preview() }, new WearCompanionConfig(), '');
      expect(JSON.stringify(WearP2pPacket.profile('test', profile)).includes('shadow')).assertFalse();
    });

    it('rejectsInvalidShadowParametersWithoutChangingTheLegacyShape', 0, () => {
      const look = new DateLook();
      expect(Object.keys(look).length).assertEqual(8);
      expect(validLook(look)).assertTrue();
      for (const color of ['#FFF', '#AA445566', '000000', '', '#00000X']) {
        look.shadowColor = color;
        expect(validLook(look)).assertFalse();
      }
      look.shadowColor = '#123abc';
      expect(validLook(look)).assertTrue();
      for (const value of [-1, 1.5, 101, Number.NaN]) {
        look.shadowStrength = value;
        expect(validLook(look)).assertFalse();
      }
    });

    it('persistsDisabledShadowsAndDiscardsTemporaryChangesWithoutRenderingNewPhotos', 0, async () => {
      const root = fileIo.mkdtempSync('/tmp/starward-day-shadow-XXXXXX');
      const store = new FrameTestStore(root);
      const vm = new MilestoneBookViewModel();
      try {
        const draft = new DateDraft(dateEntry(false));
        draft.change((look: DateLook) => { look.photo = 'day2_' + 'b'.repeat(32); });
        store.save(FIRST, makeBook([draft.preview()]));
        vm.attach(store, { add: async () => false, selection: () => '', cancel: () => {} });
        vm.bind(FIRST, () => {});
        vm.edit(vm.items[0]);
        vm.draft?.change((look: DateLook) => { look.shadowColor = '#465789'; look.shadowStrength = 0; });
        expect(await vm.save()).assertTrue();
        expect(store.rendered.length).assertEqual(0);
        vm.bind(SECOND, () => {});
        expect(vm.items.length).assertEqual(0);
        vm.bind(FIRST, () => {});
        vm.edit(vm.items[0]);
        expect(vm.draft?.look.shadowColor).assertEqual('#465789');
        expect(vm.draft?.look.shadowStrength).assertEqual(0);
        vm.resetLook();
        expect(dateShadowTint(vm.draft?.look ?? new DateLook())).assertEqual('#73091528');
        vm.cancelEdit();
        expect(vm.items[0].look?.shadowStrength).assertEqual(0);
      } finally { vm.reset(); fileIo.rmdirSync(root); }
    });

    it('isolatesTintAndBlurFromInkAndPreparedPhotoKeys', 0, () => {
      const draft = new DateDraft(dateEntry());
      draft.change((look: DateLook) => {
        look.photo = 'day2_' + 'b'.repeat(32);
        look.shade = 14;
        look.blur = 0;
        look.shadeColor = '#040C21';
      });
      const original = photoVariant(new DateFrame('wide', draft.look));
      draft.color('#D17D00');
      expect(draft.look.shade).assertEqual(14);
      expect(draft.look.shadeColor).assertEqual('#040C21');
      draft.beginFraming('single');
      draft.target = 'wide';
      draft.updateFrame((frame: DateFrame) => { frame.blur = 51; frame.shadeColor = '#980054'; });
      draft.endFraming(true);
      expect(photoVariant(new DateFrame('wide', draft.look))).assertEqual(original);
      const host = formLook(draft.look, 'wide');
      expect(validLook(host)).assertTrue();
      expect(host.blur).assertEqual(51);
      expect(host.shadeColor).assertEqual('#980054');
      expect(host.color).assertEqual('#D17D00');
      expect(formLook(draft.look, 'square').blur).assertEqual(0);
      draft.beginFraming('shared');
      draft.updateFrame((frame: DateFrame) => { frame.blur = 64; frame.shade = 0; });
      expect(draft.look.blur).assertEqual(64);
      draft.endFraming(false);
      expect(draft.look.blur).assertEqual(0);
      host.blur = 101;
      expect(validLook(host)).assertFalse();
      host.blur = 0;
      host.shadeColor = '#FF000000';
      expect(validLook(host)).assertFalse();
    });

    it('preservesEnoughPixelsForPortraitPhotosOnWideHighDensityCards', 0, () => {
      const original = new PhotoSize(3410, 6060);
      expect(original.width).assertLarger(2500);
      expect(original.width * original.height <= 12 * 1024 * 1024).assertTrue();
      const look = new DateLook();
      look.photo = 'day2_' + 'c'.repeat(32);
      const outputs = preparedFrames(look);
      expect(outputs.length).assertEqual(4);
      const listFrame = new DateFrame('list', look);
      expect(photoVariant(listFrame)).assertEqual(photoVariant(new DateFrame('wide', look)));
      listFrame.y = 82;
      look.frames = [listFrame];
      expect(preparedFrames(look).length).assertEqual(5);
      const list = new PhotoRegion(original.width, original.height, listFrame, 1260);
      expect(list.output.width).assertEqual(1260);
      expect(list.output.height).assertLarger(455);
      expect(list.output.width * list.output.height <= 2 * 1024 * 1024).assertTrue();
      expect(list.height < original.height / 2).assertTrue();
      for (const frame of outputs) {
        const plan = new PhotoRegion(original.width, original.height, frame, 1260);
        expect(plan.output.width >= (frame.slot === 'square' ? 553 : 1144)).assertTrue();
        expect(plan.output.width * plan.output.height <= 5 * 1024 * 1024).assertTrue();
        expect(plan.output.width <= plan.width && plan.output.height <= plan.height).assertTrue();
      }
      const small = new PhotoSize(150, 206);
      expect(small.width).assertEqual(150);
      expect(small.height).assertEqual(206);
      const panorama = new PhotoSize(24000, 1000);
      expect(panorama.width).assertEqual(6144);
    });

    it('keepsTheSameVisibleAnchorWhenCroppingBeforeDownsampling', 0, () => {
      const look = new DateLook();
      look.photo = 'day2_' + '9'.repeat(32);
      const frame = new DateFrame('wide', look);
      frame.zoom = 230;
      frame.x = 18.5;
      frame.y = 89.9;
      for (const width of [600, 2600, 4800]) {
        const height = 1050;
        const region = new PhotoRegion(width, height, frame, 1260);
        const raw = new DateCropGeometry(344, 158, width / height, frame);
        const saved = new DateCrop(frame);
        saved.zoom = 100;
        const shown = new DateCropGeometry(344, 158, region.width / region.height, saved);
        const left = (width - width / raw.scaleX) * frame.x / 100;
        const top = (height - height / raw.scaleY) * frame.y / 100;
        expect(Math.abs(region.x + (region.width - region.width / shown.scaleX) * frame.x / 100 - left) < 2).assertTrue();
        expect(Math.abs(region.y + (region.height - region.height / shown.scaleY) * frame.y / 100 - top) < 2).assertTrue();
        expect(Math.abs(width / raw.scaleX - region.width / shown.scaleX) < 2).assertTrue();
        expect(Math.abs(height / raw.scaleY - region.height / shown.scaleY) < 2).assertTrue();
      }
      const signature = photoVariant(frame);
      frame.x = 42;
      expect(photoVariant(frame) !== signature).assertTrue();
      frame.fit = true;
      const fit = new PhotoRegion(3410, 6060, frame, 1260);
      expect(fit.width).assertEqual(3410);
      expect(fit.height).assertEqual(6060);
      expect(fit.x + fit.y).assertEqual(0);
      const fitKey = photoVariant(frame);
      frame.x = 15;
      expect(photoVariant(frame)).assertEqual(fitKey);
      frame.photo = 'day_' + 'c'.repeat(32);
      expect(photoVariant(frame)).assertEqual(frame.photo);
    });

    it('rendersOnlyChangedViewsAndRollsBackInterruptedPhotoSaves', 0, async () => {
      const root = fileIo.mkdtempSync('/tmp/starward-date-render-XXXXXX');
      const store = new FrameTestStore(root);
      const vm = new MilestoneBookViewModel();
      try {
        const item = dateEntry();
        store.save(FIRST, makeBook([item]));
        vm.attach(store, { add: async () => false, selection: () => '', cancel: () => {} });
        vm.bind(FIRST, () => {});
        vm.edit(vm.items[0]);
        const master = 'day2_' + 'a'.repeat(32);
        vm.draft?.change((look: DateLook) => { look.photo = master; });
        store.failAt = 2;
        expect(await vm.save(1260)).assertFalse();
        expect(store.removed.length).assertEqual(2);
        expect(vm.items[0].look?.photo).assertEqual('');
        expect(vm.draft?.preparing).assertFalse();
        expect(await vm.save(1260)).assertTrue();
        expect(store.rendered.length).assertEqual(6);
        vm.edit(vm.items[0]);
        vm.draft?.change((look: DateLook) => { look.color = '#FFDDEE'; });
        expect(await vm.save(1260)).assertTrue();
        expect(store.rendered.length).assertEqual(6);
        vm.edit(vm.items[0]);
        vm.draft?.updateFrame((frame: DateFrame) => { frame.zoom = 190; });
        expect(await vm.save(1260)).assertTrue();
        expect(store.rendered.length).assertEqual(7);
        expect(store.removed.length).assertEqual(2);
        expect(store.discarded.length).assertEqual(0);
        vm.edit(vm.items[0]);
        vm.draft?.updateFrame((frame: DateFrame) => { frame.zoom = 200; });
        store.onRender = () => { vm.bind(SECOND, () => {}); };
        expect(await vm.save(1260)).assertFalse();
        expect(vm.items.length).assertEqual(0);
        expect(store.removed.length).assertEqual(3);
        vm.bind(FIRST, () => {});
        expect(vm.items[0].look?.frames?.[0].zoom).assertEqual(190);
        vm.selectedId = LOCAL;
        vm.remove(LOCAL);
        expect(store.discarded.join()).assertEqual(master);
        expect(store.removed.length).assertEqual(8);
      } finally { vm.reset(); fileIo.rmdirSync(root); }
    });

    it('countsInclusiveAndExclusiveDaysInChinaWithAnUnshiftedWeekday', 0, () => {
      expect(formattedDay('2025-12-23', true)).assertEqual('2025.12.23 星期二');
      expect(formattedDay('2024-02-29', true, true)).assertEqual('2024.02.29 周四');
      expect(formattedDay('2025-12-23')).assertEqual('2025.12.23');
      expect(milestoneDays('2025-12-23', MIDNIGHT, 'anniversary', true)).assertEqual(1);
      expect(milestoneDays('2025-12-23', MIDNIGHT, 'anniversary', false)).assertEqual(0);
      expect(milestoneDays('2025-12-23', MIDNIGHT + 86400000, 'anniversary', false)).assertEqual(1);
      expect(milestoneDays('2025-12-23', MIDNIGHT - 1, 'countdown', true)).assertEqual(-2);
      expect(milestoneDays('2025-12-23', MIDNIGHT, 'countdown', true)).assertEqual(0);
      expect(milestoneDays('2025-12-23', MIDNIGHT + 86400000, 'countdown', true)).assertEqual(1);
    });

    it('keepsLocalEntriesOnReplacementAndOnlyReusesTheLookOfTheSameCloudId', 0, () => {
      const previous = [dateEntry(false), dateEntry()];
      const incoming = makeBook([{ id: 'first001first00', type: 'countdown', date: '2026-02-14', label: '见面' }]);
      const merged = syncBook(previous, incoming);
      expect(validCalendar(merged)).assertTrue();
      expect(merged.items[0].label).assertEqual('见面');
      expect((merged.items[0] as BookEntry).look?.showWeekday).assertTrue();
      expect(merged.items[1].id).assertEqual(LOCAL);
      expect(syncBook(previous, new MilestoneCalendar()).defaultId).assertEqual(LOCAL);
      expect(validCalendar(makeBook([previous[1], previous[1]]))).assertFalse();
    });

    it('rejectsFilePathsControlCharactersAndExtraFieldsInThePresentation', 0, () => {
      const look = new DateLook();
      expect(validLook(look)).assertTrue();
      look.photo = '../another-photo';
      expect(validLook(look)).assertFalse();
      look.photo = 'day_' + 'c'.repeat(32);
      look.rules = new DayRules();
      look.rules.today = 'abc\nxyz';
      expect(validLook(look)).assertFalse();
      look.rules.today = '';
      expect(validLook(look)).assertTrue();
      expect(validLook(JSON.parse(JSON.stringify(look).replace('"shade"', '"extra":1,"shade"')) as DateLook)).assertFalse();
    });

    it('preservesEachLayoutPositionAndPrefixChoiceWithCustomText', 0, () => {
      const draft = new DateDraft(dateEntry());
      draft.setRule((rules: DayRules) => { rules.after = '已相伴'; });
      expect(draft.text().position).assertEqual(4);
      draft.layout(true);
      expect(draft.text().position).assertEqual(3);
      expect(draft.text().showPrefix).assertFalse();
      draft.changeText((text: DateText) => { text.position = 8; });
      const saved = draft.preview();
      draft.layout(false);
      expect(draft.text().position).assertEqual(4);
      expect(draft.text().showPrefix).assertTrue();
      expect(milestonePrefix(365, 'anniversary', draft.rules())).assertEqual('已相伴');
      draft.changeText((text: DateText) => { text.showPrefix = false; });
      draft.layout(true);
      expect(draft.text().position).assertEqual(8);
      expect(formattedDay('2025-07-30', true, true, true)).assertEqual('2025-07-30 周三');
      const snapshot = new WidgetSnapshot(FIRST, false, new WidgetJourney(), new WidgetPassport(), null, makeBook([saved]));
      const wire = JSON.stringify(widgetPayload('milestone', true, snapshot, MIDNIGHT));
      const look: DateLook = readWidgetPayload(wire, 'milestone').milestone?.look ?? new DateLook();
      expect(dateText(look).showPrefix).assertFalse();
      expect(dateText(look).position).assertEqual(8);
      expect(look.rules?.after).assertEqual('已相伴');
      if (look.photoLayout) { look.photoLayout.position = 9; }
      expect(validLook(look)).assertFalse();
    });

    it('clampsCoverAndFitInBothOrientationsAndPinsThePinchFocalPoint', 0, () => {
      const setting = new DateCrop();
      const portrait = new DateCropGeometry(300, 150, 0.5, setting);
      expect(portrait.scaleX).assertEqual(1);
      expect(portrait.scaleY).assertEqual(4);
      expect(portrait.transform(1, 0, 0, 200, -450).y).assertEqual(100);
      expect(portrait.transform(1, 0, 0, 100, 480).x).assertEqual(50);
      expect(portrait.transform(1, 0, 0, 100, 480).y).assertEqual(0);
      const landscape = new DateCropGeometry(150, 300, 2, setting);
      expect(landscape.transform(1, 0, 0, -45, 0).x).assertEqual(60);
      const square = new DateCropGeometry(200, 200, 1, setting);
      const pinch = square.transform(2, 60, 120, 60, 120);
      expect(pinch.x).assertEqual(30);
      expect(pinch.y).assertEqual(60);
      expect(pinch.zoom).assertEqual(200);
      expect(square.transform(6, 50, 50, 50, 50).zoom).assertEqual(400);
      expect(square.transform(0.1, 50, 50, 50, 50).zoom).assertEqual(100);
      setting.fit = true;
      const fit = new DateCropGeometry(300, 150, 0.5, setting);
      expect(fit.scaleX).assertEqual(0.25);
      expect(fit.scaleY).assertEqual(1);
      expect(fit.transform(1, 0, 0, 45, 0).x).assertEqual(70);
      expect(fit.transform(1, 0, 0, 600, 0).x).assertEqual(100);
      expect(fit.transform(1, 0, 0, -600, 0).x).assertEqual(0);
    });

    it('cancelsAReplacementWithoutBreakingStagedPhotosAndKeepsSingleFrameCrops', 0, () => {
      const draft = new DateDraft(dateEntry());
      const shared = 'day_' + '1'.repeat(32);
      const replacement = 'day_' + '2'.repeat(32);
      draft.replacePhoto(shared);
      expect(draft.framing).assertEqual('shared');
      const crop = new DateCrop();
      crop.zoom = 148;
      crop.y = 48.246;
      crop.fit = true;
      draft.setCrop(crop);
      draft.endFraming(true);
      draft.beginFraming('single');
      draft.target = 'wide';
      expect(draft.frame().y).assertEqual(48.246);
      draft.setCrop(new DateCrop());
      draft.endFraming(true);
      draft.replacePhoto(replacement);
      expect(draft.frame().photo).assertEqual(replacement);
      expect(draft.frame().zoom).assertEqual(100);
      expect(draft.usedPhotos().includes(shared)).assertTrue();
      draft.endFraming(false);
      expect(draft.look.photo).assertEqual(shared);
      expect(draft.usedPhotos().includes(replacement)).assertFalse();
      expect(new DateFrame('wide', draft.look).fit).assertFalse();
      expect(new DateFrame('square', draft.look).fit).assertTrue();
      expect(validLook(draft.look)).assertTrue();
      const snapshot = new WidgetSnapshot(FIRST, false, new WidgetJourney(), new WidgetPassport(), null, makeBook([draft.preview()]));
      const wire = JSON.stringify(widgetPayload('milestone', false, snapshot, MIDNIGHT, LOCAL, 'square'));
      const look: DateLook | undefined = readWidgetPayload(wire, 'milestone').milestone?.look;
      expect(look?.frames?.[0].fit).assertTrue();
      expect(look?.frames?.[0].y).assertEqual(48.246);
      expect(look?.crop).assertUndefined();
    });

    it('readsExistingCropsAsCoverAndRejectsInvalidModesAndCoordinates', 0, () => {
      const look = new DateLook();
      look.frames = [new DateFrame('list', look)];
      const legacy = JSON.parse(JSON.stringify(look).replace('"fit":false,', '')) as DateLook;
      expect(legacy.frames?.[0].fit).assertUndefined();
      expect(validLook(legacy)).assertTrue();
      expect(new DateFrame('list', legacy).fit).assertFalse();
      look.crop = new DateCrop();
      expect(validLook(JSON.parse(JSON.stringify(look).replace('"fit":false', '"fit":"yes"')) as DateLook)).assertFalse();
      look.crop.x = Number.NaN;
      expect(validLook(look)).assertFalse();
      look.crop.x = 32;
      look.crop.zoom = 401;
      expect(validLook(look)).assertFalse();
    });

    it('keepsSixIndependentCropsAcrossEditsAndRestoresOneAtATime', 0, () => {
      const source = dateEntry();
      const shared = 'day_' + 'a'.repeat(32);
      const other = 'day_' + 'b'.repeat(32);
      const draft = new DateDraft(source);
      draft.change((look: DateLook) => { look.photo = shared; });
      for (let i = 0; i < DATE_FORMATS.length; i++) {
        draft.target = DATE_FORMATS[i];
        expect(draft.hasFrame()).assertFalse();
        draft.updateFrame((frame: DateFrame) => { frame.x = 10 * i; frame.zoom = 110 + i; });
      }
      expect(validLook(draft.look)).assertTrue();
      expect(source.look?.frames).assertUndefined();
      draft.change((look: DateLook) => { look.photo = other; });
      const next = new DateDraft(JSON.parse(JSON.stringify(draft.preview())) as BookEntry);
      expect(datePhotoKeys(next.look).length).assertEqual(2);
      for (let i = 0; i < DATE_FORMATS.length; i++) {
        next.target = DATE_FORMATS[i];
        expect(next.frame().photo).assertEqual(shared);
        expect(next.frame().x).assertEqual(i * 10);
        expect(next.frame().zoom).assertEqual(110 + i);
        next.updateFrame();
        expect(next.frame().photo).assertEqual(other);
        expect(next.frame().zoom).assertEqual(100);
      }
      expect(datePhotoKeys(next.look).length).assertEqual(1);
      expect(draft.look.frames?.length).assertEqual(DATE_FORMATS.length);
    });

    it('projectsOnlyTheRequestedPhotoAndCropToEachForm', 0, () => {
      const draft = new DateDraft(dateEntry());
      draft.change((look: DateLook) => { look.photo = 'day_' + 'a'.repeat(32); });
      draft.target = 'full';
      draft.updateFrame((frame: DateFrame) => { frame.photo = 'day_' + 'b'.repeat(32); });
      draft.target = 'portrait';
      draft.updateFrame((frame: DateFrame) => {
        frame.photo = 'day_' + 'c'.repeat(32);
        frame.y = 90;
        frame.zoom = 240;
      });
      const snapshot = new WidgetSnapshot(FIRST, false, new WidgetJourney(), new WidgetPassport(), null, makeBook([draft.preview()]));
      for (const format of DATE_FORMATS.slice(2)) {
        const wire = JSON.stringify(widgetPayload('milestone', format === 'wide', snapshot, MIDNIGHT, LOCAL, format));
        expect(wire.includes('b'.repeat(32))).assertFalse();
        const look: DateLook | undefined = readWidgetPayload(wire, 'milestone').milestone?.look;
        expect(look?.frames?.length).assertEqual(1);
        expect(look?.frames?.[0].slot).assertEqual(format);
        expect(look?.frames?.[0].zoom).assertEqual(format === 'portrait' ? 240 : 100);
        expect(look?.photo).assertEqual('day_' + (format === 'portrait' ? 'c' : 'a').repeat(32));
        expect(datePhotoKeys(look).length).assertEqual(1);
      }
    });

    it('rejectsMalformedAndDuplicatePhotoFrames', 0, () => {
      const look = new DateLook();
      const frame = new DateFrame('wide', look);
      look.frames = [frame, frame];
      expect(validLook(look)).assertFalse();
      look.frames = [frame];
      expect(validLook(look)).assertTrue();
      frame.y = 101;
      expect(validLook(look)).assertFalse();
      frame.y = 0;
      frame.zoom = 99;
      expect(validLook(look)).assertFalse();
      frame.zoom = 120;
      frame.photo = '../photo';
      expect(validLook(look)).assertFalse();
    });

    it('removesNonDateFieldsWhenExpiredAndRequiresExplicitRetentionOnColdStart', 0, () => {
      const passport = new WidgetPassport();
      passport.name = '私人名称';
      const snapshot = new WidgetSnapshot(FIRST, false, new WidgetJourney(), passport, null, makeBook([dateEntry()]));
      const expired = clearedSnapshot(snapshot, 'expired');
      expect(clearedSnapshot(snapshot, 'restore')).assertNull();
      expect(expired !== null && validWidgetSnapshot(expired)).assertTrue();
      expect(JSON.stringify(expired).includes('私人名称')).assertFalse();
      expect(widgetPayload('passport', false, expired, MIDNIGHT).passport).assertNull();
      expect(widgetPayload('journey', true, expired, MIDNIGHT).journey).assertNull();
      expect(widgetPayload('companion', false, expired, MIDNIGHT).companion).assertNull();
      const wire = JSON.stringify(widgetPayload('milestone', true, clearedSnapshot(expired, 'restore'), MIDNIGHT));
      expect(wire.includes(LOCAL) || wire.includes(FIRST)).assertFalse();
      expect(readWidgetPayload(wire, 'milestone').milestone?.look?.rules?.today).assertEqual('相见的日子');
      expect(clearedSnapshot(expired, 'hide')).assertNull();
      expect(sessionClearMode(new GameFailure('UNAUTHORIZED', '', 401))).assertEqual('expired');
      for (const code of ['ACCOUNT_DISABLED', 'SAVED_SESSION_MISMATCH', 'PASSWORD_CHANGE_REQUIRED']) {
        expect(sessionClearMode(new GameFailure(code, '', 401))).assertEqual('hide');
      }
    });

    it('keepsReferencedPhotosAndOnlyDiscardsCancelledOrUnreferencedEdits', 0, async () => {
      const root = fileIo.mkdtempSync('/tmp/starward-date-files-XXXXXX');
      const store = new PreviewDateStore(root);
      const vm = new MilestoneBookViewModel();
      const original = 'day_' + '1'.repeat(32);
      const changed = 'day_' + '2'.repeat(32);
      const abandoned = 'day_' + '3'.repeat(32);
      try {
        const seed = new DateDraft(dateEntry());
        seed.change((look: DateLook) => { look.photo = original; });
        seed.updateFrame((frame: DateFrame) => { frame.zoom = 162; });
        store.save(FIRST, makeBook([seed.preview()]));
        vm.attach(store, { add: async () => false, selection: () => '', cancel: () => {} });
        vm.bind(FIRST, () => {});
        vm.edit(vm.items[0]);
        vm.draft?.staged.push(changed);
        vm.draft?.change((look: DateLook) => { look.photo = changed; });
        expect(await vm.save()).assertTrue();
        expect(store.discarded.length).assertEqual(0);
        vm.edit(vm.items[0]);
        vm.draft?.staged.push(abandoned);
        vm.draft?.updateFrame((frame: DateFrame) => { frame.photo = abandoned; });
        vm.cancelEdit();
        expect(store.discarded.join()).assertEqual(abandoned);
        expect(vm.items[0].look?.frames?.[0].photo).assertEqual(original);
        vm.edit(vm.items[0]);
        vm.draft?.updateFrame();
        expect(await vm.save()).assertTrue();
        expect(store.discarded[1]).assertEqual(original);
        vm.remove(LOCAL);
        expect(store.discarded[2]).assertEqual(changed);
        expect(store.discarded.length).assertEqual(3);
      } finally { vm.reset(); fileIo.rmdirSync(root); }
    });

    it('pinsEitherSourceWithoutPublishingFormsAndFallsBackOnlyWhenRemoved', 0, () => {
      const root = fileIo.mkdtempSync('/tmp/starward-date-book-XXXXXX');
      const store = new PreviewDateStore(root);
      const vm = new MilestoneBookViewModel();
      try {
        const first = dateEntry(false);
        const second = dateEntry(false);
        second.id = 'c'.repeat(15);
        second.label = '再次启程';
        const local = dateEntry();
        let changed = 0;
        let sent = 0;
        vm.attach(store, { add: async () => false, selection: () => '', cancel: () => {} });
        store.load(FIRST);
        store.save(FIRST, makeBook([first, second, local]));
        vm.bind(FIRST, () => { changed++; });
        vm.watchChanged = () => { sent++; };
        expect(vm.watchTarget).assertEqual(first.id);
        expect(vm.selectWatch(second.id)).assertEqual('');
        expect(vm.selectWatch('missing').length > 0).assertTrue();
        expect(vm.selectWatch(second.id)).assertEqual('');
        expect(sent).assertEqual(1);
        expect(changed).assertEqual(0);
        expect(store.load(FIRST)?.watchId).assertEqual(second.id);
        vm.bind(FIRST, () => {});
        expect(vm.watchChoice().pinned).assertTrue();
        second.label = '新名字';
        vm.sync(makeBook([second, first]));
        expect(vm.watchEntry()?.label).assertEqual('新名字');
        vm.sync(makeBook([first, second]));
        expect(vm.watchTarget).assertEqual(second.id);
        vm.sync(makeBook([first]));
        expect(vm.watchId).assertEqual('');
        expect(vm.watchTarget).assertEqual(first.id);
        expect(store.load(FIRST)?.watchId).assertEqual('');
        vm.selectWatch(LOCAL);
        vm.sync(makeBook([]));
        expect(vm.watchTarget).assertEqual(LOCAL);
        vm.selectWatch('');
        expect(vm.watchTarget).assertEqual('');
        expect(vm.watchEntry()).assertUndefined();
      } finally { vm.reset(); fileIo.rmdirSync(root); }
    });

    it('limitsIconsToLocalDatesAndCommitsTheCloudSwitchOnlyOnSave', 0, async () => {
      const root = fileIo.mkdtempSync('/tmp/starward-date-book-XXXXXX');
      const store = new PreviewDateStore(root);
      const vm = new MilestoneBookViewModel();
      try {
        const local = dateEntry();
        const cloud = dateEntry(false);
        const calendar = makeBook([cloud, local]);
        local.look!.watchIcon = 'bad-icon';
        expect(validCalendar(calendar)).assertFalse();
        local.look!.watchIcon = 'bloom';
        cloud.look!.watchIcon = 'bloom';
        expect(validCalendar(calendar)).assertFalse();
        cloud.look = new DateLook();
        expect(validCalendar(calendar)).assertTrue();
        vm.attach(store, { add: async () => false, selection: () => '', cancel: () => {} });
        store.load(FIRST);
        store.save(FIRST, calendar, LOCAL);
        vm.bind(FIRST, () => {});
        vm.edit(vm.items[0]);
        vm.draft!.onWatch = true;
        vm.cancelEdit();
        expect(vm.watchId).assertEqual(LOCAL);
        vm.edit(vm.items[0]);
        vm.draft!.onWatch = true;
        expect(await vm.save()).assertTrue();
        expect(vm.watchId).assertEqual(cloud.id);
        vm.edit(vm.items[1]);
        expect(vm.draft?.look.watchIcon).assertEqual('bloom');
        vm.draft!.change((look: DateLook) => { look.watchIcon = ''; });
        expect(await vm.save()).assertTrue();
        expect(vm.watchId).assertEqual(cloud.id);
        expect((store.load(FIRST)?.calendar.items[1] as BookEntry).look?.watchIcon).assertEqual('');
        vm.edit(vm.items[0]);
        vm.draft!.onWatch = false;
        expect(await vm.save()).assertTrue();
        expect(vm.watchId).assertEqual('');
      } finally { vm.reset(); fileIo.rmdirSync(root); }
    });

    it('restoresAppearanceAndLocalWatchChoiceOnlyUnderTheSameOwner', 0, async () => {
      const root = fileIo.mkdtempSync('/tmp/starward-date-book-XXXXXX');
      const store = new PreviewDateStore(root);
      const vm = new MilestoneBookViewModel();
      try {
        expect(store.load(FIRST)).assertUndefined();
        vm.attach(store, { add: async () => false, selection: () => '', cancel: () => {} });
        vm.bind(FIRST, () => {});
        expect(vm.storageError).assertEqual('');
        store.save(FIRST, makeBook([dateEntry(false), dateEntry()]), LOCAL);
        expect(store.load(FIRST)?.calendar.items.length).assertEqual(2);
        expect(store.load(FIRST)?.watchId).assertEqual(LOCAL);
        vm.bind(FIRST, () => {});
        expect(vm.watchEntry()?.id).assertEqual(LOCAL);
        vm.edit(vm.items[1]);
        if (vm.draft) { vm.draft.label = '取消'; }
        vm.cancelEdit();
        expect(vm.items[1].label).assertEqual('一起去看海');
        vm.bind(SECOND, () => {});
        expect(vm.items.length).assertEqual(0);
        expect(vm.watchEntry()).assertUndefined();
        vm.bind(FIRST, () => {});
        expect(vm.items[1].look?.rules?.today).assertEqual('相见的日子');
        vm.edit(vm.items[0]);
        if (vm.draft) { vm.draft.label = '不得写入'; vm.draft.color('#AAEEDD'); }
        expect(await vm.save()).assertTrue();
        expect(vm.items[0].label).assertEqual('出发');
        expect(vm.items[0].look?.color).assertEqual('#AAEEDD');
        vm.selectedId = LOCAL;
        vm.remove(LOCAL);
        expect(vm.watchEntry()?.id).assertEqual('first001first00');
        expect(store.load(FIRST)?.watchId).assertEqual('');
        expect(store.load(FIRST)?.calendar.items.length).assertEqual(1);
      } finally { vm.reset(); fileIo.rmdirSync(root); }
    });

    it('usesTheSameRulesOnWatchAndRefusesIncompatibleLegacyCounting', 0, () => {
      const profile = new WearSyncProfile();
      profile.milestoneDate = '2025-12-23';
      const rules = new DayRules();
      rules.today = '今天出发';
      rules.includeStart = false;
      rules.after = '已同行';
      rules.unit = '个日夜';
      profile.dayRules = rules;
      expect(WearP2pPacket.profile('a', profile, true, true, false).milestoneDate).assertEqual('');
      const wire = encodeWearPacket(WearP2pPacket.profile('a', profile), 'phone') ?? '';
      const packet = decodeWearPacket(wire, 'phone');
      expect(packet?.dayRules?.includeStart).assertFalse();
      expect(decodeWearPacket(wire.replace('今天出发', 'x'.repeat(17)), 'phone')).assertNull();
      const render = (now: number) => wearDisplay(packet as Object as WearSyncProfile,
        new WearAwakeningStateMachine('a'), now, false, 0, new WearFinale());
      expect(render(MIDNIGHT).primary).assertEqual('今天出发');
      expect(render(MIDNIGHT).arrival).assertTrue();
      expect(render(MIDNIGHT + 86400000).primary).assertEqual('1');
      expect(render(MIDNIGHT + 86400000).dayPrefix).assertEqual(milestonePrefix(1, 'anniversary', rules));
      expect(render(MIDNIGHT + 86400000).dayUnit).assertEqual('个日夜');
      rules.hidePrefix = true;
      const compact = decodeWearPacket(encodeWearPacket(WearP2pPacket.profile('a', profile), 'phone') ?? '', 'phone');
      expect(compact?.dayRules?.hidePrefix).assertTrue();
      const display = wearDisplay(compact as Object as WearSyncProfile, new WearAwakeningStateMachine('a'),
        MIDNIGHT + 86400000, false, 0, new WearFinale());
      expect(display.dayPrefix).assertEqual('');
      expect(display.dayUnit).assertEqual('个日夜');
    });
  });
}
