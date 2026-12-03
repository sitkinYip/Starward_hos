# 赴星之约 0.1.7 邀请测试

## 构建 13 · NFC 邀请参数可选

2026 年 12 月 3 日，华为将构建 12 的审核标记为「撤销提交」。同一邀请任务已换用构建 13。华为在北京时间 15:05:08 收到「仅测试」软件包，合法性检查显示「已达标」。15:07 重新提审后，回执显示「0.1.7测试版本 - 预审中」。

| 发布环节 | 核验结果 |
| --- | --- |
| 源码与改动 | 从提交 `b7262c0a05c9a6684ec33d69a00f89a834409064` 冻结构建。NFC 邀请保留必填版本 `v=1`，账号和场次均可省略。仅带版本时可打开应用，仅带账号时可预填登录表单，仅带场次时按登录玩家的权限打开目标。携带临时密码时须同时指定账号。原有完整邀请卡继续兼容。 |
| 构建与测试 | API 26 Release 构建成功，ArkTS 编译器报告 54 条警告。候选 Hypium 502 项通过，失败 0 项，忽略 0 项。发布工具测试 14 项通过。codelinter 报告 0 错误、0 警告、1 条模糊效果建议。 |
| 包与签名 | 正式包为 `com.sitkin.starward` 0.1.7（13），云端构建号为 `1`。官方 SDK 验证 App Pack 签名和发布 Profile 通过，分发身份与构建 12 一致。签名前后应用及卡片字节码一致，两处清单新增云端构建号，其余内容一致。已核对正式配置和 `debug=false`。 |
| 邀请范围 | 选用原外部群组「赴星之约首轮单人测试」并开启测试通知。群组现有 2 人，原邀请码显示「生效中」、已邀请 0 人、待邀请 50 人。设备为手机，地区为中国大陆，测试时间仍为北京时间 2026-12-03 13:26:53 至 2026-12-31 00:00:00。 |
| 原链接与二维码 | 提审回执中的版本分享地址与构建 12 一致。将它与当前生效的群组邀请码组合后，与从原二维码解码得到的完整地址逐字符一致。审核开放后的新用户入组和市场安装留待用户真机验证。 |

正式签名包 SHA-256 为 `b72995b4b2a17ef2fff3cb6dd79f73d99062e1b62fbef5e6b14e8222e81a78a3`。[签名核验](../artifacts/private/invite-candidate-0.1.7-74fri8oz/release-validation/release-signature.json) · [候选测试摘要](../artifacts/private/invite-candidate-0.1.7-74fri8oz/release-validation/local-test-summary.json) · [静态检查](../artifacts/private/invite-candidate-0.1.7-74fri8oz/release-validation/lint.json) · [NFC 邀请参数约定](nfc-entry-protocol.md)

## 构建 12 · 首次提审记录

2026 年 12 月 3 日，DevEco Studio 已将 `com.sitkin.starward` 的正式签名包上传到 AppGallery Connect「仅测试」渠道。平台在北京时间 13:25:45 收到构建 1，软件包合法性显示「已达标」。本次增加 NFC 邀请入口、桌面卡片和来信中的场次线索归档。

| 发布环节 | 核验结果 |
| --- | --- |
| 源码 | 从干净提交 `5783c7f5e594925c5bfeac1bac370d093803b889` 冻结。303 项 `entry/src` 源码和资源与快照逐文件一致，候选额外打入 `production-invite-push` 配置。 |
| 构建与测试 | DevEco Studio 26.0.0.851、SDK 26.0.0.105（API 26）、DevEco CLI 1.3.0-stable。Release App Pack 构建成功，ArkTS 编译器报告 54 条警告。候选 Hypium 470 项全部通过，忽略 0 项。发布工具测试 14 项通过。codelinter 报告 0 错误、0 警告、1 条模糊效果建议。 |
| 正式签名 | 官方 SDK 验证 App Pack 签名和发布 Profile 通过，应用标识与分发证书匹配上一版 0.1.6（11）。Profile 有效并包含 Push 能力。签名前后仅两处清单新增云端构建号 `1`，应用、卡片字节码及其他资源内容一致。 |
| 包内配置 | `debug=false`，正式 HTTPS 端点、两域名的 App Linking 声明及桌面卡片扩展均已核对。包内未发现隔离端点配置、隔离 CA 或侧载隐私调试配置。 |
| 华为邀请 | 已提交原外部群组「赴星之约首轮单人测试」，1 组、2 位成员，开启平台测试通知。设备选择手机，地区选择中国大陆。测试窗口为北京时间 2026-12-03 13:26:53 至 2026-12-31 00:00:00。已沿用上版托管隐私声明和获准复用的专用审核账号。 |
| 审核进度 | 12 月 3 日提审后，华为显示「0.1.7测试版本 - 预审中」。北京时间 13:36，版本列表已更新为「正在等待审核」，上架自检为「自检中」，邀请量 2。 |
| 链接和扫码入组 | 原外部测试组已有 2 位成员。按用户指定新增 50 个链接入组名额，邀请码管理页显示「生效中」、已邀请 0、待邀请 50。新码有效期为北京时间 2026-12-03 13:49:35 至 2027-01-02 13:49:35，本版本测试窗口先于邀请码截止。此前未分享的一人码已停止，平台显示「已失效」。 |

正式签名包 SHA-256 为 `6773f46b5bafc1bb8a51df97a4661f2f53de1be529c61173392addc5978b5867`。以下报告保存在本机私有发布目录。[签名核验](../artifacts/private/invite-candidate-0.1.7-e1pe3b3s/release-validation/release-signature.json) · [候选测试摘要](../artifacts/private/invite-candidate-0.1.7-e1pe3b3s/release-validation/local-test-summary.json) · [静态检查](../artifacts/private/invite-candidate-0.1.7-e1pe3b3s/release-validation/lint.json)

邀请分发包的市场安装、实体 NFC 卡碰卡唤起和安装后延迟打开仍待真机验证。[NFC 本地与隔离真机验收](nfc-invite-validation-2026-12-03.md)

审核通过并开放测试后，新用户在鸿蒙手机系统浏览器打开带群组邀请码的版本链接，点「开始测试」并同意加入，即可进入应用市场安装。已将经平台核对的完整入组链接编码为 440 × 440 PNG，使用独立解码器从成品读回并逐字符匹配。链接和二维码交付给用户自行实测。[华为邀请用户参与测试说明](https://developer.huawei.com/consumer/cn/doc/App/agc-help-appgallery-invite-testuser-0000002292624413/)

本次按既有流程构建完整 App Pack，冻结参数为 `--version-name 0.1.7 --version-code 12`。在冻结副本运行 `scripts/hm.sh test` 和 `scripts/hm.sh lint`，用 `scripts/verify-invite-package.py` 对照已签名的 0.1.6（11），指定平台实际显示的 `--cloud-build-version 1`。[完整构建命令](invite-candidate-0.1.5-2026-11-20.md#构建与校验) · [华为测试版本列表](https://developer.huawei.com/consumer/cn/hdc-console/#/app/172249065903122945?appId=6917622040781575732&projectId=101653523865742064)
