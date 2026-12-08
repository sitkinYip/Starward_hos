import { describe, expect, it } from '@ohos/hypium';
import { errorMessage, GameFailure } from '../main/ets/business/Models';

interface ErrorLike {
  message: string;
}

export default function errorMessageTests(): void {
  describe('ErrorMessage', () => {
    it('keepsNativeAndBusinessErrorMessages', 0, () => {
      expect(errorMessage(new Error('连接中断'), '请重试。')).assertEqual('连接中断');
      expect(errorMessage(new GameFailure('CONFIG_ERROR', '配置无效'), '请重试。')).assertEqual('配置无效');
    });

    it('usesTheCallerFallbackForEmptyErrorAndPlainObject', 0, () => {
      const problem: ErrorLike = { message: '普通对象文案' };
      expect(errorMessage(new Error(''), '请重新登录。')).assertEqual('请重新登录。');
      expect(errorMessage(problem, '请稍后重试。')).assertEqual('请稍后重试。');
    });

    it('keepsWhitespaceInNonEmptyMessages', 0, () => {
      expect(errorMessage(new Error('  '), '请重试。')).assertEqual('  ');
    });
  });
}
