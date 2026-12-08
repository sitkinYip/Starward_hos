import { window } from '@kit.ArkUI';
import { describe, expect, it } from '@ohos/hypium';
import { safeBottomInset, safeLeftInset, safeRightInset, safeTopInset } from '../main/ets/ui/core/SafeAreaInsets';

function rect(width: number, height: number): window.RectInVP {
  return { left: 100, top: 100, width: width, height: height };
}

function region(top: number, bottom: number, left: number, right: number): window.UIEnvAvoidAreaVP {
  return {
    visible: true,
    topRect: rect(100, top), bottomRect: rect(100, bottom), leftRect: rect(left, 100), rightRect: rect(right, 100)
  };
}

export default function safeAreaInsetsTests(): void {
  describe('SafeAreaInsets', () => {
    it('readsTheStatusBarAndBottomNavigationIndicatorInVp', 0, () => {
      const area: window.UIEnvWindowAvoidAreaInfoVP = {
        statusBar: region(24, 0, 0, 0), cutout: region(0, 0, 0, 0),
        navigationIndicator: region(0, 16, 0, 0), keyboard: region(0, 0, 0, 0)
      };
      expect(safeTopInset(area)).assertEqual(24);
      expect(safeBottomInset(area)).assertEqual(16);
      expect(safeLeftInset(area)).assertEqual(0);
      expect(safeRightInset(area)).assertEqual(0);
    });

    it('takesTheMaximumPerSideAndIncludesTopNavigationOnlyWhenRequested', 0, () => {
      const area: window.UIEnvWindowAvoidAreaInfoVP = {
        statusBar: region(11, 4, 13, 8), cutout: region(22, 14, 10, 5),
        navigationIndicator: region(26, 9, 7, 21), keyboard: region(70, 70, 70, 70)
      };
      expect(safeTopInset(area)).assertEqual(22);
      expect(safeTopInset(area, true)).assertEqual(26);
      expect(safeBottomInset(area)).assertEqual(14);
      expect(safeLeftInset(area)).assertEqual(13);
      expect(safeRightInset(area)).assertEqual(21);
    });

    it('clampsNegativeInsetsToZeroOnAllSides', 0, () => {
      const area: window.UIEnvWindowAvoidAreaInfoVP = {
        statusBar: region(-1, -2, -3, -4), cutout: region(-5, -6, -7, -8),
        navigationIndicator: region(-9, -10, -11, -12), keyboard: region(0, 0, 0, 0)
      };
      expect(safeTopInset(area)).assertEqual(0);
      expect(safeTopInset(area, true)).assertEqual(0);
      expect(safeBottomInset(area)).assertEqual(0);
      expect(safeLeftInset(area)).assertEqual(0);
      expect(safeRightInset(area)).assertEqual(0);
    });
  });
}
