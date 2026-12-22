import { common } from '@kit.AbilityKit';
import { media } from '@kit.MediaKit';
import { describe, expect, it } from '@ohos/hypium';
import { QuestBgmBackgroundControls, QuestBgmBackgroundPort } from '../main/ets/platform/media/QuestBgmBackground';
import { QuestBgmPlayback } from '../main/ets/platform/media/QuestBgmBackgroundIO';
import { QuestBgmAvEvents, QuestBgmAvPlayer, QuestBgmMediaRuntime } from '../main/ets/platform/media/QuestBgmMediaRuntime';
import { QuestBgmPlayer, QuestBgmState } from '../main/ets/platform/media/QuestBgmPlayer';
import { QuestBgmDownload, QuestBgmDownloadResult } from '../main/ets/platform/media/QuestBgmStream';
import { RemoteMediaTarget } from '../main/ets/platform/network/RemoteMediaTarget';

class FakeAvPlayer implements QuestBgmAvPlayer {
  state: media.AVPlayerState = 'idle';
  readonly duration: number = 3000;
  readonly currentTime: number = 0;
  source?: media.AVDataSrcDescriptor;
  holdPause: boolean = false;
  playCalls: number = 0;
  pauseCalls: number = 0;
  releaseCalls: number = 0;
  private events?: QuestBgmAvEvents;

  observe(events: QuestBgmAvEvents): void { this.events = events; }

  setSource(source: media.AVDataSrcDescriptor): void {
    this.source = source;
    this.emit('initialized');
  }

  emit(state: media.AVPlayerState): void {
    this.state = state;
    this.events?.onState(state);
  }

  fail(): void { this.events?.onError(); }
  setMusicRenderer(): void {}
  loop: boolean = true;
  configurePlayback(loop: boolean): void { this.loop = loop; }
  setVolume(_volume: number): void {}
  seek(_time: number): void {}
  async prepare(): Promise<void> { this.emit('prepared'); }

  async play(): Promise<void> {
    this.playCalls++;
    this.emit('playing');
  }

  async pause(): Promise<void> {
    this.pauseCalls++;
    if (!this.holdPause) { this.emit('paused'); }
  }

  async release(): Promise<void> {
    this.releaseCalls++;
    this.emit('released');
  }
}

class FakeDownload implements QuestBgmDownload {
  cancelCalls: number = 0;
  private complete?: (result: QuestBgmDownloadResult) => void;

  read(_target: RemoteMediaTarget, _timeoutMs: number): Promise<QuestBgmDownloadResult> {
    return new Promise<QuestBgmDownloadResult>((resolve: (result: QuestBgmDownloadResult) => void) => {
      this.complete = resolve;
    });
  }

  finish(status: number = 200, bytes: ArrayBuffer = new Uint8Array([11, 21, 31, 41]).buffer): void {
    this.complete?.(new QuestBgmDownloadResult(status, bytes));
    this.complete = undefined;
  }

  cancel(): void { this.cancelCalls++; }
}

class FakeBackground implements QuestBgmBackgroundPort {
  readonly isRunning: boolean = false;
  releaseCalls: number = 0;

  async start(_context: common.UIAbilityContext | undefined, _owner: string,
    _source: media.AVDataSrcDescriptor): Promise<boolean> { return false; }
  async pauseTask(): Promise<void> {}
  async setPlayback(_playback: QuestBgmPlayback): Promise<void> {}
  release(): void { this.releaseCalls++; }
}

class FakeMediaRuntime implements QuestBgmMediaRuntime {
  readonly downloads: FakeDownload[] = [];
  readonly players: FakeAvPlayer[] = [];
  readonly background: FakeBackground = new FakeBackground();
  holdCreation: boolean = false;
  private completeCreation?: (player: QuestBgmAvPlayer) => void;

  resolveTarget(source: string): RemoteMediaTarget | undefined {
    const prefix: string = 'https://';
    if (!source.startsWith(prefix) || source.slice(prefix.length).trim().length === 0) { return undefined; }
    return new RemoteMediaTarget(source);
  }

  createPlayer(): Promise<QuestBgmAvPlayer> {
    const player: FakeAvPlayer = new FakeAvPlayer();
    this.players.push(player);
    if (!this.holdCreation) { return Promise.resolve(player); }
    return new Promise<QuestBgmAvPlayer>((resolve: (player: QuestBgmAvPlayer) => void) => {
      this.completeCreation = resolve;
    });
  }

  finishCreation(): void {
    this.completeCreation?.(this.players[this.players.length - 1]);
    this.completeCreation = undefined;
  }

  createDownload(): QuestBgmDownload {
    const download: FakeDownload = new FakeDownload();
    this.downloads.push(download);
    return download;
  }

  createBackground(_controls: QuestBgmBackgroundControls): QuestBgmBackgroundPort { return this.background; }
}

const TRACK: string = 'https://music.example.com/batch-five.mp3';

async function settleMediaCallbacks(): Promise<void> {
  for (let i: number = 0; i < 24; i++) { await Promise.resolve(); }
}

export default function questBgmPlayerTests(): void {
  describe('QuestBgmPlayer', () => {
    it('homeLetterSoundEndsOnceAndAllowsExplicitReplay', 0, async () => {
      const runtime: FakeMediaRuntime = new FakeMediaRuntime();
      let completed: number = 0;
      const player = new QuestBgmPlayer(() => {}, 'home-letter-music', () => { completed++; }, runtime, false);
      try {
        for (let index: number = 0; index < 2; index++) {
          player.update('letter', TRACK, true, false, true);
          runtime.downloads[index].finish();
          await settleMediaCallbacks();
          expect(runtime.players[index].loop).assertFalse();
          runtime.players[index].emit('completed');
          await settleMediaCallbacks();
          expect(completed).assertEqual(index + 1);
          expect(runtime.players[index].releaseCalls).assertEqual(1);
        }
      } finally { player.release(); }
    });
    it('publishesLoadingPlayingPausedAndNativeFailure', 0, async () => {
      const runtime: FakeMediaRuntime = new FakeMediaRuntime();
      const states: QuestBgmState[] = ['idle'];
      const player: QuestBgmPlayer = new QuestBgmPlayer((state: QuestBgmState) => states.push(state),
        'quest-music', undefined, runtime);
      try {
        player.update('', '', true, false, false);
        expect(states.join(',')).assertEqual('idle');
        player.update('owner', TRACK, true, false, true);
        expect(states.join(',')).assertEqual('idle,loading');
        runtime.downloads[0].finish();
        await settleMediaCallbacks();
        player.update('owner', TRACK, true, false, false);
        await settleMediaCallbacks();
        runtime.players[0].fail();
        await settleMediaCallbacks();
        expect(states.join(',')).assertEqual('idle,loading,playing,paused,error');
        expect(runtime.players[0].releaseCalls).assertEqual(1);
        expect(runtime.downloads[0].cancelCalls).assertEqual(1);
      } finally {
        player.release();
      }
    });

    it('waitsUntilVideoInterruptionIsQuietAndResumesTheSamePlayer', 0, async () => {
      const runtime: FakeMediaRuntime = new FakeMediaRuntime();
      const player: QuestBgmPlayer = new QuestBgmPlayer(() => {}, 'quest-music', undefined, runtime);
      try {
        player.update('owner', TRACK, true, false, true);
        runtime.downloads[0].finish();
        await settleMediaCallbacks();
        const native: FakeAvPlayer = runtime.players[0];
        native.holdPause = true;
        player.update('owner', TRACK, true, true, true);
        let settled: boolean = false;
        const quiet: Promise<boolean> = player.whenQuiet().then((value: boolean) => {
          settled = true;
          return value;
        });
        await settleMediaCallbacks();
        expect(settled).assertFalse();
        expect(native.pauseCalls).assertEqual(1);
        native.emit('paused');
        expect(await quiet).assertTrue();
        player.update('owner', TRACK, true, false, true);
        await settleMediaCallbacks();
        expect(native.playCalls).assertEqual(2);
        expect(runtime.players.length).assertEqual(1);
        expect(await player.whenQuiet()).assertFalse();
      } finally {
        player.release();
      }
    });

    it('discardsDownloadsAndNativeEventsFromPreviousOwners', 0, async () => {
      const runtime: FakeMediaRuntime = new FakeMediaRuntime();
      const states: QuestBgmState[] = [];
      const player: QuestBgmPlayer = new QuestBgmPlayer((state: QuestBgmState) => states.push(state),
        'quest-music', undefined, runtime);
      try {
        player.update('first', TRACK, true, false, true);
        player.update('second', TRACK, true, false, true);
        expect(runtime.downloads[0].cancelCalls).assertEqual(1);
        runtime.downloads[0].finish();
        await settleMediaCallbacks();
        expect(runtime.players.length).assertEqual(0);
        runtime.downloads[1].finish();
        await settleMediaCallbacks();
        const stale: FakeAvPlayer = runtime.players[0];
        player.update('third', TRACK, true, false, true);
        runtime.downloads[2].finish();
        await settleMediaCallbacks();
        stale.fail();
        expect(stale.releaseCalls).assertEqual(1);
        expect(runtime.players.length).assertEqual(2);
        expect(runtime.players[1].playCalls).assertEqual(1);
        expect(states.join(',')).assertEqual('loading,playing,loading,playing');
      } finally {
        player.release();
      }
    });

    it('releasesLateNativeCreationWithoutBindingItsSource', 0, async () => {
      const runtime: FakeMediaRuntime = new FakeMediaRuntime();
      const states: QuestBgmState[] = [];
      const player: QuestBgmPlayer = new QuestBgmPlayer((state: QuestBgmState) => states.push(state),
        'quest-music', undefined, runtime);
      try {
        runtime.holdCreation = true;
        player.update('owner', TRACK, true, false, true);
        runtime.downloads[0].finish();
        await settleMediaCallbacks();
        expect(runtime.players.length).assertEqual(1);
        player.release();
        runtime.finishCreation();
        await settleMediaCallbacks();
        expect(runtime.players[0].releaseCalls).assertEqual(1);
        expect(runtime.players[0].source === undefined).assertTrue();
        expect(states.join(',')).assertEqual('loading,idle');
      } finally {
        player.release();
      }
    });

    it('releasesTheStreamAndBackgroundAndSettlesQuietWaiters', 0, async () => {
      const runtime: FakeMediaRuntime = new FakeMediaRuntime();
      const states: QuestBgmState[] = [];
      const player: QuestBgmPlayer = new QuestBgmPlayer((state: QuestBgmState) => states.push(state),
        'quest-music', undefined, runtime);
      try {
        player.update('owner', TRACK, true, false, true);
        runtime.downloads[0].finish();
        await settleMediaCallbacks();
        const native: FakeAvPlayer = runtime.players[0];
        native.holdPause = true;
        player.update('owner', TRACK, true, true, true);
        const quiet: Promise<boolean> = player.whenQuiet();
        const releases: number = runtime.background.releaseCalls;
        player.release();
        expect(await quiet).assertFalse();
        await settleMediaCallbacks();
        expect(native.releaseCalls).assertEqual(1);
        expect(runtime.background.releaseCalls > releases).assertTrue();
        expect(native.source?.callback(new ArrayBuffer(2), 2, 0)).assertEqual(-2);
        native.fail();
        expect(states.join(',')).assertEqual('loading,playing,idle');
      } finally {
        player.release();
      }
    });

    it('rejectsOversizeDownloadsAndBoundsPartialReads', 0, async () => {
      const runtime: FakeMediaRuntime = new FakeMediaRuntime();
      const states: QuestBgmState[] = [];
      const player: QuestBgmPlayer = new QuestBgmPlayer((state: QuestBgmState) => states.push(state),
        'quest-music', undefined, runtime);
      try {
        player.update('owner', TRACK, true, false, true);
        runtime.downloads[0].finish(200, new ArrayBuffer(16 * 1024 * 1024 + 1));
        await settleMediaCallbacks();
        expect(states.join(',')).assertEqual('loading,error');
        expect(runtime.players.length).assertEqual(0);
        player.retry();
        runtime.downloads[1].finish();
        await settleMediaCallbacks();
        const source: media.AVDataSrcDescriptor | undefined = runtime.players[0].source;
        const part: ArrayBuffer = new ArrayBuffer(2);
        expect(source?.fileSize).assertEqual(4);
        expect(source?.callback(part, 9, 1)).assertEqual(2);
        expect(new Uint8Array(part).join(',')).assertEqual('21,31');
        expect(source?.callback(part, 2, 3)).assertEqual(1);
        expect(source?.callback(part, 2, 4)).assertEqual(-1);
        expect(source?.callback(part, 2, 0.5)).assertEqual(-2);
        expect(source?.callback(part, -1, 0)).assertEqual(-2);
      } finally {
        player.release();
      }
    });
  });
}
