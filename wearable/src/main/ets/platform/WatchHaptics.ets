import { vibrator } from '@kit.SensorServiceKit';

export class WatchHaptics {
  private timers: number[] = [];

  play(kind: 'awakening' | 'pulse' | 'finale'): void {
    this.stop();
    if (!canIUse('SystemCapability.Sensors.MiscDevice')) { return; }
    const delays = kind === 'pulse' ? [0] : kind === 'finale' ? [0, 2400, 4800] : [0, 180, 480];
    for (const delay of delays) {
      this.timers.push(setTimeout(() => {
        try {
          void vibrator.startVibration({ type: 'time', duration: kind === 'pulse' ? 38 : 65 },
            { usage: 'physicalFeedback' }).catch(() => {});
        } catch {}
      }, delay));
    }
  }

  stop(): void {
    for (const timer of this.timers) { clearTimeout(timer); }
    this.timers = [];
  }
}
