import { MilestoneCalendar } from 'wear_common';
import { describe, expect, it } from '@ohos/hypium';
import { fileIo } from '@kit.CoreFileKit';
import { AssignmentDetail, AvatarImage, AvatarUpload, GameFailure, Player } from '../main/ets/business/Models';
import { ProgressWatchDetail, ProgressWatchList } from '../main/ets/business/ProgressWatch';
import { WidgetSnapshot, widgetPayload } from '../main/ets/business/WidgetSnapshot';
import { MockGameRepository } from '../main/ets/data/MockGameRepository';
import { AppSessionViewModel } from '../main/ets/features/AppSessionViewModel';
import { WidgetSync } from '../main/ets/features/WidgetSync';
import { WidgetRoute } from '../main/ets/platform/routing/LaunchRoutes';
import { WidgetForms } from '../main/ets/platform/widget/WidgetForms';
import { WidgetStore } from '../main/ets/platform/widget/WidgetStore';

function player(id: string, mustChangePassword: boolean = false): Player {
  const value: Player = new Player();
  value.id = id;
  value.displayName = id;
  value.mustChangePassword = mustChangePassword;
  return value;
}

function grant(lifetimeMs: number = 600000): ProgressWatchDetail {
  const detail: ProgressWatchDetail = new ProgressWatchDetail();
  detail.watch.id = 'progresswatch01';
  detail.watch.title = '关于初见的故事';
  detail.watch.playerName = '轻舟';
  detail.watch.expiresAt = new Date(Date.now() + lifetimeMs).toISOString();
  detail.watch.subscribed = true;
  detail.total = 7;
  detail.currentPosition = 4;
  return detail;
}

function photo(marker: number): AvatarImage {
  const value: AvatarImage = new AvatarImage();
  value.data = new Uint8Array([255, 216, 255, marker]).buffer as ArrayBuffer;
  value.mimeType = 'image/jpeg';
  return value;
}

class WidgetRepository extends MockGameRepository {
  current: Player = player('first');
  dates = new MilestoneCalendar();
  holdDates = false;
  calendarReads: number = 0;
  dateFailure: GameFailure | null = null;
  resolveDates: ((dates: MilestoneCalendar) => void) | null = null;

  async milestones(): Promise<MilestoneCalendar> {
    this.calendarReads++;
    if (this.dateFailure) { throw this.dateFailure; }
    if (this.holdDates) {
      return new Promise<MilestoneCalendar>((resolve: (dates: MilestoneCalendar) => void) => { this.resolveDates = resolve; });
    }
    return this.dates;
  }
  detail: ProgressWatchDetail = grant();
  lookups: number = 0;
  assignmentFailure: GameFailure | null = null;
  playerFailure: GameFailure | null = null;
  list: ProgressWatchList = new ProgressWatchList();
  resolveWatch: ((detail: ProgressWatchDetail) => void) | null = null;
  holdWatch: boolean = false;
  baseAvatar: AvatarImage | null = null;
  pendingAvatar: ((image: AvatarImage) => void) | null = null;
  holdAvatar: boolean = false;

  async login(_account: string, _password: string): Promise<Player> { return this.current; }

  async me(): Promise<Player> {
    if (this.playerFailure !== null) { throw this.playerFailure; }
    return this.current;
  }

  async assignments(): Promise<AssignmentDetail[]> { return []; }

  async avatar(_forceRefresh: boolean = false): Promise<AvatarImage | null> {
    if (this.holdAvatar) {
      return new Promise<AvatarImage>((resolve: (image: AvatarImage) => void) => { this.pendingAvatar = resolve; });
    }
    return this.baseAvatar;
  }

  async updateProfile(_displayName: string, upload: AvatarUpload | null = null): Promise<Player> {
    if (upload !== null) {
      const image: AvatarImage = new AvatarImage();
      image.data = upload.data;
      image.mimeType = upload.mimeType;
      this.baseAvatar = image;
    }
    return this.current;
  }

  async assignment(id: string): Promise<AssignmentDetail> {
    this.lookups++;
    if (this.assignmentFailure !== null) { throw this.assignmentFailure; }
    const detail: AssignmentDetail = new AssignmentDetail();
    detail.id = id;
    detail.player = this.current.id;
    return detail;
  }

  async progressWatches(): Promise<ProgressWatchList> { return this.list; }

  async progressWatch(_id: string): Promise<ProgressWatchDetail> {
    if (this.holdWatch) {
      return new Promise<ProgressWatchDetail>((resolve: (detail: ProgressWatchDetail) => void) => {
        this.resolveWatch = resolve;
      });
    }
    return this.detail;
  }
}

class WidgetRecorder {
  snapshots: (WidgetSnapshot | null)[] = [];

  async publish(snapshot: WidgetSnapshot | null): Promise<void> {
    this.snapshots.push(snapshot);
  }

  latest(): WidgetSnapshot | null { return this.snapshots[this.snapshots.length - 1] ?? null; }
}

class PreviewerWidgetStore extends WidgetStore {
  constructor(directory: string) {
    super(directory, (parts: string[]) => {
      // Previewer has no native SHA-256 provider.
      return (parts.length === 3 ? 'S' : (parts[1] === 'first' ? 'A' : 'B')).repeat(43) + '=';
    });
    fileIo.mkdirSync(directory + '/starward-widgets-v1');
  }

  async exclusive(task: () => Promise<void>): Promise<void> {
    // Previewer exposes real file I/O but has no File.lock implementation.
    await task();
  }
}

async function turn(delay: number = 0): Promise<void> {
  await new Promise<void>((resolve: () => void) => { setTimeout(resolve, delay); });
}

function storedPhotoMarker(store: WidgetStore, snapshot: WidgetSnapshot): number {
  const file: fileIo.File | null = store.openPassportAvatar(snapshot);
  if (file === null) { return -1; }
  try {
    const bytes: ArrayBuffer = new ArrayBuffer(4);
    return fileIo.readSync(file.fd, bytes) === 4 ? new Uint8Array(bytes)[3] : -1;
  } finally {
    fileIo.closeSync(file);
  }
}

export default function widgetSessionTests(): void {
  describe('WidgetSession', () => {
    it('sharesTheInFlightCalendarAndNeverReusesItAcrossPlayers', 0, async () => {
      const repo = new WidgetRepository();
      const recorded = new WidgetRecorder();
      const sync = new WidgetSync(repo, (id: string) => 'scope:' + id,
        (snapshot: WidgetSnapshot | null) => recorded.publish(snapshot), () => {});
      sync.acceptPlayer(player('first'));
      repo.holdDates = true;
      const initial = sync.refreshMilestones();
      let finished = false;
      const wearable = sync.refreshMilestones(30000).then(() => { finished = true; });
      await turn();
      expect(repo.calendarReads).assertEqual(1);
      expect(finished).assertFalse();
      repo.resolveDates?.(new MilestoneCalendar());
      await initial;
      await wearable;
      expect(finished).assertTrue();
      repo.holdDates = false;
      await sync.refreshMilestones(30000);
      expect(repo.calendarReads).assertEqual(1);
      await sync.refreshMilestones();
      expect(repo.calendarReads).assertEqual(2);
      sync.acceptPlayer(player('second'));
      await sync.refreshMilestones(30000);
      expect(repo.calendarReads).assertEqual(3);
      await sync.clear();
    });

    it('doesNotPublishLateDatesAfterSwitchAndClearsARevokedDate', 0, async () => {
      const repo = new WidgetRepository();
      const recorded = new WidgetRecorder();
      const sync = new WidgetSync(repo, (id: string) => 'scope:' + id,
        (snapshot: WidgetSnapshot | null) => recorded.publish(snapshot), () => {});
      repo.dates.defaultId = 'first001first00';
      repo.dates.items = [{ id: repo.dates.defaultId, label: '初见', date: '2024-02-29', type: 'anniversary' }];
      sync.acceptPlayer(player('first'));
      await sync.refreshMilestones();
      await turn();
      expect(recorded.latest()?.milestones?.items.length).assertEqual(1);
      repo.dateFailure = new GameFailure('CONTRACT_ERROR', 'Malformed date response');
      await sync.refreshMilestones();
      await turn();
      expect(recorded.latest()?.milestones?.items.length).assertEqual(1);
      repo.dateFailure = new GameFailure('NOT_FOUND', 'Missing route', 404);
      await sync.refreshMilestones();
      await turn();
      expect(recorded.latest()?.milestones?.items.length).assertEqual(1);
      repo.dateFailure = null;
      const prior = repo.dates;
      repo.dates = new MilestoneCalendar();
      await sync.refreshMilestones();
      await turn();
      expect(recorded.latest()?.milestones?.items.length).assertEqual(0);
      repo.holdDates = true;
      const pending = sync.refreshMilestones();
      await turn();
      sync.acceptPlayer(player('second'));
      repo.resolveDates?.(prior);
      await pending;
      await turn();
      expect(recorded.latest()?.owner).assertEqual('scope:second');
      expect(recorded.latest()?.milestones).assertUndefined();
      await sync.clear();
      expect(recorded.latest()).assertNull();
    });
    it('replacesTheCachedVersionAfterProfileSaveAndDeletesItOnLogoutAndSwitch', 0, async () => {
      const directory: string = fileIo.mkdtempSync('/tmp/starward-widget-avatar-XXXXXX');
      const store: WidgetStore = new PreviewerWidgetStore(directory);
      const forms: WidgetForms = new WidgetForms(store);
      const repo: WidgetRepository = new WidgetRepository();
      const model: AppSessionViewModel = new AppSessionViewModel(repo);
      const firstPlayer: Player = player('first');
      firstPlayer.avatar = 'unchanged-protected-filename.jpg';
      repo.current = firstPlayer;
      repo.baseAvatar = photo(1);
      let lastPublication: Promise<void> = Promise.resolve();
      const recorded: WidgetRecorder = new WidgetRecorder();
      let version: number = 0;
      model.attachWidgets((id: string) => store.owner(id),
        (snapshot: WidgetSnapshot | null, image?: ArrayBuffer | null) => {
          void recorded.publish(snapshot);
          lastPublication = forms.publish(snapshot, image);
          return lastPublication;
        }, () => (++version).toString(16).padStart(32, '0'));
      try {
        await model.login('first', 'fixture');
        await turn();
        await lastPublication;
        expect(model.errorCode).assertEqual('');
        expect(model.gate).assertEqual('home');
        expect(fileIo.accessSync(directory + '/starward-widgets-v1/summary.json')).assertTrue();
        const first: WidgetSnapshot = recorded.latest() as WidgetSnapshot;
        expect(first !== null).assertTrue();
        expect(first.passport.avatarKey?.length).assertEqual(35);
        expect(storedPhotoMarker(store, first)).assertEqual(1);
        const upload: AvatarUpload = new AvatarUpload();
        upload.filename = 'upload.jpg';
        upload.mimeType = 'image/jpeg';
        upload.data = photo(2).data;
        model.selectProfileAvatar(upload);
        await model.saveProfile();
        await turn();
        await lastPublication;
        const second: WidgetSnapshot = recorded.latest() as WidgetSnapshot;
        expect(second.owner).assertEqual(first.owner);
        expect(second.passport.avatarKey !== first.passport.avatarKey).assertTrue();
        expect(storedPhotoMarker(store, second)).assertEqual(2);
        expect(storedPhotoMarker(store, first)).assertEqual(-1);

        repo.holdAvatar = true;
        const late: Promise<void> = model.loadAvatar(true);
        model.logout();
        await lastPublication;
        expect(recorded.latest()).assertNull();
        expect(storedPhotoMarker(store, second)).assertEqual(-1);
        repo.current = player('second');
        await model.login('second', 'fixture');
        repo.pendingAvatar?.(photo(3));
        await late;
        await turn();
        await lastPublication;
        const switched: WidgetSnapshot = recorded.latest() as WidgetSnapshot;
        expect(switched.owner).assertEqual(store.owner('second'));
        expect(switched.passport.avatarKey).assertEqual('');
        expect(storedPhotoMarker(store, second)).assertEqual(-1);
      } finally {
        model.detachWidgets();
        model.logout();
        await forms.publish(null);
        fileIo.rmdirSync(directory);
      }
    });

    it('clearsTheOldAccountAndDiscardsItsLateGrantDuringAccountSwitch', 0, async () => {
      const repo: WidgetRepository = new WidgetRepository();
      const recorded: WidgetRecorder = new WidgetRecorder();
      const sync: WidgetSync = new WidgetSync(repo, (id: string) => 'scope:' + id,
        (snapshot: WidgetSnapshot | null) => recorded.publish(snapshot), () => {});
      try {
        sync.acceptPlayer(player('first'));
        repo.list.items = [repo.detail.watch];
        repo.holdWatch = true;
        const pending: Promise<void> = sync.refreshCompanion();
        await turn();
        expect(repo.resolveWatch !== null).assertTrue();
        sync.acceptPlayer(player('second'));
        repo.resolveWatch?.(repo.detail);
        await pending;
        await turn();
        expect(recorded.snapshots.includes(null)).assertTrue();
        expect(recorded.latest()?.owner).assertEqual('scope:second');
        expect(recorded.latest()?.companion).assertNull();
      } finally {
        await sync.clear();
      }
    });

    it('refreshesBothCompanionSizesOnRevocationAndRejectsStaleDetails', 0, async () => {
      const repo: WidgetRepository = new WidgetRepository();
      const recorded: WidgetRecorder = new WidgetRecorder();
      const sync: WidgetSync = new WidgetSync(repo, (id: string) => 'scope:' + id,
        (snapshot: WidgetSnapshot | null) => recorded.publish(snapshot), () => {});
      try {
        sync.acceptPlayer(player('first'));
        const before: number = sync.beginWatchRead();
        sync.observeWatchDetail(before, repo.detail);
        await turn();
        expect(recorded.latest()?.companion?.watchId).assertEqual('progresswatch01');
        const revoked: number = sync.beginWatchRead();
        sync.observeWatchList(revoked, new ProgressWatchList());
        sync.observeWatchDetail(before, repo.detail);
        await turn();
        expect(widgetPayload('companion', false, recorded.latest(), Date.now()).companion).assertNull();
        expect(widgetPayload('companion', true, recorded.latest(), Date.now()).companion).assertNull();
        expect(recorded.latest()?.passport.name).assertEqual('first');
      } finally {
        await sync.clear();
      }
    });

    it('clearsOnLogoutAndOnRejectedPlayerSession', 0, async () => {
      const repo: WidgetRepository = new WidgetRepository();
      repo.list.items = [repo.detail.watch];
      const recorded: WidgetRecorder = new WidgetRecorder();
      const model: AppSessionViewModel = new AppSessionViewModel(repo);
      model.attachWidgets((id: string) => 'scope:' + id, (snapshot: WidgetSnapshot | null) => recorded.publish(snapshot));
      try {
        await model.login('first', 'fixture');
        await turn();
        expect(recorded.latest()?.companion?.playerName).assertEqual('轻舟');
        model.logout();
        await turn();
        expect(recorded.latest()).assertNull();
        repo.current = player('second');
        await model.login('second', 'fixture');
        await turn();
        expect(recorded.latest()?.owner).assertEqual('scope:second');
        repo.playerFailure = new GameFailure('UNAUTHORIZED', '登录已失效', 401);
        await model.refresh();
        expect(recorded.latest()).assertNull();
      } finally {
        model.logout();
      }
    });

    it('clearsTheAvatarWhenPasswordChangeIsRequiredOrPrivacyIsSuspended', 0, async () => {
      const repo: WidgetRepository = new WidgetRepository();
      const recorded: WidgetRecorder = new WidgetRecorder();
      const model: AppSessionViewModel = new AppSessionViewModel(repo);
      const initial: Player = player('first');
      initial.avatar = 'private-avatar.jpg';
      repo.current = initial;
      repo.baseAvatar = photo(1);
      model.attachWidgets((id: string) => 'scope:' + id, (snapshot: WidgetSnapshot | null) => recorded.publish(snapshot),
        () => '0123456789abcdef0123456789abcdef');
      try {
        await model.login('first', 'fixture');
        await turn();
        expect(recorded.latest()?.passport.avatarKey?.length).assertEqual(35);
        repo.current = player('first', true);
        repo.current.avatar = initial.avatar;
        await model.refresh();
        expect(model.gate).assertEqual('password');
        expect(model.avatarImage).assertNull();
        expect(recorded.latest()).assertNull();

        model.logout();
        repo.current = initial;
        await model.login('first', 'fixture');
        await turn();
        expect(recorded.latest()?.passport.avatarKey?.length).assertEqual(35);
        model.suspendSession();
        expect(model.avatarImage).assertNull();
        expect(recorded.latest()).assertNull();
      } finally {
        model.logout();
      }
    });

    it('publishesSafeCompanionAtTheKnownDeadlineWithoutAnotherRead', 0, async () => {
      const recorded: WidgetRecorder = new WidgetRecorder();
      const sync: WidgetSync = new WidgetSync(new WidgetRepository(), (id: string) => 'scope:' + id,
        (snapshot: WidgetSnapshot | null) => recorded.publish(snapshot), () => {});
      try {
        sync.acceptPlayer(player('first'));
        sync.observeWatchDetail(sync.beginWatchRead(), grant(100));
        await Promise.resolve();
        expect(recorded.latest()?.companion?.watchId).assertEqual('progresswatch01');
        await turn(180);
        expect(recorded.latest()?.companion).assertNull();
        expect(recorded.latest()?.owner).assertEqual('scope:first');
      } finally {
        await sync.clear();
      }
    });

    it('rechecksPasswordAndServerTargetBeforeAuthorizingCardNavigation', 0, async () => {
      const repo: WidgetRepository = new WidgetRepository();
      const model: AppSessionViewModel = new AppSessionViewModel(repo);
      const route: WidgetRoute = new WidgetRoute('assignment', 'allowed_id');
      expect(await model.confirmWidgetRoute(route)).assertFalse();
      expect(repo.lookups).assertEqual(0);
      await model.login('first', 'fixture');
      expect(await model.confirmWidgetRoute(route)).assertTrue();
      expect(repo.lookups).assertEqual(1);
      repo.assignmentFailure = new GameFailure('NOT_FOUND', '场次当前不可用', 404);
      let code: string = '';
      try { await model.confirmWidgetRoute(route); } catch (error) { code = (error as GameFailure).code; }
      expect(code).assertEqual('NOT_FOUND');
      repo.current = player('first', true);
      expect(await model.confirmWidgetRoute(route)).assertFalse();
      expect(model.gate).assertEqual('password');
      expect(repo.lookups).assertEqual(2);
      model.logout();
    });
  });
}
