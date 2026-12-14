import { GameplayMinigameSubmissionMeta } from '../../business/GameplayModels';

export const MINIGAME_COMPLETED_LABEL = '已通关';

export interface MinigameRecordView {
  title: string;
  showStatus: boolean;
  score: string | null;
  duration: string | null;
}

export function projectMinigameRecord(meta: GameplayMinigameSubmissionMeta | null): MinigameRecordView {
  const summary: string = meta?.summary.trim() ?? '';
  const duration: number | null = meta?.durationMs ?? null;
  return {
    title: summary || MINIGAME_COMPLETED_LABEL,
    showStatus: summary.length > 0,
    score: meta?.score?.toString() ?? null,
    duration: duration === null ? null : (Math.round(duration / 100) / 10).toLocaleString('zh-CN')
  };
}

export function minigameMetricsSideBySide(record: MinigameRecordView, contentWidth: number): boolean {
  return contentWidth >= 240 && record.score !== null && record.duration !== null;
}

export function minigameRecordMotionEnabled(motionEnabled: boolean, reducedMotion: boolean, inView: boolean): boolean {
  return motionEnabled && !reducedMotion && inView;
}
