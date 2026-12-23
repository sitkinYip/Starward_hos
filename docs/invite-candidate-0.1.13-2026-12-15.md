# 赴星之约 0.1.13 邀请测试

2026 年 12 月 15 日从干净的 `47c7c6f` 构建 `com.sitkin.starward` 0.1.13（19）。本版新增沉浸式首页信和下一封动效预加载，星海信笺新增青瓷松烟、暮霭暗香、远方来邮三款样式，青瓷松烟和远方来邮支持配置封面文案。[逐状态验收](feature-acceptance-matrix.md)

## 华为发布与邀请

| 环节 | 核验结果 |
| --- | --- |
| 云签与上传 | DevEco Studio 上传构建号 `1` 至「仅测试」渠道。华为记录北京时间 2026-12-15 16:41:03 收包，软件包合法性「已达标」。 |
| 提审 | 后台显示 0.1.13「正在审核」，上架自检「自检中」。提交页面出现「应用隐私说明」校验提示，随后收到预审回执。 |
| 测试配置 | 沿用中国大陆、手机、原托管隐私政策、应用联络信息和专用审核账号。测试时间为北京时间 2026-12-15 16:55 至 2027-03-15 16:54。原群组「赴星之约首轮单人测试」有 2 位成员，已开启测试通知。 |
| AppTest 链接 | 旧版停止后，原群组的邀请链接仍启用，后台显示 `0/100` 人。链接地址在交付聊天中提供。 |
| 旧轮次 | 已停止 0.1.12（18），后台显示「已失效」。核验两页历史邀请测试，15 轮中 14 轮已失效，1 轮已撤销提交。 |
| 真机分发 | 新版通过 AppTest 下载、安装及覆盖升级待华为审核后验证。 |

[华为测试版本列表](https://developer.huawei.com/consumer/cn/hdc-console/index.html#/app/172249065903122945?appId=6917622040781575732&projectId=101653523865742064)

## 构建与校验

API 26 Release App Pack 构建通过。发布工具测试 14 项通过，Hypium 783 项通过，0 失败、0 忽略。codelinter 检查 1 个文件，0 错误、0 警告、1 条模糊效果性能建议。

官方 SDK 验证了 App Pack 正式签名和发布 Profile。分发身份与 0.1.12（18）一致，发布 Profile 有效且包含 Push 能力。HAP 签名前后仅两处构建号元数据发生变化。

```sh
python3 scripts/test-invite-package.py
python3 scripts/prepare-invite-candidate.py --version-name 0.1.13 --version-code 19
# 以下命令在候选包 project/ 中运行
scripts/hm.sh install
DEVECO_CLI_STUDIO_PATH=/Applications/DevEco-Studio.app devecocli build --product default --build-mode release
STARWARD_VALIDATION_DIR=../release-validation scripts/hm.sh test
STARWARD_VALIDATION_DIR=../release-validation scripts/hm.sh lint
python3 scripts/verify-invite-package.py \
  --unsigned-app build/outputs/default/project-default-unsigned.app \
  --signed-app build/outputs/default/project-default-re-signed.app \
  --baseline-app ../../invite-candidate-0.1.12-tb2ko7z5/project/build/outputs/default/project-default-re-signed.app \
  --version-name 0.1.13 --version-code 19 --cloud-build-version 1 \
  --output ../release-validation/release-signature.json
```

[正式签名包](../artifacts/private/invite-candidate-0.1.13-a1t2f2jo/project/build/outputs/default/project-default-re-signed.app) · [签名核验](../artifacts/private/invite-candidate-0.1.13-a1t2f2jo/release-validation/release-signature.json) · [构建日志](../artifacts/private/invite-candidate-0.1.13-a1t2f2jo/release-validation/build.log) · [Hypium 报告](../artifacts/private/invite-candidate-0.1.13-a1t2f2jo/release-validation/local-test-summary.json) · [静态检查](../artifacts/private/invite-candidate-0.1.13-a1t2f2jo/release-validation/lint.json)
