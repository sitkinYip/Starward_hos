# 赴星之约 0.1.11 邀请测试

2026 年 12 月 11 日从干净的 `61ba0de` 构建 `com.sitkin.starward` 0.1.11（17）。本版优化答题反馈和全屏答对演出，调整磨砂极光浮窗与桌面卡片的受限状态展示。[逐状态验收](feature-acceptance-matrix.md)

## 华为发布与邀请

| 环节 | 核验结果 |
| --- | --- |
| 云签与上传 | DevEco Studio 将构建号 `1` 上传到「仅测试」渠道。华为记录北京时间 2026-12-11 15:59:02 收包，软件包合法性「已达标」。 |
| 提审 | 测试版本列表显示 0.1.11「正在审核」，上架自检「自检中」。提审回执显示预审提示及「应用隐私说明」校验提示，最终结果待华为更新。 |
| 测试配置 | 沿用中国大陆、手机、原托管隐私政策和专用审核账号。测试时间设置为北京时间 2026-12-11 16:13 至 2027-03-11 16:12。选择「赴星之约首轮单人测试」原群组的 2 位用户并开启通知，外部测试开始后由华为发送。 |
| 新邀请 | 同一群组已创建并启用 AppTest 公开链接，后台显示 `0/100` 人。此链接由群组管理，可手动停用。链接地址仅在交付聊天提供。 |
| 旧轮次 | 已停止 0.1.10（16），后台显示「已失效」。两页历史邀请测试均无在测、待生效或审核中的旧轮次。当前群组界面使用 AppTest 公开链接，旧 AppGallery 邀请码的独立状态未能核验。 |
| 真机分发 | 新版通过 AppTest 下载、安装及签名覆盖升级待华为审核后验证。 |

[华为测试版本列表](https://developer.huawei.com/consumer/cn/hdc-console/index.html#/app/172249065903122945?appId=6917622040781575732&projectId=101653523865742064) · [AppTest 外部群组公开链接](https://developer.huawei.com/consumer/cn/doc/App/agc-help-apptest-create-externalgroup-0000002486414168/)

## 构建与校验

API 26 Release App Pack 构建通过。发布工具测试 14 项通过，候选 Hypium 730 项通过，0 失败、0 忽略。codelinter 0 错误、0 警告、1 条建议。官方 SDK 验证 App Pack 正式签名和内嵌发布 Profile，分发身份与 0.1.10（16）一致，Profile 含 Push 能力。签名前后仅两处云端构建号元数据有变化，其他 HAP 内容一致。

```sh
python3 scripts/test-invite-package.py
python3 scripts/prepare-invite-candidate.py --version-name 0.1.11 --version-code 17
# 在冻结副本的 project/ 中运行
scripts/hm.sh install
DEVECO_CLI_STUDIO_PATH=/Applications/DevEco-Studio.app devecocli build --product default --build-mode release
STARWARD_VALIDATION_DIR=../release-validation scripts/hm.sh test
STARWARD_VALIDATION_DIR=../release-validation scripts/hm.sh lint
python3 scripts/verify-invite-package.py \
  --unsigned-app build/outputs/default/project-default-unsigned.app \
  --signed-app build/outputs/default/project-default-re-signed.app \
  --baseline-app ../../invite-candidate-0.1.10-4gvshm8i/project/build/outputs/default/project-default-re-signed.app \
  --version-name 0.1.11 --version-code 17 --cloud-build-version 1 \
  --output ../release-validation/release-signature.json
```

[正式签名包](../artifacts/private/invite-candidate-0.1.11-4e7_6afv/project/build/outputs/default/project-default-re-signed.app) · [签名核验](../artifacts/private/invite-candidate-0.1.11-4e7_6afv/release-validation/release-signature.json) · [构建日志](../artifacts/private/invite-candidate-0.1.11-4e7_6afv/release-validation/build.log) · [Hypium 报告](../artifacts/private/invite-candidate-0.1.11-4e7_6afv/release-validation/local-test-summary.json) · [静态检查](../artifacts/private/invite-candidate-0.1.11-4e7_6afv/release-validation/lint.json)
