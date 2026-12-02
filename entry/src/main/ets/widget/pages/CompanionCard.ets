import { WidgetFrame } from '../WidgetFrame';

@Entry
@ComponentV2
struct CompanionCard {
  @Local widgetPayload: string = '';

  build() {
    Stack() {
      WidgetFrame({ kind: 'companion', serialized: this.widgetPayload,
        open: (intent: string) => postCardAction(this, {
          action: 'router', abilityName: 'EntryAbility', params: { starwardWidgetVersion: '1', intent }
        }),
        deadlineReached: () => postCardAction(this, { action: 'message', params: { widgetEvent: 'deadline' } }) })
    }.width('100%').height('100%')
  }
}
