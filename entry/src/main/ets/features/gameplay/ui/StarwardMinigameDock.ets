import { PrimaryAction } from '../../../ui/primitives/PrimaryAction';
import { SecondaryAction } from '../../../ui/primitives/SecondaryAction';

@ComponentV2
export struct StarwardMinigameAction {
  @Require @Param label: string;
  @Param primary: boolean = false;
  @Param compact: boolean = false;
  @Param reducedMotion: boolean = true;
  @Event action: () => void = () => {};

  build() {
    if (this.primary) {
      PrimaryAction({ label: this.label, nodeId: '', fullWidth: false, minHeight: this.compact ? 44 : 48,
        fontSize: this.compact ? 14 : 16, reducedMotion: this.reducedMotion, action: () => this.action() })
    } else {
      SecondaryAction({ label: this.label, tone: 'outlined', minHeight: this.compact ? 44 : 48,
        fontSize: this.compact ? 14 : 16, weight: 600, textColor: $r('app.color.strong'), horizontalInset: 16,
        reducedMotion: this.reducedMotion, action: () => this.action() })
    }
  }
}
