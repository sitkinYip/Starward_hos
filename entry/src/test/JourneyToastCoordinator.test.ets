import { describe, expect, it } from '@ohos/hypium';
import { JourneyToastCoordinator, JourneyToastTimer } from '../main/ets/app/JourneyToastCoordinator';

interface ScheduledToast {
  id: number;
  deadline: number;
  run: () => void;
}

class ToastTestTimer implements JourneyToastTimer {
  cancelled: number[] = [];
  pending: ScheduledToast | null = null;
  private now: number = 0;
  private nextId: number = 0;

  schedule(callback: () => void, delay: number): number {
    const id: number = ++this.nextId;
    this.pending = { id, deadline: this.now + delay, run: callback };
    return id;
  }

  cancel(id: number): void {
    this.cancelled.push(id);
    if (this.pending?.id === id) { this.pending = null; }
  }

  advance(milliseconds: number): void {
    this.now += milliseconds;
    const pending: ScheduledToast | null = this.pending;
    if (pending !== null && pending.deadline <= this.now) {
      this.pending = null;
      pending.run();
    }
  }
}

class ToastScenario {
  readonly timer: ToastTestTimer = new ToastTestTimer();
  playerId: string = 'player';
  sessionReady: boolean = true;
  avatarCovered: boolean = false;
  messages: string[] = [];
  inboxOpens: number = 0;
  dismissals: number = 0;
  openFromToast: () => void = () => {};

  readonly coordinator: JourneyToastCoordinator = new JourneyToastCoordinator({
    playerId: () => this.playerId,
    sessionReady: () => this.sessionReady,
    avatarCovered: () => this.avatarCovered,
    show: (message: string, open: () => void) => { this.messages.push(message); this.openFromToast = open; },
    dismiss: () => { this.dismissals++; },
    openInbox: () => { this.inboxOpens++; }
  }, this.timer);
}

export default function journeyToastCoordinatorTests(): void {
  describe('JourneyToastCoordinator', () => {
    it('showsNewLettersAfterTheOriginalDelayAndOpensInbox', 0, () => {
      const scenario: ToastScenario = new ToastScenario();
      scenario.coordinator.notifyArrived(2, true);
      scenario.timer.advance(319);
      expect(scenario.messages.length).assertEqual(0);
      scenario.timer.advance(1);
      expect(scenario.messages[0]).assertEqual('收到 2 封新来信');
      scenario.openFromToast();
      expect(scenario.inboxOpens).assertEqual(1);
    });

    it('ignoresArrivalWithoutVisibleUnreadLetters', 0, () => {
      const scenario: ToastScenario = new ToastScenario();
      scenario.coordinator.notifyArrived(0, true);
      scenario.coordinator.notifyArrived(2, false);
      scenario.timer.advance(320);
      expect(scenario.messages.length).assertEqual(0);
      expect(scenario.timer.pending === null).assertTrue();
    });

    it('showsReadCompletionOnlyForAnActiveAssignmentWithNoUnread', 0, () => {
      const scenario: ToastScenario = new ToastScenario();
      scenario.coordinator.notifyAllRead(0, 0, true);
      scenario.coordinator.notifyAllRead(1, 1, true);
      scenario.coordinator.notifyAllRead(1, 0, false);
      expect(scenario.timer.pending === null).assertTrue();
      scenario.coordinator.notifyAllRead(1, 0, true);
      scenario.timer.advance(320);
      expect(scenario.messages[0]).assertEqual('已阅读的来信可在「来信」中查看。');
    });

    it('replacesTheTimerAndIgnoresItsLateCallback', 0, () => {
      const scenario: ToastScenario = new ToastScenario();
      scenario.coordinator.notifyArrived(1, true);
      const previous: ScheduledToast | null = scenario.timer.pending;
      scenario.timer.advance(200);
      scenario.coordinator.notifyArrived(3, true);
      expect(scenario.timer.cancelled[0]).assertEqual(previous?.id ?? -1);
      previous?.run();
      scenario.timer.advance(319);
      expect(scenario.messages.length).assertEqual(0);
      scenario.timer.advance(1);
      expect(scenario.messages.length).assertEqual(1);
      expect(scenario.messages[0]).assertEqual('收到 3 封新来信');
    });

    it('clearCancelsPendingToastDismissesAndInvalidatesTheOldAction', 0, () => {
      const scenario: ToastScenario = new ToastScenario();
      scenario.coordinator.notifyArrived(1, true);
      scenario.timer.advance(320);
      const open: () => void = scenario.openFromToast;
      scenario.coordinator.notifyArrived(2, true);
      const pending: ScheduledToast | null = scenario.timer.pending;
      const dismissals: number = scenario.dismissals;
      scenario.coordinator.clear();
      expect(scenario.timer.cancelled[0]).assertEqual(pending?.id ?? -1);
      expect(scenario.timer.pending === null).assertTrue();
      expect(scenario.dismissals).assertEqual(dismissals + 1);
      pending?.run();
      open();
      expect(scenario.messages.length).assertEqual(1);
      expect(scenario.inboxOpens).assertEqual(0);
    });

    it('ignoresAnOldAccountAndAnActiveAvatarCrop', 0, () => {
      const scenario: ToastScenario = new ToastScenario();
      scenario.coordinator.notifyArrived(1, true);
      scenario.playerId = 'new-player';
      scenario.timer.advance(320);
      scenario.coordinator.notifyArrived(2, true);
      scenario.avatarCovered = true;
      scenario.timer.advance(320);
      expect(scenario.messages.length).assertEqual(0);
      scenario.avatarCovered = false;
      scenario.coordinator.notifyArrived(3, true);
      scenario.timer.advance(320);
      scenario.sessionReady = false;
      scenario.openFromToast();
      expect(scenario.messages.length).assertEqual(1);
      expect(scenario.inboxOpens).assertEqual(0);
    });
  });
}
