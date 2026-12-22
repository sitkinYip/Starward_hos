import { common } from '@kit.AbilityKit';
import { audio } from '@kit.AudioKit';
import { media } from '@kit.MediaKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppEnvironment } from '../AppEnvironment';
import { QuestBgmBackgroundPort } from './QuestBgmBackground';
import { QuestBgmPlaybackState } from './QuestBgmBackgroundIO';
import { NativeQuestBgmMediaRuntime, QuestBgmAvEvents, QuestBgmAvPlayer, QuestBgmMediaRuntime } from './QuestBgmMediaRuntime';
import { QuestBgmDownloadResult, QuestBgmStream } from './QuestBgmStream';
import { RemoteMediaPolicy, RemoteMediaTarget, remoteMediaTimeoutMs, resolveRemoteMediaTarget } from '../network/RemoteMediaTarget';

const VOLUME: number = 0.3;

const BGM_POLICY: RemoteMediaPolicy = {
  allowPublicIp: false, requireFixtureProbe: true,
  allowsFixturePath: (path: string) => path === '/starward-fixture/bgm/theme-a.mp3' ||
    path === '/starward-fixture/bgm/theme-b.mp3'
};

function bgmTarget(source: string): RemoteMediaTarget | undefined {
  return resolveRemoteMediaTarget(source, BGM_POLICY);
}

export function isQuestBgmSource(source: string): boolean {
  return bgmTarget(source) !== undefined;
}

export type QuestBgmState = 'idle' | 'loading' | 'playing' | 'paused' | 'error';
export type ForegroundAudioRole = 'quest-music' | 'letter-music' | 'letter-voice' | 'bless-music' | 'bless-voice' |
  'home-letter-music';

const AUDIO_LOG_TAGS: Record<ForegroundAudioRole, string> = {
  'home-letter-music': 'StarwardHomeMusic',
  'quest-music': 'StarwardBgm', 'letter-music': 'StarwardLetterMusic', 'letter-voice': 'StarwardLetterVoice',
  'bless-music': 'StarwardBlessMusic', 'bless-voice': 'StarwardBlessVoice'
};

export interface ForegroundAudioChannel {
  update(owner: string, source: string, foreground: boolean, videoVisible: boolean, wantsPlayback: boolean): void;
  setPlaybackVolume(volume: number): void;
  retry(): void;
  release(): void;
}

type BgmFocus = 'clear' | 'temporary' | 'manual';
type BgmCommand = '' | 'prepare' | 'play' | 'pause';

class BgmAttempt {
  readonly number: number;
  readonly stream: QuestBgmStream;
  creation?: Promise<QuestBgmAvPlayer>;
  player?: QuestBgmAvPlayer;
  ready: boolean = false;
  command: BgmCommand = '';
  watchdog: number = -1;
  duration: number = 0;
  lastTime: number = -1;
  lastBucket: number = -1;
  seekTarget?: number;
  seekTimer: number = -1;
  background: boolean = false;
  backgroundRequest?: Promise<boolean>;
  systemPlay: boolean = false;

  constructor(number: number, stream: QuestBgmStream) {
    this.number = number;
    this.stream = stream;
  }
}

/** Owns one media stream; only an already playing quest can continue in the background. */
export class QuestBgmPlayer implements ForegroundAudioChannel {
  private static readonly backgroundPlayers: Set<QuestBgmPlayer> = new Set();
  private readonly changed: (state: QuestBgmState) => void;
  private readonly role: ForegroundAudioRole;
  private readonly spoken: boolean;
  private readonly loop: boolean;
  private readonly ended?: () => void;
  private readonly logTag: string;
  private volume: number;
  private state: QuestBgmState = 'idle';
  private owner: string = '';
  private target?: RemoteMediaTarget;
  private foreground: boolean = false;
  private videoVisible: boolean = false;
  private wantsPlayback: boolean = false;
  private focus: BgmFocus = 'clear';
  private ducked: boolean = false;
  private failed: boolean = false;
  private attempt?: BgmAttempt;
  private nextAttempt: number = 0;
  private retired: Promise<boolean> = Promise.resolve(true);
  private quietWaiters: Array<(quiet: boolean) => void> = [];
  private backgroundContext?: common.UIAbilityContext;
  private backgroundAllowed: boolean = false;
  private playbackRequested?: (enabled: boolean) => void;
  private readonly runtime: QuestBgmMediaRuntime;
  private readonly background: QuestBgmBackgroundPort;

  static releaseAll(): void {
    QuestBgmPlayer.backgroundPlayers.forEach((player: QuestBgmPlayer) => player.release());
  }

  configureBackground(context: common.UIAbilityContext | undefined, allowed: boolean): void {
    const wasAllowed: boolean = this.backgroundAllowed;
    this.backgroundContext = context;
    this.backgroundAllowed = this.role === 'quest-music' && allowed && context !== undefined;
    if (wasAllowed !== this.backgroundAllowed && this.attempt !== undefined) {
      this.attempt.backgroundRequest = undefined;
    }
    if (this.backgroundAllowed) { QuestBgmPlayer.backgroundPlayers.add(this); }
    else { this.background.release(); }
  }

  onSystemPlaybackRequested(handler: (enabled: boolean) => void): void { this.playbackRequested = handler; }

  private systemPlay(): void {
    const attempt: BgmAttempt | undefined = this.attempt;
    if (!this.foreground && (!this.backgroundAllowed || attempt?.ready !== true)) { return; }
    this.wantsPlayback = true;
    this.focus = 'clear';
    this.failed = false;
    if (attempt !== undefined && !this.foreground) {
      attempt.background = true;
      attempt.systemPlay = true;
    }
    this.playbackRequested?.(true);
    this.reconcile();
  }

  private systemPause(): void {
    this.wantsPlayback = false;
    this.focus = 'manual';
    if (this.attempt !== undefined) {
      this.attempt.background = false;
      this.attempt.systemPlay = false;
    }
    this.playbackRequested?.(false);
    this.reconcile();
  }

  private systemSeek(time: number): void {
    const attempt: BgmAttempt | undefined = this.attempt;
    const player: QuestBgmAvPlayer | undefined = attempt?.player;
    if (!this.backgroundAllowed || !attempt?.ready || !player || attempt.duration <= 0 || !Number.isFinite(time) ||
      (player.state !== 'playing' && player.state !== 'paused' && player.state !== 'prepared' &&
        player.state !== 'completed')) { return; }
    const target: number = Math.max(0, Math.min(attempt.duration, Math.round(time)));
    clearTimeout(attempt.seekTimer);
    attempt.seekTarget = target;
    attempt.seekTimer = setTimeout(() => this.finishSystemSeek(attempt, player), 2000);
    try {
      player.seek(target);
      this.trace(attempt, 'seekRequested', target);
    } catch {
      this.finishSystemSeek(attempt, player);
    }
  }

  private finishSystemSeek(attempt: BgmAttempt, player: QuestBgmAvPlayer, confirmed?: number): void {
    if (!this.live(attempt) || attempt.seekTarget === undefined ||
      (confirmed !== undefined && confirmed !== attempt.seekTarget)) { return; }
    clearTimeout(attempt.seekTimer);
    attempt.seekTarget = undefined;
    const elapsed: number = player.currentTime;
    attempt.lastTime = elapsed;
    this.syncSystemPlayback(attempt, player, elapsed);
    if (confirmed !== undefined) { this.trace(attempt, 'seekDone', elapsed); }
  }

  private backgroundInterrupted(): void {
    const attempt: BgmAttempt | undefined = this.attempt;
    if (attempt !== undefined) {
      attempt.background = false;
      attempt.systemPlay = false;
      // Do not change the user's preference or immediately fight system task cancellation.
      attempt.backgroundRequest = this.foreground ? Promise.resolve(false) : undefined;
    }
    this.reconcile();
  }

  constructor(changed: (state: QuestBgmState) => void, role: ForegroundAudioRole = 'quest-music', ended?: () => void,
    runtime: QuestBgmMediaRuntime = new NativeQuestBgmMediaRuntime(), loop: boolean = true) {
    this.runtime = runtime;
    this.background = runtime.createBackground({
      play: () => this.systemPlay(),
      pause: () => this.systemPause(),
      stop: () => { this.systemPause(); this.retire(); this.publish('paused'); },
      seek: (time: number) => this.systemSeek(time),
      interrupted: () => this.backgroundInterrupted()
    });
    this.changed = changed;
    this.role = role;
    this.spoken = role === 'letter-voice' || role === 'bless-voice';
    this.loop = !this.spoken && loop;
    this.ended = ended;
    this.volume = role === 'home-letter-music' ? 0.6 :
      role === 'quest-music' ? VOLUME : role === 'letter-music' ? 0.5 : role === 'bless-music' ? 0.15 : 1;
    this.logTag = AUDIO_LOG_TAGS[role];
  }

  setPlaybackVolume(volume: number): void {
    if (this.volume === volume) { return; }
    this.volume = volume;
    const player: QuestBgmAvPlayer | undefined = this.attempt?.player;
    if (player !== undefined &&
      (player.state === 'prepared' || player.state === 'playing' || player.state === 'paused')) {
      try { this.applyVolume(player); } catch { /* The native stream may be transitioning. */ }
    }
  }

  private applyVolume(player: QuestBgmAvPlayer): void {
    player.setVolume(this.volume * (this.ducked ? 0.2 : 1));
  }

  update(owner: string, source: string, foreground: boolean, videoVisible: boolean, wantsPlayback: boolean): void {
    const target: RemoteMediaTarget | undefined = owner.length > 0 ?
      (this.runtime.resolveTarget ? this.runtime.resolveTarget(source) : bgmTarget(source)) : undefined;
    if (this.owner !== owner || this.target?.href !== target?.href) {
      this.retire();
      // A temporary interruption cannot signal RESUME on a destroyed audio stream.
      this.focus = this.owner === owner && this.focus !== 'clear' ? 'manual' : 'clear';
      this.ducked = false;
      this.failed = false;
      this.owner = owner;
      this.target = target;
    }
    if (!this.foreground && foreground && this.attempt !== undefined && !this.background.isRunning) {
      this.attempt.backgroundRequest = undefined;
    }
    if (this.foreground && !foreground && this.attempt !== undefined) {
      this.attempt.background = this.backgroundAllowed && this.background.isRunning &&
        this.attempt.player?.state === 'playing' && this.focus === 'clear' && !this.videoVisible && this.wantsPlayback;
    }
    this.foreground = foreground;
    this.videoVisible = videoVisible;
    this.wantsPlayback = wantsPlayback;
    if (target === undefined && owner.length > 0 && source.length > 0 && this.role !== 'quest-music') {
      this.publish('error');
      return;
    }
    this.reconcile();
  }

  retry(): void {
    if (this.target === undefined || !this.wantsPlayback || !this.foreground || this.videoVisible) {
      return;
    }
    // Some external media pauses never send RESUME. An explicit play lets the SDK request focus again.
    this.focus = 'clear';
    this.failed = false;
    this.reconcile();
  }

  release(): void {
    this.retire();
    this.background.release();
    QuestBgmPlayer.backgroundPlayers.delete(this);
    this.backgroundContext = undefined;
    this.backgroundAllowed = false;
    this.owner = '';
    this.target = undefined;
    this.foreground = false;
    this.videoVisible = false;
    this.wantsPlayback = false;
    this.focus = 'clear';
    this.ducked = false;
    this.failed = false;
    this.publish('idle');
    this.flushQuietWaiters();
  }

  /** The video can prepare while music pauses; start it only after silence is confirmed. */
  whenQuiet(): Promise<boolean> {
    if (!this.videoVisible) { return Promise.resolve(false); }
    return new Promise<boolean>((resolve: (quiet: boolean) => void) => {
      const finish = (quiet: boolean): void => {
        clearTimeout(timer);
        this.quietWaiters = this.quietWaiters.filter((waiter: (quiet: boolean) => void) => waiter !== finish);
        resolve(quiet);
      };
      const timer: number = setTimeout(() => finish(false), 3500);
      this.quietWaiters.push(finish);
      this.flushQuietWaiters();
    });
  }

  private publish(state: QuestBgmState): void {
    if (this.state !== state) {
      this.state = state;
      this.changed(state);
    }
  }

  private canPlay(): boolean {
    return (this.foreground || this.canContinueBackground()) &&
      !this.videoVisible && this.wantsPlayback && this.focus === 'clear';
  }

  private canContinueBackground(): boolean {
    return this.backgroundAllowed && this.attempt?.background === true &&
      (this.background.isRunning || this.attempt.systemPlay);
  }

  private live(attempt: BgmAttempt): boolean { return this.attempt === attempt; }

  private reconcile(): void {
    try { this.applyPolicy(); } finally { this.flushQuietWaiters(); }
  }

  private isAudibleOrStarting(): boolean {
    return this.attempt?.player?.state === 'playing' || this.attempt?.command === 'play';
  }

  private flushQuietWaiters(): void {
    if (this.quietWaiters.length === 0) { return; }
    if (!this.videoVisible) {
      this.quietWaiters.slice().forEach((finish: (quiet: boolean) => void) => finish(false));
    } else if (!this.isAudibleOrStarting()) {
      const retiring: Promise<boolean> = this.retired;
      retiring.then((quiet: boolean) => {
        if (retiring === this.retired && this.videoVisible && !this.isAudibleOrStarting()) {
          this.quietWaiters.slice().forEach((finish: (quiet: boolean) => void) => finish(quiet));
        }
      });
    }
  }

  private applyPolicy(): void {
    if (this.target === undefined) {
      this.publish('idle');
      return;
    }
    if (!this.foreground && (this.attempt?.ready !== true ||
      (this.role === 'quest-music' && !this.backgroundAllowed))) {
      if (this.focus === 'temporary') { this.focus = 'manual'; }
      this.ducked = false;
      this.retire();
      this.publish(this.failed ? 'error' : 'paused');
      return;
    }
    if (this.failed) {
      this.publish('error');
      return;
    }
    const attempt: BgmAttempt | undefined = this.attempt;
    const player: QuestBgmAvPlayer | undefined = attempt?.player;
    if (attempt === undefined) {
      if (this.canPlay()) { this.start(this.target); } else { this.publish('paused'); }
      return;
    }
    if (player === undefined) {
      if (!this.canPlay()) { this.retire(); this.publish('paused'); }
      return;
    }
    const state: media.AVPlayerState = player.state;
    if (!this.canPlay()) {
      attempt.background = false;
      attempt.systemPlay = false;
      if (attempt.backgroundRequest !== undefined || this.background.isRunning) {
        attempt.backgroundRequest = undefined;
        void this.background.pauseTask();
      }
      if (!this.foreground && this.spoken) {
        clearTimeout(attempt.watchdog);
        attempt.watchdog = -1;
      }
      if (state === 'playing' && attempt.command === '') {
        this.run(attempt, player, 'pause');
      } else if (state !== 'playing' && attempt.command !== 'play') {
        this.publish('paused');
      }
      return;
    }
    if (state === 'playing') {
      if (this.foreground) { void this.acquireBackground(attempt, player); }
      if (this.spoken && attempt.watchdog < 0) {
        this.voiceDeadline(attempt, player);
      }
      this.publish('playing');
    } else if (attempt.ready && (state === 'prepared' || state === 'paused' || state === 'completed') &&
      attempt.command === '') {
      if (this.spoken && attempt.watchdog < 0) {
        attempt.watchdog = setTimeout(() => this.fail(attempt), 12000);
      }
      this.run(attempt, player, 'play');
    }
  }

  private async start(target: RemoteMediaTarget): Promise<void> {
    const attempt: BgmAttempt = new BgmAttempt(++this.nextAttempt,
      new QuestBgmStream(() => this.runtime.createDownload()));
    this.attempt = attempt;
    if (this.spoken) {
      // Whole-load deadline includes HTTP, waiting for previous release, and native preparation.
      attempt.watchdog = setTimeout(() => this.fail(attempt), remoteMediaTimeoutMs(BGM_POLICY) * 2 + 12000);
    }
    this.publish('loading');
    this.trace(attempt, 'begin');
    try {
      if (!this.live(attempt)) { return; }
      const response: QuestBgmDownloadResult = await attempt.stream.download(target, remoteMediaTimeoutMs(BGM_POLICY));
      if (!this.live(attempt)) { return; }
      if (response.bytes === undefined) {
        this.trace(attempt, 'http', response.status);
        this.fail(attempt);
        return;
      }
      const drainOk: boolean = await this.retired;
      if (!this.live(attempt)) { return; }
      if (!drainOk) { this.fail(attempt); return; }
      attempt.stream.attachBytes(response.bytes);
      if (!this.spoken) {
        attempt.watchdog = setTimeout(() => this.fail(attempt), 12000);
      }
      attempt.creation = this.runtime.createPlayer();
      const player: QuestBgmAvPlayer = await attempt.creation;
      if (!this.live(attempt)) { return; }
      attempt.player = player;
      const events: QuestBgmAvEvents = {
        onState: (state: media.AVPlayerState) => this.nativeState(attempt, player, state),
        onError: () => this.fail(attempt),
        onInterrupt: (info: audio.InterruptEvent) => this.interrupt(attempt, player, info),
        onDeviceChange: (info: audio.AudioStreamDeviceChangeInfo) => {
          if (this.live(attempt) &&
            info.changeReason === audio.AudioStreamDeviceChangeReason.REASON_OLD_DEVICE_UNAVAILABLE &&
            (player.state === 'playing' || attempt.command === 'play')) {
            this.focus = 'manual';
            this.reconcile();
          }
        }
      };
      if (this.role === 'quest-music') {
        events.onDuration = (duration: number) => this.updateDuration(attempt, player, duration);
        events.onSeek = (time: number) => this.finishSystemSeek(attempt, player, time);
      }
      if (this.role === 'quest-music' || AppEnvironment.probeTls) {
        events.onTime = (time: number) => this.position(attempt, player, time);
      }
      if (AppEnvironment.probeTls && (this.role === 'letter-music' || this.role === 'bless-music')) {
        events.onVolume = (volume: number) => {
          if (this.live(attempt)) { this.trace(attempt, 'volume', Math.round(volume * 100)); }
        };
      }
      player.observe(events);
      player.setSource(attempt.stream.dataSource());
    } catch {
      this.fail(attempt);
    }
  }

  private nativeState(attempt: BgmAttempt, player: QuestBgmAvPlayer, state: media.AVPlayerState): void {
    if (!this.live(attempt)) { return; }
    this.trace(attempt, state);
    try {
      if (state === 'initialized') {
        player.setMusicRenderer();
        this.run(attempt, player, 'prepare');
        return;
      }
      if (state === 'prepared') {
        clearTimeout(attempt.watchdog);
        attempt.watchdog = -1;
        player.configurePlayback(this.loop);
        this.applyVolume(player);
        this.updateDuration(attempt, player, player.duration);
        attempt.ready = true;
        this.trace(attempt, 'duration', player.duration);
      } else if (state === 'playing' && this.spoken && this.canPlay()) {
        this.voiceDeadline(attempt, player);
      } else if (state === 'completed' && !this.loop) {
        this.release();
        this.ended?.();
        return;
      } else if (state === 'stopped') {
        // No RESUME notification follows a forced stop; an explicit play action can re-arm it.
        this.focus = 'manual';
        this.retire();
        this.publish('paused');
        return;
      } else if (state === 'error' || state === 'released') {
        this.fail(attempt);
        return;
      }
      this.reconcile();
      if (state === 'paused' || (state === 'playing' && this.canPlay())) {
        this.syncSystemPlayback(attempt, player);
      }
    } catch {
      this.fail(attempt);
    }
  }

  private voiceDeadline(attempt: BgmAttempt, player: QuestBgmAvPlayer): void {
    clearTimeout(attempt.watchdog);
    const remaining: number = Number.isFinite(player.duration) && player.duration > 0 ?
      Math.max(0, player.duration - Math.max(0, player.currentTime)) : 120000;
    attempt.watchdog = setTimeout(() => this.fail(attempt), Math.min(2000000000, remaining + 10000));
  }

  private acquireBackground(attempt: BgmAttempt, player: QuestBgmAvPlayer): Promise<boolean> {
    if (!this.backgroundAllowed || this.backgroundContext === undefined) { return Promise.resolve(false); }
    if (attempt.backgroundRequest === undefined) {
      attempt.backgroundRequest = this.background.start(this.backgroundContext, `${this.owner}:${attempt.number}`,
        attempt.stream.dataSource()).then((acquired: boolean) => {
        // Entering gameplay can open the system session for an already playing briefing track.
        if (player.state === 'playing' && this.canPlay()) { this.syncSystemPlayback(attempt, player); }
        return acquired;
      });
    }
    return attempt.backgroundRequest;
  }

  private async run(attempt: BgmAttempt, player: QuestBgmAvPlayer, command: BgmCommand): Promise<void> {
    attempt.command = command;
    try {
      if (command === 'prepare') {
        await player.prepare();
      } else if (command === 'play') {
        if (this.role === 'quest-music' && this.backgroundAllowed && this.backgroundContext !== undefined) {
          const acquired: boolean = await this.acquireBackground(attempt, player);
          attempt.systemPlay = false;
          // A task/session request can complete after leaving, pausing, or going to the background.
          if (!this.live(attempt) || (!this.foreground && !acquired) || !this.canPlay()) { return; }
          this.syncSystemPlayback(attempt, player, player.currentTime, 'buffering');
        }
        await player.play();
      } else {
        await player.pause();
      }
    } catch {
      if (this.live(attempt) && !(command === 'pause' && player.state === 'paused') &&
        !(command === 'play' && !this.canPlay())) {
        this.fail(attempt);
      }
    } finally {
      attempt.command = '';
      if (this.live(attempt) && (command !== 'prepare' || player.state === 'prepared') &&
        (command !== 'play' || player.state === 'playing' || !this.canPlay()) &&
        (command !== 'pause' || player.state !== 'playing' || this.canPlay())) {
        this.reconcile();
        if (command === 'play' && player.state !== 'playing' && !this.canPlay()) {
          this.syncSystemPlayback(attempt, player);
        }
      }
    }
  }

  private interrupt(attempt: BgmAttempt, player: QuestBgmAvPlayer, info: audio.InterruptEvent): void {
    if (!this.live(attempt)) { return; }
    const hint: audio.InterruptHint = info.hintType;
    this.trace(attempt, 'focus', hint);
    if (hint === audio.InterruptHint.INTERRUPT_HINT_STOP) {
      this.focus = 'manual';
      this.retire();
      this.publish('paused');
    } else if (hint === audio.InterruptHint.INTERRUPT_HINT_PAUSE && this.focus !== 'manual') {
      this.focus = 'temporary';
      if (info.forceType === audio.InterruptForceType.INTERRUPT_FORCE) {
        // System audio can already be silent while AVPlayer still reports playing.
        this.publish('paused');
      }
      this.reconcile();
    } else if (hint === audio.InterruptHint.INTERRUPT_HINT_RESUME && this.focus === 'temporary') {
      this.focus = 'clear';
      this.reconcile();
    } else if ((hint === audio.InterruptHint.INTERRUPT_HINT_DUCK ||
      hint === audio.InterruptHint.INTERRUPT_HINT_UNDUCK) &&
      info.forceType === audio.InterruptForceType.INTERRUPT_SHARE &&
      (player.state === 'playing' || player.state === 'paused' || player.state === 'prepared')) {
      this.ducked = hint === audio.InterruptHint.INTERRUPT_HINT_DUCK;
      try { this.applyVolume(player); } catch { /* An advisory change is optional. */ }
    }
  }

  private position(attempt: BgmAttempt, player: QuestBgmAvPlayer, time: number): void {
    if (!this.live(attempt) || player.state !== 'playing' || !this.canPlay() || attempt.seekTarget !== undefined ||
      !Number.isFinite(time) || time < 0) {
      return;
    }
    if (time < attempt.lastTime) {
      if (attempt.lastTime - time > 500) { this.trace(attempt, 'loop', time); }
      this.syncSystemPlayback(attempt, player, time);
    }
    attempt.lastTime = time;
    if (AppEnvironment.probeTls) {
      const bucket: number = Math.floor(time / 1000);
      if (bucket !== attempt.lastBucket) {
        attempt.lastBucket = bucket;
        this.trace(attempt, 'position', time);
      }
    }
  }

  private updateDuration(attempt: BgmAttempt, player: QuestBgmAvPlayer, duration: number): void {
    if (!this.live(attempt) || !Number.isSafeInteger(duration) || duration <= 0 || duration === attempt.duration) {
      return;
    }
    attempt.duration = duration;
    this.syncSystemPlayback(attempt, player);
  }

  private syncSystemPlayback(attempt: BgmAttempt, player: QuestBgmAvPlayer, time: number = player.currentTime,
    state: QuestBgmPlaybackState = player.state === 'playing' ? 'playing' : 'paused'): void {
    if (!this.backgroundAllowed || !this.live(attempt) || !attempt.ready) { return; }
    const elapsed: number = Number.isFinite(time) ? Math.max(0, Math.floor(time)) : 0;
    void this.background.setPlayback({
      state,
      elapsedTime: attempt.duration > 0 ? Math.min(elapsed, attempt.duration) : elapsed,
      updateTime: Date.now(),
      duration: attempt.duration
    });
  }

  private fail(attempt: BgmAttempt): void {
    if (!this.live(attempt)) { return; }
    this.trace(attempt, 'error');
    this.failed = true;
    this.retire();
    this.publish('error');
  }

  private retire(): void {
    this.background.release();
    const attempt: BgmAttempt | undefined = this.attempt;
    if (attempt === undefined) { return; }
    this.attempt = undefined;
    attempt.stream.cancelDownload();
    clearTimeout(attempt.watchdog);
    clearTimeout(attempt.seekTimer);
    this.retired = this.retired.then(async (alreadyQuiet: boolean) => {
      let quiet: boolean = true;
      try {
        const player: QuestBgmAvPlayer | undefined = attempt.player ?? await attempt.creation;
        if (player !== undefined) { quiet = await this.dispose(player); }
      } catch {
        // Creation can reject before owning any native player.
        quiet = attempt.player === undefined;
      } finally {
        attempt.stream.releaseBytes();
        this.trace(attempt, quiet ? 'released' : 'releaseFailed');
      }
      return alreadyQuiet && quiet;
    });
    this.flushQuietWaiters();
  }

  private async dispose(player: QuestBgmAvPlayer): Promise<boolean> {
    try {
      if (player.state !== 'released') { await player.release(); }
      return true;
    } catch {
      // Never start a second track if the original could still be audible.
      try {
        if (player.state === 'playing') { await player.pause(); }
        return player.state === 'paused' || player.state === 'stopped' || player.state === 'released';
      } catch {
        return false;
      }
    }
  }

  private trace(attempt: BgmAttempt, event: string, value: number = 0): void {
    if (AppEnvironment.probeTls) {
      hilog.info(0x0000, this.logTag, 'attempt=%{public}d event=%{public}s value=%{public}d',
        attempt.number, event, value);
    }
  }
}
