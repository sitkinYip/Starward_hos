# 赴星之约 0.1.8 邀请测试

2026 年 12 月 7 日，DevEco Studio 将 `com.sitkin.starward` 0.1.8（14）上传到 AppGallery Connect「仅测试」渠道。控制台显示云端构建号 1，上传时间为北京时间 13:02:44，软件包合法性「已达标」。邀请测试已提审，回执显示「0.1.8测试版本 - 预审中」并生成版本分享链接。回执同时显示「应用隐私说明」校验提示，处理结果待预审报告确认。[华为测试版本列表](https://developer.huawei.com/consumer/cn/hdc-console/#/app/172249065903122945?appId=6917622040781575732&projectId=101653523865742064)

新邀请沿用「赴星之约首轮单人测试」外部群组，当时为 1 组、2 人，已开启平台测试通知。设备选择手机，地区选择中国大陆，测试窗口为北京时间 2026-12-07 13:03:30 至 2026-12-31 00:00:00。沿用原托管隐私声明及用户授权复用的专用审核账号。提审前已核对 0.1.7 仍为「测试中」。

## 构建与校验

| 环节 | 核验结果 |
| --- | --- |
| 源码及内容 | 从干净提交 `a997e2f92552469fc702b761ad8b141d05693f3d` 冻结。Release 包含 H5 互动小游戏、JSAPI v1 退出桥接及可由浏览器调用的 `starward://invite`。包内核对了小游戏正式来源、编译后的桥接消息、Scheme 的 `viewData` / `browsable` 声明、正式 HTTPS 配置与桌面卡片扩展。 |
| 构建 | DevEco Studio `26.0.0.851`、HarmonyOS SDK `26.0.0.105`（API 26）、DevEco CLI `1.3.0-stable`。Release App Pack 构建成功，ArkTS 编译报告 54 条警告。 |
| 测试与静态检查 | Hypium 首轮一项桌面卡片到期计时用例失败，同一候选全量复跑 573 项通过、0 失败、0 忽略。codelinter 报告 0 错误、0 警告、1 条既有模糊效果建议。发布工具测试 14 项通过。 |
| 签名与环境 | 官方 SDK 验证 App Pack 签名及有效发布 Profile，确认与上一版 0.1.7（13）分发身份一致并含 Push 能力。签名前后仅两处清单新增云端构建号 `1`，其他 HAP 内容一致。`debug=false`，包内隔离资源和侧载隐私调试配置检查通过。 |
| 真机与分发 | 小游戏和 Scheme 的既有真机记录来自隔离预览。0.1.8 的市场审核、下载安装和生产环境真机验证待执行。 |

```sh
python3 scripts/test-invite-package.py
python3 scripts/prepare-invite-candidate.py --version-name 0.1.8 --version-code 14
# 以下命令从私有候选副本的 project/ 运行
scripts/hm.sh install
DEVECO_CLI_STUDIO_PATH=/Applications/DevEco-Studio.app devecocli build --product default --build-mode release
STARWARD_VALIDATION_DIR=../release-validation scripts/hm.sh test
STARWARD_VALIDATION_DIR=../release-validation scripts/hm.sh lint
python3 scripts/verify-invite-package.py \
  --unsigned-app build/outputs/default/project-default-unsigned.app \
  --signed-app build/outputs/default/project-default-re-signed.app \
  --baseline-app ../../invite-candidate-0.1.7-74fri8oz/project/build/outputs/default/project-default-re-signed.app \
  --version-name 0.1.8 --version-code 14 --cloud-build-version 1 \
  --output ../release-validation/release-signature.json
```

[正式签名包](../artifacts/private/invite-candidate-0.1.8-qnbtq4ye/project/build/outputs/default/project-default-re-signed.app) · [签名核验](../artifacts/private/invite-candidate-0.1.8-qnbtq4ye/release-validation/release-signature.json) · [构建日志](../artifacts/private/invite-candidate-0.1.8-qnbtq4ye/release-validation/build.log) · [首轮测试](../artifacts/private/invite-candidate-0.1.8-qnbtq4ye/release-validation/local-test-first-run.json) · [复跑结果](../artifacts/private/invite-candidate-0.1.8-qnbtq4ye/release-validation/local-test-summary.json) · [静态检查](../artifacts/private/invite-candidate-0.1.8-qnbtq4ye/release-validation/lint.json)
