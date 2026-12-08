import { audio } from '@kit.AudioKit';
import { media } from '@kit.MediaKit';
import { QuestBgmBackground, QuestBgmBackgroundControls, QuestBgmBackgroundPort } from './QuestBgmBackground';
import { NativeQuestBgmDownload, QuestBgmDownload } from './QuestBgmStream';
import { RemoteMediaTarget } from '../network/RemoteMediaTarget';

export interface QuestBgmAvEvents {
  onState: (state: media.AVPlayerState) => void;
  onError: () => void;
  onInterrupt: (info: audio.InterruptEvent) => void;
  onDeviceChange: (info: audio.AudioStreamDeviceChangeInfo) => void;
  onDuration?: (duration: number) => void;
  onSeek?: (time: number) => void;
  onTime?: (time: number) => void;
  onVolume?: (volume: number) => void;
}

export interface QuestBgmAvPlayer {
  readonly state: media.AVPlayerState;
  readonly duration: number;
  readonly currentTime: number;
  observe(events: QuestBgmAvEvents): void;
  setSource(source: media.AVDataSrcDescriptor): void;
  setMusicRenderer(): void;
  configurePlayback(loop: boolean): void;
  setVolume(volume: number): void;
  seek(time: number): void;
  prepare(): Promise<void>;
  play(): Promise<void>;
  pause(): Promise<void>;
  release(): Promise<void>;
}

export interface QuestBgmMediaRuntime {
  resolveTarget?(source: string): RemoteMediaTarget | undefined;
  createPlayer(): Promise<QuestBgmAvPlayer>;
  createDownload(): QuestBgmDownload;
  createBackground(controls: QuestBgmBackgroundControls): QuestBgmBackgroundPort;
}

class NativeQuestBgmAvPlayer implements QuestBgmAvPlayer {
  private readonly player: media.AVPlayer;

  constructor(player: media.AVPlayer) { this.player = player; }

  get state(): media.AVPlayerState { return this.player.state; }
  get duration(): number { return this.player.duration; }
  get currentTime(): number { return this.player.currentTime; }

  observe(events: QuestBgmAvEvents): void {
    this.player.on('stateChange', events.onState);
    this.player.on('error', events.onError);
    this.player.on('audioInterrupt', events.onInterrupt);
    this.player.on('audioOutputDeviceChangeWithInfo', events.onDeviceChange);
    if (events.onDuration !== undefined) { this.player.on('durationUpdate', events.onDuration); }
    if (events.onSeek !== undefined) { this.player.on('seekDone', events.onSeek); }
    if (events.onTime !== undefined) { this.player.on('timeUpdate', events.onTime); }
    if (events.onVolume !== undefined) { this.player.on('volumeChange', events.onVolume); }
  }

  setSource(source: media.AVDataSrcDescriptor): void { this.player.dataSrc = source; }
  setMusicRenderer(): void {
    this.player.audioRendererInfo = { usage: audio.StreamUsage.STREAM_USAGE_MUSIC, rendererFlags: 0 };
  }

  configurePlayback(loop: boolean): void {
    this.player.audioInterruptMode = audio.InterruptMode.SHARE_MODE;
    this.player.loop = loop;
  }

  setVolume(volume: number): void { this.player.setVolume(volume); }
  seek(time: number): void { this.player.seek(time); }
  /** @throws {Error} 由播放器处理原生准备失败。 */
  prepare(): Promise<void> { return this.player.prepare(); }
  /** @throws {Error} 由播放器处理原生播放失败。 */
  play(): Promise<void> { return this.player.play(); }
  /** @throws {Error} 由播放器处理原生暂停失败。 */
  pause(): Promise<void> { return this.player.pause(); }
  /** @throws {Error} 由播放器处理原生释放失败。 */
  release(): Promise<void> { return this.player.release(); }
}

export class NativeQuestBgmMediaRuntime implements QuestBgmMediaRuntime {
  /** @throws {Error} 由播放器处理原生创建失败。 */
  async createPlayer(): Promise<QuestBgmAvPlayer> {
    return new NativeQuestBgmAvPlayer(await media.createAVPlayer());
  }

  createDownload(): QuestBgmDownload { return new NativeQuestBgmDownload(); }
  createBackground(controls: QuestBgmBackgroundControls): QuestBgmBackgroundPort {
    return new QuestBgmBackground(controls);
  }
}
