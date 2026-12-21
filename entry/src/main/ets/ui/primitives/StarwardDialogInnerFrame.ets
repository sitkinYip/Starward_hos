import { dialogInnerSize, STARWARD_DIALOG_FRAME_INSET, STARWARD_DIALOG_INNER_RADIUS } from '../core/StarwardRadii';

@ComponentV2
export struct StarwardDialogInnerFrame {
  @Require @Param panelHeight: number;
  @Param tint: ResourceColor = $r('app.color.accent_faint');

  build() {
    Row().width('100%').height(dialogInnerSize(this.panelHeight))
      .position({ x: 0, y: 0 })
      .border({ width: 1, radius: STARWARD_DIALOG_INNER_RADIUS, color: this.tint })
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct StarwardDialogViewport {
  @Require @Param panelWidth: number;
  @Require @Param panelHeight: number;
  @Require @Param maxHeight: number;
  @Param tint: ResourceColor = $r('app.color.accent_faint');
  @BuilderParam content: () => void;

  build() {
    Stack({ alignContent: Alignment.TopEnd }) {
      this.content()
      if (this.panelHeight > 0) {
        StarwardDialogInnerFrame({ panelHeight: this.panelHeight, tint: this.tint })
      }
    }.width(dialogInnerSize(this.panelWidth)).constraintSize({ maxHeight: dialogInnerSize(this.maxHeight) })
      .margin(`${Math.round(this.getUIContext().vp2px(STARWARD_DIALOG_FRAME_INSET))}px`)
      .borderRadius(STARWARD_DIALOG_INNER_RADIUS).clip(true)
  }
}
