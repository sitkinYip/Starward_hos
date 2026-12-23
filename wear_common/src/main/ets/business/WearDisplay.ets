import { WearFinale, WearSyncProfile, WearTone } from './WearCompanionModels';
import { WearAwakeningStateMachine } from './WearAwakeningStateMachine';
import { annualTarget } from './Recurrence';
import { milestoneDays, milestonePrefix, MilestoneType } from './Milestone';

export type WearScene = 'home' | 'waiting' | 'ready' | 'pending' | 'radar' | 'pulse' | 'finale';

export class WearDisplay {
  scene: WearScene = 'home';
  primary: string = '';
  dayPrefix: string = '';
  dayUnit: string = '天';
  arrival: boolean = false;
  icon: string = '';
  haloColor: string = '';
  caption: string = '';
  tone: WearTone = 'idle';
}

export function wearDisplay(profile: WearSyncProfile, state: WearAwakeningStateMachine, now: number,
  radar: boolean, xp: number, finale: WearFinale): WearDisplay {
  const view = new WearDisplay();
  const icons = profile.icons;
  const waiting = icons?.waiting || 'orbit';
  const ready = icons?.ready || waiting;
  if (state.stage === 'armed_waiting_wear') {
    view.scene = 'waiting';
    view.icon = waiting;
    view.caption = '戴于腕间';
  } else if (state.stage === 'worn_ready_to_sync') {
    view.scene = state.history.pendingKey ? 'pending' : 'ready';
    view.icon = state.history.pendingKey ? icons?.pending || ready : ready;
    view.caption = state.history.pendingKey ? '回到手机' : '同步';
  } else if (finale.line) {
    view.scene = 'finale';
    view.primary = finale.line;
    view.icon = finale.icon;
    view.haloColor = finale.haloColor;
  } else if (xp > 0) {
    view.scene = 'pulse';
    view.icon = icons?.pulse ?? '';
    view.primary = '+' + xp.toString();
  } else if (radar && profile.radarLabel) {
    view.scene = 'radar';
    view.icon = icons?.radar || 'orbit';
    view.tone = profile.radarTone;
    view.caption = profile.radarLabel;
  } else {
    const type: MilestoneType = profile.countdown ? 'countdown' : 'anniversary';
    const rules = profile.dayRules;
    const target = annualTarget(profile.milestoneDate, profile.repeat, now);
    const days = milestoneDays(target, now, type, rules?.includeStart);
    if (days !== null) {
      view.arrival = days === 0;
      view.dayUnit = rules?.unit || '天';
      view.dayPrefix = rules?.hidePrefix || (days > 0 && !profile.countdown && !rules) ?
        '' : milestonePrefix(days, type, rules);
      view.primary = days === 0 ? rules?.today || '就是今天' : Math.abs(days).toString();
    }
    view.icon = icons?.home || (view.primary ? '' : 'orbit');
    view.caption = profile.rankName;
  }
  return view;
}
