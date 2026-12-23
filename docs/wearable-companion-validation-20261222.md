# 腕上星环 · 2026-12-22

手机入口在「护照 → 设置 → 腕上星环」。手表独立安装后可打开纪念页。连接、佩戴、同步各有独立状态。已完成本地实现、手机真机与圆表模拟器分段验证，真实 WATCH 6 联调待验。[双端协议见 ADR-055](architecture-decisions.md#adr-055手机与智能穿戴共用协议)，[当前配置与回执见 ADR-056](architecture-decisions.md#adr-056穿戴档案与觉醒记录独立维护)。

## 2026-12-23 后台发布

[纪念日](https://vae.sitkin.top/milestones)与[腕上星环](https://vae.sitkin.top/wearable)管理页均已上线。后台支持按玩家配置多个日期、公历与农历年度倒数、腕上图标和配色。玩家自建日期、照片和样式继续保存在手机。正式环境只核验健康、权限边界、结构和网页资源，保存回读使用隔离环境。

鸿蒙源码 `8f01c44` 已推送。手机和手表安装包未随后台分发。华为穿戴权限和真表通信仍需单独验收。下方保留各阶段验证时的发布状态。[后端迁移与管理网页发布记录](https://github.com/sitkinYip/sitkin-pb-backend-management/blob/09fb81c216f6e11898861eb44f893ad0d6ea18c6/docs/milestones-deployment-20261223.md)

## 腕上多场景图标

[离线试配](../artifacts/private/watch-icons/Icons.html) · [圆表截图](../artifacts/private/watch-icons/Overview.png) · [模拟器实录](../artifacts/private/watch-icons/Icons.mp4) · [档案编辑](../artifacts/private/watch-icons/Profile.png) · [剧情编辑](../artifacts/private/watch-icons/Story.png) · [ADR-059](architecture-decisions.md#adr-059腕上多场景图标)

在「腕上星环 → 腕上档案」按玩家选择纪念页、默认雷达、任务雷达、待佩戴、同步、回到手机和经验图标。「剧情内容」仍按篇设置。星罗盘、流星、行星、星笺、晶石、花信与原有四款共用图形库。无需为旧档案填值。纪念页有日期时保留天数，经验脉冲保留数值，待佩戴、同步和回到手机依次继承，任务可覆盖默认雷达。

本轮使用 API 26、466 × 466 圆表模拟器、调试场景和隔离的临时 PocketBase。将 `STARWARD_VALIDATION_DIR` 设为 `$PWD/artifacts/private/watch-icons` 后运行以下命令。截图与日志为本地验收材料。

| 范围 | 复现及结果 |
| --- | --- |
| 构建与静态检查 | `scripts/hm.sh wear-app` 构建双端调试 APP。运行 `scripts/hm.sh lint`，CLI 报告 0 错误、0 警告，手机端保留两条性能建议。穿戴与共享模块的摘要均显示 `filesChecked=0`，不以该摘要推断扫描覆盖率。见 `native-final.log`、`lint-final.log`。 |
| 协议及显示 | `scripts/hm.sh test` 的 [Hypium 结果](../artifacts/private/watch-icons/local-test-summary.json) 为 871 项通过、失败及忽略均为 0。覆盖旧表消息裁剪、重新连接、清空与回退、任务覆盖、未知图标和场景切换。见 `test2.log`。 |
| 安装与画面 | `scripts/hm.sh wear-preview radar compass` 在本机穿戴模拟器安装并启动调试签名包，见 `install.log`。可再传 `home comet empty`、`ready bloom`、`pulse gem` 或 `finale letter 68DEC7`。在 `frames/` 留存十款雷达与剧情、无图标及其他状态。核对数字、标题和按钮间距。22 秒实录由调试参数依次触发七个场景，包含罗盘摆动和经验脉冲。 |
| 预览及编辑 | 隔离管理端执行 `node tests/run-wearable-browser.mjs`，验证保存、重开、任务继承和覆盖、剧情配色、清空、只读、减少动画及 1440 / 1200 / 1024 / 390 像素布局。对应仓库的 `artifacts/private/watch-icons/web6/` 留有截图。独立试配页在 1264、390 像素下逐一切换八种显示状态和十款图标，断网可用。表端与后台共用绘图源码，系统字体和原生弧形按钮轮廓有细微差异。 |
| 后端与契约 | 管理仓库执行 `node --test --test-concurrency=4 backend/tests/*.test.mjs` 通过 244 项，`pnpm test:admin` 通过 235 项，`pnpm check:contracts`、`pnpm build`、图形同步检查均成功。临时库与鸿蒙解码器覆盖按玩家与任务读取、非法值、清除及持久化回读。 |

本轮尚未发布。真实 WATCH 6 的手机通信、佩戴传感器、系统减少动画开关及耗电待验。后续两节保留增量开发时的截图和选项范围。

## 剧情共振外环配色

[离线试配](../artifacts/private/watch-halo/Halo.html) · [模拟器配色对照](../artifacts/private/watch-halo/Compare.png) · [ADR-058](architecture-decisions.md#adr-058剧情外环颜色按篇选配)

「剧情内容 → 新建或编辑草稿 → 腕上外环颜色」可选自动、预设色和调色板，支持六位十六进制 RGB 色值。星环、心意、星月、双环默认分别为冰蓝、柔粉、淡紫和浅香槟。无图标和指定色时沿用旧金环。颜色只作用于共振页的外环，其他页面和原有呼吸节奏保持不变。

| 复核 | 记录 |
| --- | --- |
| 原生构建 | `scripts/hm.sh wear-app` 成功。[Hypium](../artifacts/private/watch-halo/local-test-summary.json) 867 项通过，0 失败和忽略。`scripts/hm.sh lint` 0 错误、0 警告，手机保留原有两项性能建议。构建、测试与静态检查日志在 `artifacts/private/watch-halo/`。 |
| 安装与圆表 | API 26 穿戴模拟器安装调试包。用 `scripts/hm.sh wear-preview finale rings 68DEC7` 查看薄荷绿，省略色值为自动，图标可传 `none`。对照关闭动效的 466 × 466 截图，双环在三种自定义色和自动之间切换，中心 296 × 296 区域像素一致。恢复自动、非法色回退与双环初始截图一致。 |
| 管理端 | 1440 像素宽实测六位色值输入、换图保色、纯文字指定色、保存重开、恢复自动及已发布只读。390 像素宽实测预设色切换和预览。浏览器测试先检查共享图形源码一致。离线试配页复用配置组件，桌面和窄屏均核对色值输入与重置。 |
| 隔离服务和兼容 | 后端 244 项、管理端 235 项通过。真实临时 PocketBase 存取及鸿蒙解码器核验大写归一化、缺省、非法值和短句清空。手机端通过模拟传输测试能力声明、同句换色、退出和迟到消息。旧版状态包保留。 |

以上是本地验证，未向生产发布。实际 WATCH 6 连接和设备呈色仍待华为审批后核验。前一轮的[星轨与图标记录](#品牌星轨与剧情图标)保留当时的金环画面，外环颜色以本轮为准。

## 品牌星轨与剧情图标

[交互对照](../artifacts/private/watch-orbit/Orbit.html) · [截图总览](../artifacts/private/watch-orbit/Overview.png) · [模拟器实录](../artifacts/private/watch-orbit/Orbit.mp4) · [ADR-057](architecture-decisions.md#adr-057腕上图形共用与共振图标兼容)

本次检查使用 API 26 穿戴模拟器的 466 × 466 圆屏、调试样例和本机隔离管理端。正式后台尚未发布本次变更。开发者权限获批后的 WATCH 6 佩戴检测、双端传输、耗电与系统设置切换需要另验。

| 检查 | 结果 |
| --- | --- |
| 业务与协议 | `scripts/hm.sh test` 的 [Hypium 汇总](../artifacts/private/watch-orbit/local-test-summary.json)为 865 项通过，失败和忽略均为 0。包含同句换图、退出与换号、旧对端和畸形数据。表端声明支持后才附带图标。 |
| 构建与静态检查 | `scripts/hm.sh wear-app` 构建成功。调试包经 `scripts/hm.sh wear-preview radar aurora` 安装并启动。`scripts/hm.sh lint` 报告 0 错误和 0 警告，手机保留两项性能建议。CLI 的 `filesChecked` 统计结果里的文件名。单独复制检查配置并临时启用数字字面量提示，确认本轮改动的手表和共用模块文件均出现在报告中。项目规则保持原样。日志在本机 `artifacts/private/watch-orbit/` 的 `build4.log`、`install4.log`、`lint4.log`、`probe-*.json`、`test4.log`。 |
| 视觉与可读性 | 管理端以 233 CSS 像素、2 倍密度预览，对照 233 vp 圆表。实际核对冰蓝、极光绿、紫晶、鎏金，8 字雷达、无日期和 520 天纪念页。星尖直立，后半轨被星体遮挡，前半轨跨过星体下部。系统字体与手表内置宋体的字形和字重略有差异。 |
| 共振 | 纯文字的中心 280 × 126 区域与旧截图逐像素一致，光圈亮度随时间变化。星环、心意、星月、双环均已显示。16 个汉字示例在两端均为 8 字两行。后台在 1440 像素宽度验证新建、切换、保存回读、清除、发布后只读，在 390 像素宽度复核长句和布局无横向溢出。 |
| 动效与交互 | 实录约 24 秒，覆盖 6 秒星轨循环、点按模拟佩戴、同步、等待手机和五种共振。手表调试参数 `wearStill=on` 下间隔 2.2 秒的雷达帧一致。浏览器切换减少动效后画布复原并静止。实录没有使用真实手表、手机投递或远端玩家数据。 |

复查时先在本机启动唯一一台穿戴模拟器。用 `scripts/hm.sh wear-preview home empty` 查看无日期状态，去掉 `empty` 显示 520 天。用 `scripts/hm.sh wear-preview radar amethyst` 切换雷达，配色可换成 `idle`、`aurora`、`gold`。用 `scripts/hm.sh wear-preview finale` 查看原文案，追加 `orbit`、`heart`、`moon` 或 `rings` 查看图标。样例仅适用于模拟器调试包。

## 申请材料

### 2026-12-23 复审

华为开发者联盟完成受理，产品列表中「赴星之约」的服务状态为「开通待审核」，更新时间为 2026-12-23 15:34:09。申请用于开发及邀请测试，期限为 2026-12-23 至 2027-06-22，实际以华为核准为准。未获批前不能认定正式包已开通。

- 正式包名、智能穿戴设备、开发同名手表端的选择不变。只勾选「设备基础信息」，保留前台手机调用 `startRemoteApp` 和 P2P。已取消「消息通知」，未勾选「拉起对端应用」。拉起失败由手机提示用户手动打开表端并重连。
- 自建日期和选择只存手机，手表直连服务器无法获取。手机需要在前台核对当前玩家并实际展示来信，服务端收件无法替代展示确认。未收到确认时表端显示「回到手机」并保留待办。恢复、重试和去重策略见 [ADR-055](architecture-decisions.md#adr-055手机与智能穿戴共用协议)。
- 两个附件均已替换。提交前页面分别显示「上传成功」。本机 `artifacts/private/wear-reapply-20261223/outputs/wear-reapply-20261223/` 保存同版文件。权限表有四张工作表、九张截图，新增「手机未活跃时的处理」。授权路径表有两张工作表、三张截图。两表都写明有效期。手机图来自隔离预览，手表图来自 API 26 模拟器。未提交用户照片、登录凭据或安装包。
- [构建、回归及模拟器记录](native-build-research.md#2026-12-23-穿戴服务复审)。获批后须由同包同签名的手机与真表核对冷启动、发信失败、手机退出及恢复确认。

### 2026-12-22 首次申请（已驳回）

首次提交后，华为要求收窄权限、说明联网替代方案的限制、补充手机未活跃时的处理与截图，并写明开发测试期限。以下仅保留首版申请记录。

- 应用为 `com.sitkin.starward`，设备选择「鸿蒙智能穿戴设备」，开发对应的穿戴应用选择「是」。
- 按[个人开发者申请说明](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/wearengine_apply)申报「设备基础信息」和「消息通知」。依照[手机侧应用间通信指南](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/p2p_communication)，手机启动手表应用使用设备基础信息权限。控制台另列的「拉起对端应用」在申请样例中对应手表拉起手机侧服务，未勾选。通知仅用于用户手动同步且拉起失败时提示打开手表应用。
- 通过华为采购硬件和与华为品牌联合推广两项均填「否」。用户主动开启后请求系统蓝牙权限。表端本地判断佩戴，未申请 Wear Engine 用户状态权限。
- 本机私有目录 `artifacts/private/wear-engine-application/` 保留提交版本。「申请数据权限及使用说明.xlsx」含三张工作表和九张图，594,530 字节。「用户授权路径说明.xlsx」含两张工作表和三张图，5,694,295 字节。提交前控制台分别显示上传成功。

## 附近设备授权与重试

手机端 `WearSettings` 跳过开关回落产生的重复事件。`WearCompanionViewModel` 根据当前权限和玩家联动偏好恢复开关，拒绝时保留行内提示。`BluetoothWatchDiscovery` 依照[官方再次申请授权指南](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/request-user-authorization-second)选择系统弹窗。固定 SDK 26 的 `getSelfPermissionStatus`、`requestPermissionsFromUser`、`requestPermissionOnSetting` 分别从 API 20、9、12 可用，均属 `SystemCapability.Security.AccessToken`。只申请清单中已有的 `ohos.permission.ACCESS_BLUETOOTH`。主动点击一次最多申请一次。回到前台只复核权限。

| 核验 | 结果 |
| --- | --- |
| 复现与修复 | 全新 API 26 平板模拟器以手机兼容窗口运行隔离组件测试，使用真实系统授权和本机偏好，替代手表可用性判断、传输与业务数据。修复前[拒绝后红字消失](../artifacts/private/wear-permission/prior-deny.png)，再点开关无弹窗。修复后[首次点击申请](../artifacts/private/wear-permission/new-first.png)，拒绝 6 秒后仍可见[红字和关闭的开关](../artifacts/private/wear-permission/new-first-denied.png)。同宽对照确认红字完整、重试入口可用，未新增动效。 |
| 重试 | 再点开关或「开启穿戴授权」均出现[系统权限设置](../artifacts/private/wear-permission/new-retry.png)。返回取消、再次拒绝及关闭后重开面板，警告均保留。选择允许后[开关开启并进入连接流程](../artifacts/private/wear-permission/granted.png)。临时模拟器已清理。 |
| 已授权真机 | 核对调试签名预览包、固定 HTTPS 和 CA。恢复 USB 映射及 `starward_preview`。保留手机原授权，实点关闭再开启，无重复弹窗，回到[原开启状态](../artifacts/private/wear-permission/authorized.png)。旧预览服务仍显示档案未启用。未在真机撤销权限。 |
| 测试与构建 | 在仓库根设置 `export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/wear-permission"` 后执行 `scripts/hm.sh test` 和 `scripts/hm.sh lint`。[863 项全部通过](../artifacts/private/wear-permission/local-test-summary.json)，含拒绝回落、重复点击、撤销后恢复、系统调用异常和换号迟到。三模块 0 错误、0 警告、两项既有性能建议。固定私有预览工程执行 `scripts/hm.sh build` 及 `scripts/hm.sh run --skip-build`，安装启动成功。 |

## 运营配置

后台「腕上星环」按玩家分为「腕上档案」和「觉醒管理」。前者提供圆表内容预览，后者负责排期、撤销与历史。档案保存在 `game_wearable_profiles`，每次活动在 `game_wearable_activations` 单独记录。首次读取使用默认值，不创建档案或活动。手机仍需玩家主动开启联动并授权蓝牙。

| 项目 | 默认行为 | 可调整范围 |
| --- | --- | --- |
| 纪念页 | 静态星环，显示当前头衔 | 初版未来日期暂不计数。[独立纪念日版本](native-build-research.md#2026-12-23-纪念日与桌面卡片)按北京时间自然日提前倒数，纪念日当天为第 1 天。副标题可改为最多 8 字的纪念日名称或隐藏。 |
| 旅程雷达 | 短语为空，隐藏雷达 | 冰蓝、极光绿、紫晶、鎏金，短语最多 8 字。每位玩家最多 32 条任务覆盖，留空只隐藏当前任务的雷达。退出任务恢复档案默认值。 |
| 觉醒 | 无活动。配置后佩戴 8 秒自动同步，也可点按 | 设为 0 仅点按，或 3 至 30 秒。选择已发布且受众匹配的定向沉浸信，可配置起止时间及读信后任务。音频沿用原信件。 |
| 反馈 | 开启经验脉冲、剧情共振及触感。经验显示 1.8 秒 | 三项分别可关闭，经验时长 800 至 4000 毫秒。经验取自服务端答题回执。系统触感和减少动画设置优先。 |
| 剧情 | 没有共振短句时不发送终章 | 在「剧情内容」填写最多 16 字的腕上共振短句，可选星环、心意、星月、双环。默认无图标。仅随用户有权阅读的剧情返回，退出时清除。 |

### 生效与异常

- 新协议首次交付需要更新后端、管理端、手机和手表。随后表内配置随同步更新。新增原生页面、手势、系统权限或协议行为仍需发布支持它们的客户端。
- 手机在已开启、已授权且处于前台时回源。回到前台、手动同步、切换任务会重新读取。通常每 5 分钟检查一次，已知的活动和信件起止时间可缩短等待，最短 5 秒。蓝牙断开时无法立即更新或擦除表端离线内容。
- 版本、账号和启用状态必须匹配。未知可选字段忽略，非法可选值局部回退。档案停用时下次同步清空表端快照。缺少接口或格式不兼容时停止使用旧目标，并保留未确认的展示回执。原型的 [扩展字段样例](wearable_companion_v1.json) 仅供追溯，当前客户端不读取它，无需下发。
- 同一玩家的未完成活动不允许时间重叠。佩戴事件只回传活动键，手机领取前由服务端复核受众、频次、时间和任务。一次领取保留 120 秒，手机最多等候 90 秒展示。封面实际出现后才确认展示，关闭和点击仍走原有信件回执。网络中断时在当前账号保存待补交回执。另一端在租期过后重新领取或清除本机数据会影响去重，撤销也无法收回已经送达的内容。

## 独立配置验收

本轮在隔离环境中完成，未部署生产。证据链接指向本机忽略目录。

| 验证 | 范围与结果 |
| --- | --- |
| 客户端 | [Hypium 汇总](../artifacts/private/wear-domain/local-test-summary.json) 共 860 项通过，失败和忽略均为 0。[三模块静态检查](../artifacts/private/wear-domain/verified-lint.log) 均为 0 错误、0 警告，手机保留两项既有性能建议。[双端调试 APP 构建](../artifacts/private/wear-domain/verified-app.log) 成功。 |
| 数据与管理端 | 测试库升级只新增两张私有空表和索引。验证并发领取、版本冲突、重试、过期、归档、停用、换号与撤销。真实 PocketBase 返回的配置、定向信与回执通过鸿蒙解码器校验。管理端隔离浏览器验证档案保存回读、0 秒手动模式、活动创建撤销，检查 1440 和 390 像素视口。 |
| 手机与隔离 HTTPS | 使用临时真实 PocketBase、独立账号和手机真机，模拟手表通信与蓝牙。确认纪念日、任务雷达、3 秒同步、1.3 秒经验和禁用触感的配置下发。收藏页收到模拟佩戴消息后[展示沉浸信](../artifacts/private/wear-domain/exp/direct.png)，关闭后[回到收藏页](../artifacts/private/wear-domain/exp/return.png)。重复事件未重复弹信。[请求记录](../artifacts/private/wear-domain/exp/result.json)中领取、展示确认、关闭、媒体和音频各一次。未验证实际听感及手表物理效果。 |
| 固定预览恢复 | 已停用临时库，恢复原 USB 映射和无模拟通信的 `com.sitkin.starward.preview`。核对 `starward_preview` 及[腕上星环面板](../artifacts/private/wear-domain/restored.png)。固定环境沿用旧后端，显示「当前环境尚未启用腕上档案」。未迁移其数据库。 |
| 待验 | 华为服务审批、真实 WATCH 6 配对通信、佩戴传感器、触感、表冠、锁屏恢复和正式分发。下方原型模拟器结果仅覆盖当时的默认流程。 |

## 本地复现

使用 DevEco Studio 26.0.0.851、SDK 26.0.0.105、Node 24.14.1、ohpm 26.0.0.630、DevEco CLI 1.3.0-stable、hdc 3.2.0f。已有的根 `build-profile.json5` 只补齐样例中的两个模块，保留现有本机签名，不提交该文件。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/wear-domain"
scripts/hm.sh doctor
scripts/hm.sh install
scripts/hm.sh test
scripts/hm.sh lint
scripts/hm.sh build
scripts/hm.sh wear-build
scripts/hm.sh wear-app
python3 scripts/test-invite-package.py
```

在已启动的单台本地 wearable 模拟器上执行 `scripts/hm.sh wear-preview waiting`。可选 `waiting`、`ready`、`pending`、`home`、`pulse`、`radar`、`finale`。命令会安装调试包。仅调试包且设备型号为 emulator 时接受样例参数，模拟期间不读写真实配对数据。点击待佩戴页中心模拟佩戴。实际设备只由本地传感器激活。关闭模拟器后再向手机安装预览包。

私有预览工程须同时把穿戴模块的 `wearEngineRemoteAppNameList` 设置为 `com.sitkin.starward.preview`。手机和手表从本端安装包的签名信息读取同签名对端指纹，不在源码记录指纹。手机调用[手机发起应用间通信](https://developer.huawei.com/consumer/cn/doc/harmonyos-Guides/p2p_communication/)的包名重载。签名相同是这里的设计前提，实际分发后仍要核对两端身份。

### 打包边界

默认候选快照维持手机单包。显式 `--wearable` 同时包含两端。以下为本地构建演练，用工程原始版本号，未指定下次发布版本。

```sh
python3 scripts/prepare-invite-candidate.py --wearable --version-name 0.1.0 --version-code 1
# 在返回的私有 project 目录中执行
scripts/hm.sh install
scripts/hm.sh wear-invite
```

`wear-invite` 只构建未签名的 release 快照。实际获得签名包以后，原有 `scripts/verify-invite-package.py` 也需加 `--wearable`，对两端清单、权限、文件、编译内容和签名身份作核对。不要用本次调试包或演练版本上传。

## 原型阶段的验证记录

本段来自早期扩展字段原型。当前档案与回执以「独立配置验收」为准。下列本机链接位于忽略目录 `artifacts/private/wear-validation/`。原始日志和签名产物不随仓库分发。

| 项目 | 结果 |
| --- | --- |
| Hypium | [结果汇总](../artifacts/private/wear-validation/local-test-summary.json) 与 `entry/.test/default/intermediates/test/coverage_data/test_result.txt` 一致。853 项通过，失败、错误、忽略均为 0。WearCompanion、WearLink 各 7 项，覆盖双向九类消息、4 KiB 边界、日期、方向、撤回、重发、换号、任务覆盖及文案。私有副本反转账号判断后，跨账号回执用例如期失败，恢复后全量通过。 |
| 静态检查 | `lint.json`、`lint-wear_common.json`、`lint-wearable.json` 均为 0 错误、0 警告。手机保留两项既有模糊效果性能建议。编译器另有旧接口弃用等提示。 |
| 构建与验签 | 手机 HAP、手表 HAP、双端 APP 调试构建成功。使用 SDK hap-sign-tool 校验两套调试产物和 Profile，分别核对包名、设备类型、组内证书一致、表端对端配置一致。手机真机仅安装预览包。单独实构手机与双端未签名 release 并解包检查，手表只有 VIBRATE 权限，未带隔离配置或模拟器终章文案。打包边界测试 17 项通过。 |
| 手机实机 | 独立预览签名、固定 HTTPS 和 CA。冷启动未请求蓝牙。检查[浅色设置](../artifacts/private/wear-validation/settings.png)、[浅色面板](../artifacts/private/wear-validation/sheet.png)、[深色设置](../artifacts/private/wear-validation/dark-settings.png)、[深色面板](../artifacts/private/wear-validation/dark-sheet.png)。点按授权后显示[系统授权框](../artifacts/private/wear-validation/permission.png)，选择[拒绝](../artifacts/private/wear-validation/denied.png)后开关关闭，保留授权入口。未在手机授予蓝牙权限。 |
| 真机与隔离 HTTPS | 在临时 PocketBase 内存库创建专用测试玩家、定向有声沉浸信及原型扩展字段，走预览、下发、资料和任务读取。确认首页自动列表为空。私有测试包用模拟通信适配器代替手表，手机从收藏页接收佩戴事件，[原页全屏打开](../artifacts/private/wear-validation/exp/wear-direct.png)，动画与音频资源各返回一次 200。展示后才回执，关闭后[回到收藏页](../artifacts/private/wear-validation/exp/wear-return.png)。重复同一事件只补发确认，[记录](../artifacts/private/wear-validation/exp/result.json)显示定向读取一次、关闭回执一次，数据库计数为 1。未核实际听感。 |
| 恢复 | 已退出一次性账号、恢复固定 USB 映射、停止临时库与模拟器。重装无模拟适配器的固定预览包，核对 `starward_preview` 及[腕上星环面板](../artifacts/private/wear-validation/restored.png)。 |
| 圆表 | API 26 原生模拟器 466 × 466。UiTest 核对佩戴后点按弧形按钮、单独等待 8 秒自动同步，两者均到「回到手机」。经验浮层约 1.8 秒后恢复，点按纪念页切至雷达。下方为调试样例。 |

| 待佩戴 | 已佩戴 | 等待手机 | 经验反馈 |
| --- | --- | --- | --- |
| ![待佩戴](../artifacts/private/wear-validation/waiting.png) | ![已佩戴](../artifacts/private/wear-validation/ready.png) | ![待确认](../artifacts/private/wear-validation/pending.png) | ![经验](../artifacts/private/wear-validation/pulse.png) |

| 日常纪念 | 雷达 | 终章 |
| --- | --- | --- |
| ![纪念](../artifacts/private/wear-validation/home.png) | ![雷达](../artifacts/private/wear-validation/radar.png) | ![终章](../artifacts/private/wear-validation/finale.png) |

## 真表联调清单

需先核实 Wear Engine 开通及两端安装情况。临时库、模拟器和单元测试均不能证明下列行为。

1. 智能手表开机、蓝牙重连、对端未安装、拉起失败后手机提示和手动重试。盒中静置不触发，已戴好再开应用能读取首帧。
2. 首次佩戴点亮星环，检查振感、减少动画、表冠调整、圆屏边缘与授权撤销。手机收藏页收信后核对声音及原位置返回。
3. 手机锁屏、双端进程重启、网络失败后回前台。测量从回前台到可见信件的延时，目标 0.2 秒尚无实测。多次佩戴、重复回执、同键换号均不串信。
4. 手机答对的真实正经验变化触发表端短震与数字，待同步或终章时不打断。
5. 已授权的剧情进入与退出、任务切换、终章三次心跳节拍、媒体中断后恢复。
6. 断开蓝牙后重启手表，检查本地纪念日跨中国时区午夜、头衔和已完成键。断线时手机无法即时擦除手表离线资料，需核对重连及换号后的替换结果。检查服务端展示记录、待补交回执、过期重新领取与原有信件频控。

尚未进行发行签名、AGC 上传、邀请分发和生产联调。
