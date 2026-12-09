import { uiMaterial } from '@kit.ArkUI';
import { StarwardMaterial } from '../../../ui/core/StarwardMaterial';
import { STARWARD_RADIUS_ROUND } from '../../../ui/core/StarwardRadii';
import { NarrativeLetterController } from './NarrativeLetterController';
import { LetterColors, LetterDesign, LETTER_TOUCH_SIZE } from './NarrativeLetterPalette';
import { LETTER_AUDIO_ID, LETTER_CONTROLS_ID, LETTER_PAGE_COUNT_ID, NarrativeMusicPulse } from './NarrativeLetterSubcomponents';

@ComponentV2
export struct NarrativeLetterPill {
  @Require @Param controlId: string;
  @Require @Param label: string;
  @Require @Param design: LetterDesign;
  @Require @Param ink: string;
  @Param available: boolean = true;
  @Param flat: boolean = false;
  @Event select: () => void = () => {};

  build() {
    Button({ type: ButtonType.Capsule }) {
      Text(this.label).fontSize(14).fontColor(this.ink).textAlign(TextAlign.Center).maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis }).padding({ left: 12, right: 12, top: 6, bottom: 6 })
        .constraintSize({ minHeight: 32 }).backgroundColor(this.flat ? Color.Transparent : this.design.pillFill)
        .border({ width: this.flat ? 0 : 1, radius: STARWARD_RADIUS_ROUND, color: this.design.pillEdge })
    }.id(this.controlId).constraintSize({ minWidth: LETTER_TOUCH_SIZE, minHeight: LETTER_TOUCH_SIZE }).padding(0)
      .backgroundColor(Color.Transparent).enabled(this.available).opacity(this.available ? 1 : 0.53)
      .accessibilityText(this.label).onClick(() => this.select())
  }
}

@ComponentV2
export struct NarrativeLetterControls {
  @Require @Param controller: NarrativeLetterController;
  @Require @Param colors: LetterColors;
  @Require @Param design: LetterDesign;
  @Require @Param editorial: boolean;
  @Require @Param hasMusic: boolean;
  @Require @Param foreground: boolean;
  @Require @Param reducedMotion: boolean;
  @Local private material: uiMaterial.ImmersiveMaterial | undefined = undefined;

  aboutToAppear(): void { this.updateMaterial(); }

  @Monitor('design', 'foreground')
  private updateMaterial(): void {
    this.material = !this.foreground || this.design.materialTint === undefined ? undefined :
      StarwardMaterial.create(uiMaterial.ImmersiveStyle.THICK, false, undefined, false, this.design.materialTint);
  }

  private pageNumber(value: number): string {
    return this.editorial ? value.toString().padStart(2, '0') : value.toString();
  }

  @Builder
  private audioButton() {
    Stack() {
      if (this.controller.musicState === 'playing' && this.foreground && !this.reducedMotion) {
        NarrativeMusicPulse({ diameter: LETTER_TOUCH_SIZE, tint: this.editorial ? this.design.glow : this.design.ornament })
      }
      Button({ type: ButtonType.Circle }) {
        Stack() {
          if (!this.editorial) {
            Circle().width(35).height(35).fill(Color.Transparent).stroke(this.design.accent).strokeWidth(1).opacity(0.48)
          }
          if (this.controller.musicState === 'playing' || this.controller.musicState === 'loading') {
            Row({ space: 3 }) {
              Column().width(2).height(12).borderRadius(1).backgroundColor(this.design.accent)
              Column().width(2).height(12).borderRadius(1).backgroundColor(this.design.accent)
            }
          } else {
            Text('♪').fontSize(20).fontColor(this.design.accent)
          }
        }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
      }.id(LETTER_AUDIO_ID).width(LETTER_TOUCH_SIZE).height(LETTER_TOUCH_SIZE).padding(0)
        .backgroundColor(this.design.pillFill).border({ width: 1, radius: STARWARD_RADIUS_ROUND, color: this.design.highlight })
        .accessibilityText(this.controller.musicState === 'playing' || this.controller.musicState === 'loading' ? '暂停配乐' : '播放配乐')
        .onClick(() => this.controller.toggleMusic())
    }.width(LETTER_TOUCH_SIZE).height(LETTER_TOUCH_SIZE)
  }

  @Builder
  private pageBar() {
    Row({ space: 6 }) {
      NarrativeLetterPill({ controlId: 'narrative-letter-previous', label: '上一页', design: this.design, ink: this.colors.ink,
        flat: this.editorial, available: this.foreground && this.controller.canTurn() && this.controller.pageIndex > 0,
        select: () => this.controller.manualTurn(-1) })
      Text(this.pageNumber(this.controller.pageIndex + 1) + ' / ' + this.pageNumber(this.controller.pages.length))
        .id(LETTER_PAGE_COUNT_ID).fontFamily('monospace').fontFeature("'tnum' 1").fontSize(14)
        .fontColor(this.colors.ink).textAlign(TextAlign.Center).layoutWeight(1)
        .accessibilityText('第 ' + (this.controller.pageIndex + 1) + ' 页，共 ' + this.controller.pages.length + ' 页')
      NarrativeLetterPill({ controlId: 'narrative-letter-next', label: '下一页', design: this.design, ink: this.colors.ink,
        flat: this.editorial, available: this.foreground && this.controller.canTurn() &&
          this.controller.pageIndex + 1 < this.controller.pages.length, select: () => this.controller.manualTurn(1) })
    }.width('100%').constraintSize({ minHeight: 48 })
  }

  build() {
    Column() {
      if (this.controller.pages.length > 1) {
        this.pageBar()
        Divider().strokeWidth(1).color(this.colors.frame).margin({ top: 4, bottom: 4 })
      }
      Row({ space: 8 }) {
        if (!this.controller.finished) {
          NarrativeLetterPill({ controlId: 'narrative-letter-show-all', label: '显示全文', design: this.design,
            ink: this.colors.ink, select: () => this.controller.skipTyping() })
        }
        NarrativeLetterPill({ controlId: 'narrative-letter-close', label: '收起信件', design: this.design,
          ink: this.colors.ink, select: () => this.controller.close() })
        Blank()
        if (this.hasMusic) { this.audioButton() }
      }.width('100%').constraintSize({ minHeight: 48 })
    }.id(LETTER_CONTROLS_ID).width('100%').padding({ left: 13, right: 13, top: 8, bottom: 8 })
      .backgroundColor(this.material ? Color.Transparent : this.design.panel).systemMaterial(this.material)
      .border({ width: 1, radius: this.design.panelRadius, color: this.colors.edge })
  }
}
