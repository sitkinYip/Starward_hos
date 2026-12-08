import { AssignmentSummary, Player } from './Models';

export interface PassportSummary {
  solved: number | null;
  sessions: number | null;
  rewards: number | null;
}

export function passportRemainingXp(player: Player): number {
  return player.nextLevel === null ? 0 : Math.max(0, player.nextLevel.minTotalXp - player.totalXp);
}

export function playerExperiencePercent(player: Player, mode: 'continuous' | 'rounded' = 'continuous'): number {
  if (player.nextLevel === null) { return 100; }
  const span: number = player.nextLevel.minTotalXp - player.level.minTotalXp;
  if (mode === 'rounded') {
    // 保留卡片的舍入顺序和零跨度默认值。
    return span > 0 ? Math.round(100 * (1 - Math.min(span, passportRemainingXp(player)) / span)) : 0;
  }
  return span <= 0 ? 100 : Math.max(0, Math.min(100, (player.totalXp - player.level.minTotalXp) / span * 100));
}

/** Only successful, owner-bound snapshots can contribute a numeric count. */
export function summarizePassport(assignments: AssignmentSummary[] | null, rewards: number | null): PassportSummary {
  if (assignments === null) {
    return { solved: null, sessions: null, rewards };
  }
  let solved: number = 0;
  let sessions: number = 0;
  for (const assignment of assignments) {
    solved += assignment.completedLevels;
    if (assignment.status !== 'cancelled') { sessions++; }
  }
  return { solved, sessions, rewards };
}
