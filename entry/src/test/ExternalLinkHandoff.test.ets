import { describe, expect, it } from '@ohos/hypium';
import { ExternalLinkHandoff, ExternalLinkHandoffOutcome, ExternalLinkHandoffTimer } from
  '../main/ets/features/ExternalLinkHandoff';

interface ScheduledTimeout {
  id: number;
  deadline: number;
  callback: () => void;
}

class HandoffTestTimer implements ExternalLinkHandoffTimer {
  private nextId: number = 0;
  private now: number = 0;
  private timeout: ScheduledTimeout | null = null;

  get pending(): boolean { return this.timeout !== null; }

  schedule(callback: () => void, delay: number): number {
    const id: number = ++this.nextId;
    this.timeout = { id: id, deadline: this.now + delay, callback: callback };
    return id;
  }

  cancel(id: number): void {
    if (this.timeout?.id === id) { this.timeout = null; }
  }

  advance(milliseconds: number): void {
    this.now += milliseconds;
    const timeout: ScheduledTimeout | null = this.timeout;
    if (timeout !== null && timeout.deadline <= this.now) {
      this.timeout = null;
      timeout.callback();
    }
  }
}

class PendingLink {
  readonly task: Promise<boolean>;
  private resolve: (opened: boolean) => void = () => {};
  private reject: (error: Error) => void = () => {};

  constructor() {
    this.task = new Promise<boolean>((resolve: (opened: boolean) => void, reject: (error: Error) => void) => {
      this.resolve = resolve;
      this.reject = reject;
    });
  }

  finish(opened: boolean): void { this.resolve(opened); }
  fail(): void { this.reject(new Error('系统无法打开链接')); }
}

class HandoffScenario {
  readonly timer: HandoffTestTimer = new HandoffTestTimer();
  readonly reader: Object = new Object();
  foreground: boolean = true;
  ownerCurrent: boolean = true;
  opens: number = 0;
  failures: number = 0;
  clears: number = 0;
  timeouts: number = 0;
  readonly handoff: ExternalLinkHandoff = new ExternalLinkHandoff(
    () => { this.clears++; }, () => { this.failures++; }, this.timer);

  start(open: () => Promise<boolean> = () => Promise.resolve(true), reader: Object | null = this.reader): Promise<void> {
    return this.handoff.start({
      readingOwner: reader,
      isCurrent: () => this.ownerCurrent,
      isForeground: () => this.foreground,
      open: () => { this.opens++; return open(); },
      onTimeout: () => { this.timeouts++; }
    });
  }
}

export default function externalLinkHandoffTests(): void {
  describe('ExternalLinkHandoff', () => {
    it('expiresExactlyEightSecondsAfterSuccessfulLaunchInForeground', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      const link: PendingLink = new PendingLink();
      const start: Promise<void> = scenario.start(() => link.task);
      expect(scenario.handoff.ownsReading(scenario.reader)).assertTrue();
      scenario.timer.advance(8000);
      expect(scenario.timer.pending).assertFalse();
      expect(scenario.clears).assertEqual(0);

      link.finish(true);
      await start;
      scenario.timer.advance(7999);
      expect(scenario.timer.pending).assertTrue();
      expect(scenario.timeouts).assertEqual(0);
      scenario.timer.advance(1);
      expect(scenario.timeouts).assertEqual(1);
      expect(scenario.clears).assertEqual(1);
      expect(scenario.failures).assertEqual(0);
      expect(scenario.handoff.resumeForeground().keepHandoff).assertFalse();
    });

    it('stopsTheTimerInBackgroundAndConsumesReadingOnReturn', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      await scenario.start();
      scenario.timer.advance(2000);
      scenario.foreground = false;
      const suspended: ExternalLinkHandoffOutcome = scenario.handoff.suspendForBackground();
      expect(suspended.keepHandoff).assertTrue();
      expect(suspended.keepReading).assertTrue();
      expect(scenario.handoff.suspended).assertTrue();
      expect(scenario.timer.pending).assertFalse();
      scenario.timer.advance(20000);
      expect(scenario.handoff.ownsReading(scenario.reader)).assertTrue();
      expect(scenario.clears).assertEqual(0);
      expect(scenario.timeouts).assertEqual(0);

      scenario.foreground = true;
      const resumed: ExternalLinkHandoffOutcome = scenario.handoff.resumeForeground();
      expect(resumed.keepHandoff).assertTrue();
      expect(resumed.keepReading).assertTrue();
      expect(resumed.failed).assertFalse();
      expect(scenario.handoff.suspended).assertFalse();
      expect(scenario.handoff.ownsReading(scenario.reader)).assertFalse();
      expect(scenario.clears).assertEqual(1);
      expect(scenario.handoff.resumeForeground().keepHandoff).assertFalse();
    });

    it('keepsDestinationHandoffWithoutAReadingOwnerThroughBackgroundCancellation', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      const link: PendingLink = new PendingLink();
      const start: Promise<void> = scenario.start(() => link.task, null);
      scenario.foreground = false;
      const suspended: ExternalLinkHandoffOutcome = scenario.handoff.suspendForBackground();
      expect(suspended.keepHandoff).assertTrue();
      expect(suspended.keepReading).assertFalse();
      link.finish(false);
      await start;
      expect(scenario.clears).assertEqual(0);
      expect(scenario.timer.pending).assertFalse();

      scenario.foreground = true;
      const resumed: ExternalLinkHandoffOutcome = scenario.handoff.resumeForeground();
      expect(resumed.keepHandoff).assertTrue();
      expect(resumed.keepReading).assertFalse();
      expect(resumed.failed).assertFalse();
    });

    it('doesNotStartATimerWhenLaunchSucceedsAfterEnteringBackground', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      const link: PendingLink = new PendingLink();
      const start: Promise<void> = scenario.start(() => link.task);
      scenario.foreground = false;
      scenario.handoff.suspendForBackground();
      link.finish(true);
      await start;
      expect(scenario.timer.pending).assertFalse();
      expect(scenario.handoff.ownsReading(scenario.reader)).assertTrue();
    });

    it('reportsBackgroundFailureOnceOnReturnWithoutAnImmediateCallback', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      const link: PendingLink = new PendingLink();
      const start: Promise<void> = scenario.start(() => link.task);
      scenario.foreground = false;
      scenario.handoff.suspendForBackground();
      link.fail();
      await start;
      expect(scenario.failures).assertEqual(0);
      expect(scenario.clears).assertEqual(0);
      expect(scenario.timer.pending).assertFalse();

      scenario.foreground = true;
      const resumed: ExternalLinkHandoffOutcome = scenario.handoff.resumeForeground();
      expect(resumed.keepReading).assertTrue();
      expect(resumed.failed).assertTrue();
      expect(scenario.handoff.resumeForeground().failed).assertFalse();
      expect(scenario.clears).assertEqual(1);
    });

    it('distinguishesChooserCancellationFromForegroundFailure', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      await scenario.start(() => Promise.resolve(false));
      expect(scenario.clears).assertEqual(1);
      expect(scenario.failures).assertEqual(0);
      const link: PendingLink = new PendingLink();
      const start: Promise<void> = scenario.start(() => link.task);
      link.fail();
      await start;
      expect(scenario.clears).assertEqual(2);
      expect(scenario.failures).assertEqual(1);
      expect(scenario.timer.pending).assertFalse();
      expect(scenario.handoff.resumeForeground().failed).assertFalse();
    });

    it('clearsInvalidOwnerAtTimeoutWithoutCallingOnTimeout', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      await scenario.start();
      scenario.ownerCurrent = false;
      scenario.timer.advance(8000);
      expect(scenario.clears).assertEqual(1);
      expect(scenario.timeouts).assertEqual(0);
      expect(scenario.handoff.ownsReading(scenario.reader)).assertFalse();
    });

    it('discardsDeferredFailureWhenTheOwnerChangesBeforeReturn', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      const link: PendingLink = new PendingLink();
      const start: Promise<void> = scenario.start(() => link.task);
      scenario.foreground = false;
      scenario.handoff.suspendForBackground();
      link.fail();
      await start;
      scenario.ownerCurrent = false;
      scenario.foreground = true;
      const resumed: ExternalLinkHandoffOutcome = scenario.handoff.resumeForeground();
      expect(resumed.keepHandoff).assertFalse();
      expect(resumed.failed).assertFalse();
      expect(scenario.failures).assertEqual(0);
      expect(scenario.clears).assertEqual(1);
    });

    it('clearsTheTimerWhenTheReadingOwnerIsInvalidated', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      await scenario.start();
      scenario.ownerCurrent = false;
      scenario.handoff.validateOwner();
      expect(scenario.timer.pending).assertFalse();
      expect(scenario.handoff.ownsReading(scenario.reader)).assertFalse();
      expect(scenario.clears).assertEqual(1);
    });

    it('clearsTheTimerAndIgnoresRepeatedClear', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      await scenario.start();
      scenario.handoff.clear();
      scenario.handoff.clear();
      expect(scenario.timer.pending).assertFalse();
      scenario.timer.advance(8000);
      expect(scenario.timeouts).assertEqual(0);
      expect(scenario.clears).assertEqual(1);
    });

    it('ignoresDuplicateStartAndLateFailureFromAClearedAttempt', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      const link: PendingLink = new PendingLink();
      const start: Promise<void> = scenario.start(() => link.task);
      await scenario.start();
      expect(scenario.opens).assertEqual(1);

      scenario.handoff.clear();
      await scenario.start();
      link.fail();
      await start;
      expect(scenario.opens).assertEqual(2);
      expect(scenario.timer.pending).assertTrue();
      expect(scenario.handoff.ownsReading(scenario.reader)).assertTrue();
      expect(scenario.failures).assertEqual(0);
      expect(scenario.clears).assertEqual(1);
    });

    it('doesNotLaunchWithoutTheForegroundAndCurrentOwner', 0, async () => {
      const scenario: HandoffScenario = new HandoffScenario();
      scenario.foreground = false;
      await scenario.start();
      scenario.foreground = true;
      scenario.ownerCurrent = false;
      await scenario.start();
      expect(scenario.opens).assertEqual(0);
      expect(scenario.timer.pending).assertFalse();
    });
  });
}
