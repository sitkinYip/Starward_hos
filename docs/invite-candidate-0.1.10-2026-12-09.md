# 赴星之约 0.1.10 邀请测试

2026 年 12 月 9 日从干净的 `2102db7` 构建 `com.sitkin.starward` 0.1.10（16）。本版更新首页「星海信笺」、三款信笺样式及来信媒体显示。[逐状态验收](feature-acceptance-matrix.md)

## 华为发布与邀请

| 环节 | 核验结果 |
| --- | --- |
| 云签与上传 | DevEco Studio 将构建号 `1` 上传到「仅测试」渠道。华为记录上传时间为北京时间 2026-12-09 17:13:40，软件包合法性已达标。 |
| 提审 | AppGallery Connect 显示 0.1.10「正在审核」，上架自检「自检中」。提交回执提示预审并同时显示「应用隐私说明」校验提示。审核结论待华为更新。 |
| 邀测配置 | 沿用中国大陆、手机、原托管隐私政策和专用审核账号。测试窗口为北京时间 2026-12-09 17:30 至 2027-03-09 17:29。选择「赴星之约首轮单人测试」原群组的 2 位用户并开启通知。华为在外部测试开始后发送通知。 |
| 旧版测试 | 停止 0.1.9（15），列表显示「已失效」。复核两页旧版记录，0.1.2 显示「撤销提交」，其余旧版均已失效。 |
| 链接与设备 | 新版发布详情暂未显示版本分享链接。原群组暂未显示独立的旧邀请码停用入口。新版下载与安装待审核后验证。 |

[华为测试版本列表](https://developer.huawei.com/consumer/cn/hdc-console/#/app/172249065903122945?appId=6917622040781575732&projectId=101653523865742064) · [华为邀请测试流程](https://developer.huawei.com/consumer/cn/doc/app/agc-help-appgallery-invite-test-guide-0000002292711373/)

## 构建与校验

API 26 Release App Pack 构建通过。发布工具测试 14 项通过，候选 Hypium 717 项通过，0 失败、0 忽略。codelinter 0 错误、0 警告、1 条建议。官方 SDK 验证正式签名及嵌入 Profile，分发身份与 0.1.9（15）一致，Profile 含 Push 能力。除云端构建号的两处清单字段外，签名前后的 HAP 内容一致。

```sh
python3 scripts/test-invite-package.py
python3 scripts/prepare-invite-candidate.py --version-name 0.1.10 --version-code 16
# 在冻结副本的 project/ 中运行
scripts/hm.sh install
DEVECO_CLI_STUDIO_PATH=/Applications/DevEco-Studio.app devecocli build --product default --build-mode release
STARWARD_VALIDATION_DIR=../release-validation scripts/hm.sh test
STARWARD_VALIDATION_DIR=../release-validation scripts/hm.sh lint
python3 scripts/verify-invite-package.py \
  --unsigned-app build/outputs/default/project-default-unsigned.app \
  --signed-app build/outputs/default/project-default-re-signed.app \
  --baseline-app ../../invite-candidate-0.1.9-2rkgtm1o/project/build/outputs/default/project-default-re-signed.app \
  --version-name 0.1.10 --version-code 16 --cloud-build-version 1 \
  --output ../release-validation/release-signature.json
```

[正式签名包](../artifacts/private/invite-candidate-0.1.10-4gvshm8i/project/build/outputs/default/project-default-re-signed.app) · [签名核验](../artifacts/private/invite-candidate-0.1.10-4gvshm8i/release-validation/release-signature.json) · [构建日志](../artifacts/private/invite-candidate-0.1.10-4gvshm8i/release-validation/build.log) · [Hypium 报告](../artifacts/private/invite-candidate-0.1.10-4gvshm8i/release-validation/local-test-summary.json) · [静态检查](../artifacts/private/invite-candidate-0.1.10-4gvshm8i/release-validation/lint.json)
