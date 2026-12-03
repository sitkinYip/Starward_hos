# NFC 邀请卡原生端本地与 USB 真机隔离验收 · 2026-12-03

本次在 `starward_hm` 的 `main` 工作区实施，起点为 `614aa98be8a4efaf74ef37aefded5dc4fe62e198`。管理端工作区只读，HEAD 为 `7ee34f6e9a125eb93fab4e017e3ca0227bc35e3b`。共享向量取自该工作区已有的未跟踪文件 `backend/contracts/nfc-entry-v1.fixtures.json`，两份文件逐字节相同，SHA-256 为 `93a71116c030ec240918bb032e78f7cdbfd94676d10cb80cb4344f547f33098b`。本地单元测试使用虚拟向量，USB 用例使用独立 PocketBase 中的专用玩家与真实派发记录。未提交或推送 Git，未连接生产后端。

## USB 直板机隔离验收

2026-12-03 重跑 `scripts/hm.sh doctor`，HDC 已识别 1 台 USB 真机。手机同时安装预览包与正式邀请测试包。本轮所有安装、停止、启动和 URI 注入均指定 `com.sitkin.starward.preview`。两个域名仅作为 Want 的输入；玩家请求经 USB 转发至仅监听本机回环的 HTTPS 网关，以该环境自己的 CA 验证证书与主机名。

| 真机用例 | 结果与证据 |
| --- | --- |
| 安装与启动 | **通过。** 私有工程包含当前工作区来源的 258 个应用文件，沿用预览调试签名。安装前逐包读取 `module.json`，确认 debug、`EntryAbility`、`viewData`、`browsable`、`domainVerify=true`，以及两域各自精确的 `nfc/invite` 路径。官方 `scripts/hm.sh run --skip-build` 成功，安装元数据及前台焦点窗口均匹配预览包。[修复后验收包](../artifacts/validation/nfc-invite-20261203/usb/disposable-package.json) · [前台窗口与登录表单](../artifacts/validation/nfc-invite-20261203/usb/A03.json) |
| A03 未登录冷启动 | **通过。** `.top` 邀请携带逐字段编码的临时密码，其中含 `+`、`&`、`=`、`%`、`#`。账号匹配、密码为掩码、「取消邀请」可见。点击前登录 POST 为 0。使用原预填值成功登录，同时验证了实际解码值。[预填与点击前台账](../artifacts/validation/nfc-invite-20261203/usb/A03.json) · [点击后的请求](../artifacts/validation/nfc-invite-20261203/usb/A07.json) |
| A07 强制改密 | **通过。** 数据库读回 `mustChangePassword=true`。一次手动登录 POST 返回 200，手机显示当前密码掩码，长度匹配已提交的临时密码；新密码与确认密码均为空。保存前未读取目标详情。[强制改密表单](../artifacts/validation/nfc-invite-20261203/usb/A07.json) |
| A08 改密后跳转 | **通过。** 只填写两个新密码字段。一次改密 POST 返回 200，数据库标志变为 false，授权目标 GET 返回 200。手机直接显示「星辰探险」，按一次系统返回即到「启程」。[请求及 UI 树](../artifacts/validation/nfc-invite-20261203/usb/A08-target.json) · [真机简报截图](../artifacts/validation/nfc-invite-20261203/usb/A08-briefing.png) · [一次返回](../artifacts/validation/nfc-invite-20261203/usb/A08-back.json) |
| A04 同账号旧卡 | **通过。** 在已改密玩家的首页以前台 Want 注入 `.cn` 旧卡，直接打开同一目标并取得授权详情。在目标页再次注入后，一次系统返回即到首页。两次注入期间登录和改密 POST 均为 0。[从首页注入](../artifacts/validation/nfc-invite-20261203/usb/A04-from-home.json) · [目标页再次注入](../artifacts/validation/nfc-invite-20261203/usb/A04-repeat.json) |
| A05 异账号受控换号 | **通过。** 从已登录玩家切到另一张卡后回到登录页，目标账号与掩码密码预填，原首页和简报消失。此时不带 URI 冷启动，两个输入为空，原会话没有发起已认证的 `/me`。再实际登录第二名玩家，从护照的只读账号字段核实身份后注入原邀请，回到原邀请的预填表单。两个方向在预填时均无自动登录 POST。[异号预填](../artifacts/validation/nfc-invite-20261203/usb/A05-prefill.json) · [冷启动检查](../artifacts/validation/nfc-invite-20261203/usb/A05-cold-cleanup.json) · [反向换号](../artifacts/validation/nfc-invite-20261203/usb/A05-reverse.json) |
| A09 旧密码失败与重试 | **通过。** 已退出的玩家手动提交卡上旧密码，真实登录接口返回 400，表单提示错误。手改为有效密码后重碰同卡，草稿保留，登录计数未增加。再点登录返回 200 并进入原目标。[两次手动 POST 与目标详情](../artifacts/validation/nfc-invite-20261203/usb/A09.json) |
| A11 取消与编辑账号 | **修复后通过。** 同机复测确认表单与邀请状态清空。取消后能接收另一张卡；手工改成另一账号会清除卡中密码，普通登录回首页，两个已取消的目标均无详情 GET。[复测 UI 树](../artifacts/validation/nfc-invite-20261203/usb/A11.json) · [普通登录回归](../artifacts/validation/nfc-invite-20261203/usb/A11-ordinary.json) |
| P04 非法 URI | **通过。** 从已登录首页分别指定预览包注入非受控域名和受控域名但重复 `v` 的链接。两条都指定另一玩家，均留在原首页，没有切号、自动登录或读取对方场次。前台正常的资料和列表读取仍可完成。[拒绝后的手机状态与台账](../artifacts/validation/nfc-invite-20261203/usb/P04.json) |
| A14 旧场次深链 | **通过本次回归。** 从上述会话注入 `starward://assignment/<id>`，打开该玩家另一已派发场次「静候启程」。隔离后端确认对应详情 GET 200，未新增登录或改密 POST。[旧深链的目标与请求](../artifacts/validation/nfc-invite-20261203/usb/A14-legacy.json) |
| A01 托管隐私 | **同意前通过，同意后受阻。** 使用相同源码、一次性 CA 和独立的 `hostedPrivacy=true` 预览包，Push 关闭。带邀请冷启动后仅显示隐私门禁和「取消邀请」，没有认证表单，登录、改密及 `/me` 均为 0。两次点击「继续」均提示「暂时无法打开隐私确认，请重试。」邀请仍待处理，本轮未取得系统同意结果。[隐私配置包](../artifacts/validation/nfc-invite-20261203/usb/privacy-package.json) · [同意前](../artifacts/validation/nfc-invite-20261203/usb/A01-before.json) · [首次尝试](../artifacts/validation/nfc-invite-20261203/usb/A01-platform.json) · [重试](../artifacts/validation/nfc-invite-20261203/usb/A01-retry.json) |
| 固定预览交付 | **已恢复。** 使用修复后的源码、原预览签名和固定 CA 重建并安装同一预览包。恢复原 USB 18443 映射，在手机重新登录 `starward_preview`，从护照只读账号字段核对身份，再回到「启程」。首页可见的 4 张场次卡均匹配原预览库中该玩家的派发记录。[固定包](../artifacts/validation/nfc-invite-20261203/usb/fixed-package.json) · [手机账号核对](../artifacts/validation/nfc-invite-20261203/usb/fixed-identity.json) · [首页停驻](../artifacts/validation/nfc-invite-20261203/usb/fixed-home.json) |

首次真机取消时，密码与邀请入口已清除，预填账号仍在。已在页面的 `cancelInvite()` 中清空账号，沿用既有密码清理和邀请取消逻辑。修复后在同一设备重新注入，确认两个输入均为空、取消入口消失、登录 POST 为 0。[首次验收包](../artifacts/validation/nfc-invite-20261203/usb/initial-disposable-package.json) · [首次观察](../artifacts/validation/nfc-invite-20261203/usb/A11-initial.json) · [同机复测](../artifacts/validation/nfc-invite-20261203/usb/A11.json) · [页面实现](../entry/src/main/ets/pages/Index.ets)

修复后重跑 `scripts/hm.sh test`，逐例结果与前次原始报告逐字节相同，470 项通过，失败、错误、忽略均为 0。`scripts/hm.sh lint` 返回 0 错误、0 警告、1 条既有建议。[本轮测试摘要](../artifacts/validation/nfc-invite-20261203/usb/local-test-summary.json) · [逐例结果](../artifacts/validation/nfc-invite-20261203/hypium-results.txt) · [本轮 lint](../artifacts/validation/nfc-invite-20261203/usb/lint.json)

**执行方式。** 从本轮私有工程运行 `scripts/isolated-backend.mjs start` 与 `scripts/isolated-tls.mjs start`，复用本机 PocketBase 0.40.1 镜像。准备数据直接作用于新建数据库，只有玩家 HTTPS 代理可经 USB 访问。强制改密标志从同一数据库只读核对。各配置均先运行 `scripts/hm.sh build` 再核对 signed HAP，并以 `scripts/hm.sh run --skip-build` 安装。冷启动先对预览包执行 `aa force-stop`，前台注入直接使用该包的 `aa start -a EntryAbility -A ohos.want.action.viewData -U`。完整参数值仅经关闭回显的 HDC 输入传入。

UI 证据只保存核对过的节点名、类型、边界及值匹配结果。请求证据来自隔离玩家代理，区分用户登录、改密和页面前台回源。简报停留期间可以多次 GET；是否重复入栈按真机系统返回一次后的页面判断。含账号或密码的表单未截屏。

**收尾。** 一次性玩家已显式退出。停止专用 TLS 网关及 PocketBase 后，其反向映射、临时密钥、数据库和运行凭据均已清理。固定环境通过原 runner 的 `attach` 恢复，交付时服务运行正常。隔离验收、托管隐私和固定预览三份最终 HAP 的应用源码清单及两份 ABC 字节码相同，固定包使用自己的 CA。只读核对了手机上的 `com.sitkin.starward`，仍为 0.1.6，包更新时间早于本次验收。[一次性退出](../artifacts/validation/nfc-invite-20261203/usb/disposable-logout.json) · [TLS、请求计数与清理](../artifacts/validation/nfc-invite-20261203/usb/disposable-environment.json) · [固定预览交付核对](../artifacts/validation/nfc-invite-20261203/usb/handoff.json)

**L01～L07 线上及实体卡实测均待验。** 本轮没有刷实体卡。指定包和 Ability 的 URI 注入不经过系统对线上域名的选包，也不经过未安装到市场、安装后延迟链接、二维码落地或实体 NDEF 读回链路。这些项目由用户上线后使用正式包实测。

## 上一轮本地命令与证据

`scripts/hm.sh doctor` 返回 DevEco Studio 26.0.0.851、SDK 26.0.0.105（API 26）、DevEco CLI 1.3.0-stable、Node 24.14.1 和 hdc 3.2.0f，连接设备数为 0。依赖未变。测试和 lint 执行时设置 `STARWARD_VALIDATION_DIR=artifacts/validation/nfc-invite-20261203`。

| 顺序 | 命令 | 实际结果 |
| --- | --- | --- |
| 1 | `scripts/hm.sh build` | 退出码 0，主工程生成签名 debug HAP。 |
| 2 | `scripts/hm.sh test` | 退出码 0，Previewer/Hypium 全量 470 项通过，失败、错误、忽略均为 0。已核对逐例原始报告。[逐例结果](../artifacts/validation/nfc-invite-20261203/hypium-results.txt) · [本地摘要](../artifacts/validation/nfc-invite-20261203/local-test-summary.json) |
| 3 | `scripts/hm.sh lint` | 退出码 0，0 错误、0 警告、1 条建议。现有 `StarwardNarrativeLetter.ets` 第 231 行使用模糊效果，11 月 19 日记录已有同一条建议。[本次报告](../artifacts/validation/nfc-invite-20261203/lint.json) · [既有报告](../artifacts/validation/journey-unread-20261119/lint.json) |
| 4 | `git diff --check` | 退出码 0。 |

另从同一批源码在仓库的私有构建目录分别执行 `scripts/hm.sh build`，mock 和固定隔离预览均成功。两份预览包复用现有本机预览调试签名。逐一打开三个 HAP 核对最终 manifest，home 与 HTTPS skill 独立，两个受控域名均有精确的 `nfc/invite` 路径。三个包均无生产配置标记，测试向量未进入包内。

| 本地签名产物 | bundleName 与配置 | 字节数 | SHA-256 |
| --- | --- | ---: | --- |
| [主工程 debug HAP](../entry/build/default/outputs/default/entry-default-signed.hap) | `com.sitkin.starward`，本机隔离配置 | 33500786 | `3062d717d0934dfa6a6c9e1546f9aba58744fbb601558c68401503f93394db92` |
| [mock HAP](../artifacts/private/nfc-invite-20261203/mock/entry/build/default/outputs/default/entry-default-signed.hap) | `com.sitkin.starward.preview`，模拟响应 | 32140605 | `e46f55560914aaa27dd611bd27d4319e6e40f2edf90caef2522025e4cf5b17de` |
| [固定隔离预览 HAP](../artifacts/private/nfc-invite-20261203/preview/entry/build/default/outputs/default/entry-default-signed.hap) | `com.sitkin.starward.preview`，固定预览配置及 CA | 32140771 | `3d7f1ce29d26326729e37f20fb69811f4d5e49c3d65290c24f2394e5c1c9de16` |

## 上一轮本地用例结果

| 用例 | 本地实际覆盖 |
| --- | --- |
| P01–P06 | 74 项通过。直接导入共享向量的 10 个正例和 59 个反例，另有 5 项原生边界测试。覆盖两个正式域名和自定义 origin、逐字符往返、只解码一次、结构校验、非法 Unicode、密码与整条 URI 长度边界。[解析器测试](../entry/src/test/NfcInviteParser.test.ets) |
| A01–A03 | 首次隐私检查、明确拒绝或撤回、同意后短暂取不到确认状态、冷启动恢复及用户主动转登录。确认仅前台预填一次，等点击才发登录请求。 |
| A04–A06 | 同账号复用已有场次页。异账号等待桌面卡片与凭据清理。两类清理错误均保留错误页，登录前清理失败后也能手动重试。 |
| A07、A07b、A08 | 成功登录回填实际提交密码。恢复的待改密会话只预填一次卡中候选，允许手改。卡中临时密码跳过保险箱保存回调。成功改密后只消费一次目标。 |
| A09–A12 | 登录失败、编辑、重碰、不同卡、其他路由、迟到回调及撤销时保护当前输入与账号边界。改密响应丢失或已确认改密后凭据保存失败，受控重新登录只保留账号与场次。 |
| A13、A14 | 通过现有仓库读取未授权场次，模拟 403 后保留业务错误，写请求为 0。回归普通登录、登出、旧场次深链、Push 和桌面卡片，检验 NFC 对待消费路由的优先级。 |
| L04、L05 | 3 项本地用例通过。注入平台取链结果，验证隐私门禁、仅取一次、直接 Want 优先、撤回及迟到结果、空值、无效结果、异常和超时重碰提示。真实市场发放和系统缓存待验。 |
| L01–L03、L06、L07 | 未实测。前台和冷启动碰卡、未安装拉起市场、浏览器或二维码落地、实体 NDEF 写入及读回均需要设备或线上配置。 |

A 系列共 25 项。测试沿用实际 `SliceViewModel`、`HttpsGameRepository`、桌面卡片清理入口及 `NavPathStack`，传输、凭据存储和平台回调使用进程内测试替身。NFC 新增 102 项，原有 368 项回归通过。原始报告 SHA-256 为 `1733c3238d99360e9c7d9b4305c3fd6d11fa19fd9e9e321ca03514eb7dc83b80`。[协调层测试](../entry/src/test/NfcInviteCoordinator.test.ets)

## 变更文件

| 职责 | 文件 |
| --- | --- |
| 声明、冷启动与热启动入口 | [module.json5](../entry/src/main/module.json5)、[EntryAbility.ets](../entry/src/main/ets/entryability/EntryAbility.ets) |
| 协议、路由和系统能力 | [NfcInviteParser.ets](../entry/src/main/ets/platform/NfcInviteParser.ets)、[LaunchRoutes.ets](../entry/src/main/ets/platform/LaunchRoutes.ets)、[DeferredInviteLink.ets](../entry/src/main/ets/platform/DeferredInviteLink.ets)、[HostedPrivacy.ets](../entry/src/main/ets/platform/HostedPrivacy.ets) |
| 会话、表单和反馈 | [NfcInviteCoordinator.ets](../entry/src/main/ets/features/NfcInviteCoordinator.ets)、[SliceViewModel.ets](../entry/src/main/ets/features/SliceViewModel.ets)、[Index.ets](../entry/src/main/ets/pages/Index.ets)、[StarwardPrivacySheet.ets](../entry/src/main/ets/ui/StarwardPrivacySheet.ets)、[StarwardSessionStatus.ets](../entry/src/main/ets/ui/StarwardSessionStatus.ets) |
| 测试与虚拟数据 | [共享向量](../entry/src/test/fixtures/nfc-entry-v1.fixtures.json)、[NfcInviteParser.test.ets](../entry/src/test/NfcInviteParser.test.ets)、[NfcInviteCoordinator.test.ets](../entry/src/test/NfcInviteCoordinator.test.ets)、[List.test.ets](../entry/src/test/List.test.ets)、[Repository.test.ets](../entry/src/test/Repository.test.ets) |
| 协议、决策和证据 | [原生协议](nfc-entry-protocol.md)、[ADR-043](architecture-decisions.md#adr-043nfc-邀请跨认证门禁)、[验收矩阵](feature-acceptance-matrix.md)、本记录及上表链接的逐例报告、摘要、lint 报告。 |

## 平台差异与待验项

- 本机 API 26 SDK 将 `deferredLink.popDeferredLink()` 导出在 `@kit.AppLinkingKit`。托管隐私由 `@kit.AppGalleryKit` 提供。应用会在启动继续的同时最多等延迟链接 5 秒，超时后登录页提示再次碰卡。[华为延迟链接指南](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/applinking-deferredlink/)
- 本轮只读核对管理端工作区的 `src/game/nfc-entry.ts`，生成器和原生解析器均拒绝 C1 控制字符 U+0080～U+009F。[协议与向量](nfc-entry-protocol.md)
- USB 验收实测了隔离 HTTPS 登录、强制改密、场次读取和系统返回。生产密码保险箱、全面键盘适配及同数据视觉对照仍待各自专项验证。
- 两个正式域名已写入 HAP。两域的 `applinking.json` 与正式 HarmonyOS APP ID 的匹配、市场详情地址、签名发布和上架后延迟链接需部署后验证。落地网页及管理后台的 P07–P09 属对应项目范围。[App Linking 接入](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/app-linking-startupapp/)
