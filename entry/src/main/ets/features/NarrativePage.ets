import { ImmersiveSurfaces, ImmersiveSurfaceTone } from '../platform/window/ImmersiveSurfaces';
import { ReadFailureCard } from '../ui/core/ErrorMessages';
import { StarwardBlessExperience } from './narrative/StarwardBlessExperience';
import { StarwardLoadingStage } from '../ui/primitives/StarwardLoadingStage';
import { StarwardNarrativeLetter } from './narrative/StarwardNarrativeLetter';
import { lightLetterCanvas } from './narrative/letter/NarrativeLetterPalette';
import { NarrativeViewModel } from './NarrativeViewModel';

@ComponentV2
export struct NarrativePage {
  @Require @Param model: NarrativeViewModel;
  @Require @Param displayFont: string;
  @Param foreground: boolean = true;
  @Param reducedMotion: boolean = true;
  @Param topInset: number = 0;
  @Param bottomInset: number = 0;
  @Event returnToQuest: () => void = () => {};
  @Event returnHome: () => void = () => {};
  private barLease: number = 0;
  private barTone: ImmersiveSurfaceTone | undefined = undefined;

  aboutToAppear(): void { this.applySystemBarContrast(); }

  aboutToDisappear(): void { this.releaseSystemBarContrast(); }

  @Monitor('model.content', 'foreground')
  applySystemBarContrast(): void {
    const tone: ImmersiveSurfaceTone | undefined = this.foreground && this.model.content !== null ?
      (lightLetterCanvas(this.model.content.letter?.variant) ? 'light' : 'dark') : undefined;
    if (this.barTone === tone) { return; }
    this.releaseSystemBarContrast();
    if (tone !== undefined) {
      try {
        this.barLease = ImmersiveSurfaces.acquire(tone);
        this.barTone = tone;
      } catch {
        // 图标对比度申请失败时继续显示已授权的正文。
      }
    }
  }

  private releaseSystemBarContrast(): void {
    if (this.barLease > 0) {
      ImmersiveSurfaces.release(this.barLease);
      this.barLease = 0;
      this.barTone = undefined;
    }
  }

  private failureReturnLabel(): string {
    switch (this.model.route?.source) {
      case 'star-letters': return '返回星海信笺';
      case 'quest-clue': return '返回答题';
      case 'journey': return '返回上一页';
      default: return '回到首页';
    }
  }

  build() {
    Stack() {
      if (this.model.content?.letter) {
        StarwardNarrativeLetter({ letter: this.model.content.letter, title: this.model.content.title,
          ownerKey: `narrative:${this.model.revision}`, displayFont: this.displayFont,
          reducedMotion: this.reducedMotion, foreground: this.foreground,
          topInset: this.topInset, bottomInset: this.bottomInset, returnToQuest: () => this.returnToQuest() })
      } else if (this.model.content?.bless) {
        StarwardBlessExperience({ scene: this.model.content.bless, title: this.model.content.title,
          ownerKey: `narrative:${this.model.revision}`, displayFont: this.displayFont,
          reducedMotion: this.reducedMotion, foreground: this.foreground,
          topInset: this.topInset, bottomInset: this.bottomInset,
          returnLabel: this.model.route?.source === 'star-letters' ? '返回星海信笺' : '返回冒险',
          returnToSource: () => this.returnToQuest() })
      } else if (this.model.loading) {
        StarwardLoadingStage({
          stateId: 'narrative-loading',
          title: '故事，正为你展开',
          status: '正在准备这份专属内容…',
          hint: '有些话，正等着被你读到。',
          motionEnabled: this.foreground && !this.reducedMotion,
          showBrand: false,
          bottomInset: this.bottomInset
        })
      } else if (this.model.error.length > 0) {
        Scroll() {
          Column() {
            ReadFailureCard({ message: this.model.error, nodeId: 'narrative-error', retryable: this.model.retryable,
              reducedMotion: this.reducedMotion,
              showReturn: true, returnLabel: this.failureReturnLabel(),
              retry: () => this.model.retry(), returnHome: () => this.returnHome() })
          }.width('100%').constraintSize({ maxWidth: 440 }).padding({ left: 16, right: 16, top: 8 })
        }.width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Off)
      }
    }.id('narrative-page').width('100%').height('100%').backgroundColor($r('app.color.canvas'))
  }
}
