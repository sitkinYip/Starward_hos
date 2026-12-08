# 赴星之约 0.1.9 邀请测试

2026 年 12 月 8 日从 `106a56369c94c9b4f40c486d2bae941432d916ab` 加两处 Git 文件名大小写修正，构建 `com.sitkin.starward` 0.1.9（15）。本版包含极光背景、卡面、进度星芒和操作反馈的 UI 优化，以及应用壳、业务功能与平台适配的目录重构。[逐状态验收](feature-acceptance-matrix.md) · [架构上手指南](architecture-onboarding.md)

## 华为发布与邀请

| 环节 | 已核验结果 |
| --- | --- |
| 上传和审核 | 华为在北京时间 2026-12-08 17:19:51 收到「仅测试」软件包，云端构建号 1，合法性「已达标」。邀请测试提交后显示「预审中」并生成版本分享链接。回执同时显示「应用隐私说明」校验提示，结果待预审报告确认。 |
| 测试窗口 | 北京时间 2026-12-08 17:22:41 至 2027-03-08 17:22:19。按 90 天上限从当日开始安排，3 月 31 日超出范围。沿用中国大陆、手机、原托管隐私声明及专用审核账号。 |
| 群组及链接 | 「赴星之约首轮单人测试」原名单 2 人，开启测试通知。新邀请码在北京时间 2026-12-08 17:24:52 生效，有效至 2027-01-07 17:24:52，后台显示已邀请 0 人、待邀请 100 人。此前两枚邀请码均显示「已失效」。 |
| 旧版测试 | 停止原先仍在测试的八项构建，VersionCode 为 `14`、`13`、`11`、`10`、`9`、`7`、`6`、`5`，列表均显示「已失效」。此前 0.1.2 已「撤销提交」，0.1.1 和 0.1.0 已失效。最终列表仅 0.1.9 仍在审核流程中。 |

[华为测试版本列表](https://developer.huawei.com/consumer/cn/hdc-console/#/app/172249065903122945?appId=6917622040781575732&projectId=101653523865742064) · [邀请测试期限](https://developer.huawei.com/consumer/cn/doc/App/agc-help-appgallery-release-testapp-0000002258174266/) · [邀请码期限](https://developer.huawei.com/consumer/cn/doc/app/agc-help-test-api-add-invite-code-0000002236201342/)

## 构建与校验

| 环节 | 核验结果 |
| --- | --- |
| 干净构建 | 首轮冻结副本因 `AssignmentState.ets` 和 `Models.ets` 的 Git 路径大小写与 ArkTS 导入不一致而编译失败。两项 Git 重命名均为同一 blob 的 `R100`，源码内容一致。重新冻结后，API 26 Release App Pack 构建通过，ArkTS 有 29 条警告。 |
| 测试与静态检查 | 新候选 Hypium 697 项通过，0 失败、0 忽略。发布工具测试 14 项通过。codelinter 0 错误、0 警告、1 条既有信笺模糊效果建议。 |
| 云签验包 | 官方 SDK 验证 App Pack 签名和有效发布 Profile，分发身份与 0.1.8（14）一致，Profile 含 Push 能力。云端构建号为 `1`，签名前后除两处构建号元数据外 HAP 内容一致。包内核对 `debug=false`、正式 HTTPS、小游戏桥接、`starward://invite` 和桌面卡片扩展。 |
| 本轮设备验收 | 正式包的应用市场下载安装和真机验收待执行。 |

```sh
python3 scripts/test-invite-package.py
python3 scripts/prepare-invite-candidate.py --version-name 0.1.9 --version-code 15
# 以下命令在候选副本的 project/ 中运行
scripts/hm.sh install
DEVECO_CLI_STUDIO_PATH=/Applications/DevEco-Studio.app devecocli build --product default --build-mode release
STARWARD_VALIDATION_DIR=../release-validation scripts/hm.sh test
STARWARD_VALIDATION_DIR=../release-validation scripts/hm.sh lint
python3 scripts/verify-invite-package.py \
  --unsigned-app build/outputs/default/project-default-unsigned.app \
  --signed-app build/outputs/default/project-default-re-signed.app \
  --baseline-app ../../invite-candidate-0.1.8-qnbtq4ye/project/build/outputs/default/project-default-re-signed.app \
  --version-name 0.1.9 --version-code 15 --cloud-build-version 1 \
  --output ../release-validation/release-signature.json
```

[正式签名包](../artifacts/private/invite-candidate-0.1.9-2rkgtm1o/project/build/outputs/default/project-default-re-signed.app) · [签名核验](../artifacts/private/invite-candidate-0.1.9-2rkgtm1o/release-validation/release-signature.json) · [首轮构建日志](../artifacts/private/invite-candidate-0.1.9-r0qlsqsd/release-validation/build.log) · [修复后构建日志](../artifacts/private/invite-candidate-0.1.9-2rkgtm1o/release-validation/build.log) · [测试报告](../artifacts/private/invite-candidate-0.1.9-2rkgtm1o/release-validation/local-test-summary.json) · [静态检查](../artifacts/private/invite-candidate-0.1.9-2rkgtm1o/release-validation/lint.json)
