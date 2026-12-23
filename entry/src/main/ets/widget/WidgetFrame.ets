import { MilestoneWidget } from './MilestoneWidget';
import {
  currentWidgetJourney, readWidgetPayload, WidgetJourney, WidgetKind, WidgetPayload, widgetIntent
} from '../business/WidgetSnapshot';
import { CompanionWidget } from './CompanionWidget';
import { JourneyWidget } from './JourneyWidget';
import { PassportWidget } from './PassportWidget';
import { WidgetText } from './WidgetVisuals';

@ComponentV2
export struct WidgetFrame {
  @Require @Param kind: WidgetKind;
  @Require @Param serialized: string;
  @Event open: (intent: string) => void;
  @Event deadlineReached: () => void;
  @Local private expiredDeadline: number = 0;
  @Local private layoutWide: boolean | null = null;

  @Computed
  get data(): WidgetPayload {
    return readWidgetPayload(this.serialized, this.kind);
  }

  private isWide(): boolean { return this.layoutWide ?? this.data.wide; }

  private deadline(): number { return this.data.milestone?.refreshAt ?? this.data.companion?.expiresAt ?? this.data.journey?.endsAt ?? 0; }

  private currentJourney(): WidgetJourney | null {
    return currentWidgetJourney(this.data.journey, Math.max(Date.now(), this.expiredDeadline));
  }

  @Monitor('serialized')
  private checkDeadline(): void {
    const now: number = Date.now();
    const deadline: number = this.deadline();
    if (deadline > 0 && deadline <= now && this.expiredDeadline !== deadline) {
      this.expiredDeadline = deadline;
      this.deadlineReached();
    }
  }

  aboutToAppear(): void { this.checkDeadline(); }

  private rewardSurface(): boolean { return this.currentJourney()?.state === 'reward'; }

  private goldGlow(): boolean {
    return this.rewardSurface() || this.data.passport !== null || this.currentJourney()?.state === 'complete';
  }

  @Builder
  private surfaceArt() {
    Stack() {
      Column().width('100%').height('100%')
        .linearGradient({ angle: 135, colors: this.rewardSurface() ?
          [[$r('app.color.widget_reward_top'), 0], [$r('app.color.widget_reward_bottom'), 1]] :
          [[$r('app.color.widget_glass_top'), 0], [$r('app.color.widget_glass_bottom'), 1]] })
      Column().width('100%').height('100%')
        .radialGradient({ center: [this.isWide() ? '18%' : '50%',
          this.kind === 'companion' && this.isWide() ? '65%' : '42%'],
          radius: this.isWide() ? '48%' : '55%',
          colors: [[this.goldGlow() ? $r('app.color.reward_soft') : $r('app.color.glow_accent_soft'), 0],
            [Color.Transparent, 1]] })
    }.width('100%').height('100%').accessibilityLevel('no')
  }

  build() {
    // The Form host clips the rectangular surface to its current corner shape.
    Stack({ alignContent: Alignment.BottomEnd }) {
      this.surfaceArt()
      if (this.kind === 'milestone') {
        MilestoneWidget({ summary: this.data.milestone, wide: this.isWide(),
          open: () => this.open(widgetIntent(this.kind, this.data, Date.now())) })
      } else if (this.kind === 'journey') {
        JourneyWidget({ summary: this.currentJourney(), wide: this.isWide() })
      } else if (this.kind === 'passport') {
        PassportWidget({ summary: this.data.passport, wide: this.isWide() })
      } else {
        CompanionWidget({ summary: this.deadline() > Math.max(Date.now(), this.expiredDeadline) ?
          this.data.companion : null, wide: this.isWide() })
      }
      if (this.data.demo) {
        WidgetText({ value: '演示', textSize: 8, color: $r('app.color.muted') }).margin({ right: 12, bottom: 4 })
      }
    }.width('100%').height('100%')
      .onSizeChange((_oldSize: SizeOptions, size: SizeOptions) => {
        const width: number = Number(size.width);
        const height: number = Number(size.height);
        if (width > 0 && height > 0) { this.layoutWide = width / height > 1.5; }
      })
      .accessibilityGroup(this.kind !== 'milestone')
      .onClick(() => {
        if (this.kind !== 'milestone') { this.open(widgetIntent(this.kind, this.data, Date.now())); }
      })
  }
}
