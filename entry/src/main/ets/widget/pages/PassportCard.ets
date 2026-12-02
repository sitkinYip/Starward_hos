import { WidgetFrame } from '../WidgetFrame';

@Entry
@ComponentV2
struct PassportCard {
  @Local widgetPayload: string = '';

  build() {
    Stack() {
      WidgetFrame({ kind: 'passport', serialized: this.widgetPayload,
        open: (intent: string) => postCardAction(this, {
          action: 'router', abilityName: 'EntryAbility', params: { starwardWidgetVersion: '1', intent }
        }) })
    }.width('100%').height('100%')
  }
}
