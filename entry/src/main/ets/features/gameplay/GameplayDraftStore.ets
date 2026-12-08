import { GameplayLevel, GameplaySnapshot } from '../../business/GameplayModels';
import { AnswerDraft, AnswerIntent } from './GameplayTypes';

export interface GameplayRestoredForm {
  activeIndex: number;
  answer: string;
  retryAnswer: boolean;
}

export class GameplayDraftStore {
  private drafts: AnswerDraft[] = [];
  private readonly clearedAnswerHistory: Map<string, string> = new Map();
  private answers: AnswerIntent[] = [];

  edit(assignmentId: string, level: GameplayLevel, value: string): void {
    if (value.length === 0 && level.lastAnswer.length > 0) {
      this.clearedAnswerHistory.set(this.answerHistoryKey(assignmentId, level.id), level.lastAnswer);
    }
    const draft: AnswerDraft | undefined = this.drafts.find((item: AnswerDraft) => item.levelId === level.id);
    if (draft === undefined) { this.drafts.push(new AnswerDraft(level.id, value)); }
    else { draft.answer = value; }
  }

  trackAnswer(intent: AnswerIntent): void { this.answers.push(intent); }

  pendingAnswer(assignmentId: string): AnswerIntent | undefined {
    return this.answers.find((item: AnswerIntent) => item.assignmentId === assignmentId);
  }

  discardAnswer(intent: AnswerIntent): void {
    this.answers = this.answers.filter((item: AnswerIntent) => item !== intent);
  }

  settleAnswer(intent: AnswerIntent): void {
    this.discardAnswer(intent);
    this.clearedAnswerHistory.delete(this.answerHistoryKey(intent.assignmentId, intent.sessionLevelId));
  }

  pruneDrafts(snapshot: GameplaySnapshot): void {
    this.drafts = this.drafts.filter((draft: AnswerDraft) => snapshot.levels.some((level: GameplayLevel) =>
      level.id === draft.levelId && level.question !== null && level.completedAt.length === 0));
  }

  confirmAnswers(snapshot: GameplaySnapshot): void {
    // 缺少题目记录时仍保留未决提交，等待明确完成或撤回。
    this.answers = this.answers.filter((item: AnswerIntent) => item.assignmentId !== snapshot.detail.id ||
      (snapshot.detail.status !== 'cancelled' && !snapshot.levels.some((level: GameplayLevel) =>
        level.id === item.sessionLevelId && level.completedAt.length > 0)));
  }

  restoreForm(snapshot: GameplaySnapshot, index: number): GameplayRestoredForm {
    this.confirmAnswers(snapshot);
    const unresolved: AnswerIntent | undefined = this.pendingAnswer(snapshot.detail.id);
    const pendingIndex: number = unresolved === undefined ? -1 :
      snapshot.levels.findIndex((level: GameplayLevel) => level.id === unresolved.sessionLevelId);
    const activeIndex: number = pendingIndex >= 0 ? pendingIndex : index >= 0 && index < snapshot.levels.length &&
      snapshot.levels[index].question !== null ? index : snapshot.detail.currentIndex;
    const level: GameplayLevel | undefined = snapshot.levels[activeIndex];
    const draft: AnswerDraft | undefined = this.drafts.find((item: AnswerDraft) => item.levelId === level?.id);
    let answer: string;
    if (unresolved !== undefined) { answer = unresolved.answer; }
    else if (level !== undefined && level.completedAt.length > 0) { answer = level.lastAnswer; }
    else { answer = draft?.answer ?? this.answerHistorySuggestion(snapshot.detail.id, level); }
    return { activeIndex, answer, retryAnswer: unresolved !== undefined };
  }

  clearDrafts(): void { this.drafts = []; }

  reset(): void {
    this.clearDrafts();
    this.answers = [];
    this.clearedAnswerHistory.clear();
  }

  private answerHistoryKey(assignmentId: string, levelId: string): string {
    return `${assignmentId}:${levelId}`;
  }

  private answerHistorySuggestion(assignmentId: string, level: GameplayLevel | undefined): string {
    if (level === undefined || this.clearedAnswerHistory.get(this.answerHistoryKey(assignmentId, level.id)) ===
      level.lastAnswer) { return ''; }
    return level.lastAnswer;
  }
}
