import { sensor } from '@kit.SensorServiceKit';

export class LocalWearDetector {
  private callback?: (event: sensor.WearDetectionResponse) => void;
  private first?: (event: sensor.WearDetectionResponse) => void;

  start(change: (worn: boolean) => void): void {
    if (this.callback || !canIUse('SystemCapability.Sensors.Sensor')) { return; }
    let received = false;
    const callback = (event: sensor.WearDetectionResponse): void => {
      if (this.callback !== callback || (event.value !== 0 && event.value !== 1)) { return; }
      received = true;
      change(event.value === 1);
    };
    this.callback = callback;
    try { sensor.on(sensor.SensorId.WEAR_DETECTION, callback); } catch { this.stop(); return; }
    this.first = (event: sensor.WearDetectionResponse): void => { if (!received) { callback(event); } };
    try { sensor.once(sensor.SensorId.WEAR_DETECTION, this.first); } catch { this.first = undefined; }
  }

  stop(): void {
    const callback = this.callback;
    this.callback = undefined;
    if (callback) { try { sensor.off(sensor.SensorId.WEAR_DETECTION, callback); } catch {} }
    if (this.first) {
      try { sensor.off(sensor.SensorId.WEAR_DETECTION, this.first); } catch {}
      this.first = undefined;
    }
  }
}
