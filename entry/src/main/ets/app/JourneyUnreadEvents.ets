import { JourneyNotificationsViewModel } from '../features/JourneyNotificationsViewModel';

/** 直接监听会话实例上的来信代次。 */
@ComponentV2
export struct JourneyUnreadEvents {
  @Require @Param journey: JourneyNotificationsViewModel;
  @Event arrived: (count: number) => void = () => {};
  @Event allRead: () => void = () => {};

  @Monitor('journey.newUnreadRevision')
  private unreadArrived(): void {
    const count: number = this.journey.newUnreadCount;
    this.journey.dismissNewUnread();
    if (count > 0) { this.arrived(count); }
  }

  @Monitor('journey.unreadClearedRevision')
  private readCompleted(): void {
    if (this.journey.unreadClearedRevision > 0 && this.journey.unreadCount === 0) { this.allRead(); }
  }

  build() {
    Column() {}.width(0).height(0).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
  }
}
