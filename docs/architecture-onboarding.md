# Starward 架构上手指南

从 `Index.ets` 找到 `AppShellCoordinator` 和 `createAppSessionViewModel()`，了解应用壳如何装配会话。再沿着 `AssignmentDestination`、`GameplayPage`、`GameplayViewModel` 追到 `GameRepository`，走通从启程选择场次到答题的一条链路。[Index.ets](../entry/src/main/ets/pages/Index.ets)

## 目录地图

应用源码位于 `entry/src/main/ets/`，按下面的入口查找。

| 目录 | 从哪里读起 | 职责 |
| --- | --- | --- |
| `pages/` | `Index.ets` | 根 UI、原生 `Navigation`、页签及根层覆盖层。 |
| `app/` | `AppShellCoordinator`、`AppNavigationCoordinator` | 装配会话、偏好与生命周期，处理导航、权限、系统来信提示和外部入口。 |
| `business/` | `Models.ets`、`AssignmentState.ets`、`GameRepository.ets` | 领域模型、场次状态、Repository 契约与客户端纯规则。 |
| `data/` | `HttpsGameRepository.ets`、`GameplayDecoder.ets`、`JsonReader.ets` | Repository 实现、HTTP 请求组装、凭据流程、DTO 校验与领域转换。 |
| `features/` | `AppSessionViewModel.ets`、`createAppSessionViewModel.ets`、`GameplayPage.ets`、`GameplayViewModel.ets` | V2 会话与答题入口、各功能目的页和 ViewModel。 |
| `features/gameplay/` | `GameplayPageCoordinator`、`GameplayOverlayGate` | 答题装配、草稿、判题提交、题卡投影、滚动、演出和媒体生命周期。 |
| `features/gameplay/ui/` | `StarwardAnswerDock`、`StarwardQuestionSwiper` | 作答栏、选项、题目导航、线索归档、判题反馈与答题演出。 |
| `features/lobby/` | `LobbyPage`、`AssignmentDestination`、`StarwardLobbyHeader` | 启程列表与聚合同步、场次简介、入场到答题的导航衔接。 |
| `features/mailbox/` | `JourneyInboxPane`、`MailboxArchivePane` | 来信三频道分区。归档续载直接读可观察 feed，线索阅读由 `MailboxClueReading` 处理，`StarLettersPage` 挂载阅读弹层。 |
| `features/narrative/` | `StarwardNarrativeLetter`、`StarwardBlessExperience` | 信纸入口、分页与祝福演出。 |
| `features/narrative/letter/` | `NarrativeLetterController`、`NarrativeLetterReader` | 信纸阅读状态、音频控制、纸面布局与局部组件。 |
| `features/passport/` | `PassportAccountView`、`ProfileDraftCoordinator`、`StarwardAvatarCrop` | 护照的会话展示、资料草稿、头像裁剪和账户安全流程。 |
| `features/session/` | `AuthPage`、`AccountScoped`、`StarwardSessionStatus` | 认证表单、账号作用域、会话状态展示和失效处理。 |
| `features/widgets/` | `WidgetRouteResolver` | 从桌面卡片目标解析出可交给应用门禁的路由。 |
| `platform/` | `AppEnvironment.ets` | 读取并校验打包环境，供公开产物扫描器按固定路径检查。 |
| `platform/network/` | `HttpTransport`、`ProductionTransport`、`RemoteMediaTarget` | HTTP 和 TLS、请求标识、远端资源及外链目标。 |
| `platform/storage/` | `AssetCredentialStore`、`ScopedPreferences` | 系统凭据、账号偏好及浮标位置持久化。 |
| `platform/media/` | `QuestionImageLoader`、`AvatarEditor`、`QuestBgmPlayer` | 图片加载和缓存、头像处理、视频、信纸音频及配乐。 |
| `platform/push/` | `HarmonyPush` | 系统 Push 接入。 |
| `platform/widget/` | `WidgetForms`、`WidgetStore` | 表单更新与账号关联的卡片摘要存储。 |
| `platform/routing/` | `LaunchRoutes`、`NfcInviteParser`、`ArkWebMinigameBridge` | 启动路由、邀请链接和 ArkWeb 桥接。 |
| `platform/window/` | `AppLifecycle`、`AppTheme`、`WindowMetrics` | 前后台、日夜主题、沉浸窗口、握姿、触感和安装版本。 |
| `ui/core/` | `StarwardRadii`、`StarwardMotion`、`SafeAreaInsets` | 共享设计参数、动效、避让、反馈、格式化与文案。 |
| `ui/media/` | `ManagedQuestionImage`、`StarwardRichMediaHost`、`StarwardBgmControl` | 共享图片、视频、富文本、头像和配乐控件。 |
| `ui/primitives/` | `StarwardGlassCard`、`StarwardTabs`、`StarwardRefresh` | 共享容器、表单、导航、弹层、反馈状态和浮标。 |
| `widget/` | `JourneyWidget`、`pages/JourneyCard.ets` | Form Kit 使用的卡片视图和可持久化摘要展示。 |
| `jsapi/` | `DefaultMinigameJsapi`、`JsapiRegistry` | 小游戏的协议编解码、注册、分发与宿主能力接口，由 `platform/routing/ArkWebMinigameBridge.ets` 接到会话端口。 |
| `entryability/`、`entryformability/` | `EntryAbility.ets`、`EntryFormAbility.ets` | 模块清单对应的 Stage 窗口与表单进程入口。 |
| `entrybackupability/` | 预留目录 | 备份 Ability 的目录位置。 |

`entry/src/main/resources/` 保存深浅语义资源、品牌资产和编译所需的资源，`AppScope/` 保存应用级清单及资源。`entry/src/test/` 的 `List.test.ets` 注册 Hypium 单测，`fixtures/` 保存测试输入。`scripts/` 提供构建与设备验收入口，`docs/` 保存设计、ADR 和逐状态证据。

## 一次请求怎么走

```mermaid
flowchart LR
    Entry["Ability、Push、卡片点击或深链"] --> Shell["Index 与 app 导航门禁"]
    Shell --> Page["功能页面与原生 UI"]
    Page -->|"用户意图"| VM["V2 ViewModel 与功能协调器"]
    VM --> Rules["business 领域规则与 Repository 接口"]
    Rules -.->|"由 data 实现"| Data["data Repository 与 DTO 校验"]
    Data --> Platform["platform HTTPS 与系统适配"]
    Platform <-->|"权威快照和回执"| Server["PocketBase 后端"]
    Data -->|"已校验数据"| VM
    VM -->|"可观察状态"| Page
```

页面渲染状态并转发意图。ViewModel 持有可观察的页面事实，协调器处理请求、并发和前后台生命周期。Repository 将服务端 DTO 转为领域对象，系统 API 由 Platform 适配。判题、准入、进度和已读由服务端决定。入场或答题重试复用原账号、请求标识和请求体，改密由用户重新操作。路由有目标也要按顺序检查隐私、认证、强制改密、目标权限和有效性。

## ArkUI V2 工程约定

1. **把状态放在能决定其生命周期的位置。** 纯显示和焦点等局部交互放 `@Local`，业务快照和流程放 ViewModel 的 `@Trace` 字段，经 `@Param` 注入原实例，派生值用 `@Computed`。Builder 直接读可观察路径。普通 DTO 列表的 key 需要覆盖卡片显示及回调依赖的字段，见 [MailboxKeys.ets](../entry/src/main/ets/features/mailbox/MailboxKeys.ets)。原生 `Refresh` 的手势忙碌标记由封装持有，ViewModel 独立控制业务并发。
2. **`@Monitor` 每一段都要可观察。** 例如 `journey.entries` 的 `journey` 是 `@Param`，`entries` 是 `@Trace`。路径上用 `@Local`、`@Param`、`@Trace` 或 `@Computed`。窗口值和普通协调器状态需要监听时，先同步到 V2 可观察输入，再监听派生信号。
3. **Builder 回调委托给命名的 `@Builder`。** 传给 `@BuilderParam` 或 `CustomDialogOptions.builder` 的箭头函数只调用对应的 Builder 方法。自定义 `@ComponentV2` 构造写在这个 Builder 内，便于 ArkUI 编译器识别布局和生命周期。
4. **让每个 `bindContentCover` 有独立的原生锚点。** 查看器状态可收口在 `StarwardRichMediaHost`，图片与视频仍各自挂载。关闭回调捕获当次会话 ID。按实际窗口和避让区计算内容高度，背景可延伸至透明系统栏。
5. **`StarwardAnswerDock` 的装饰层透传触摸。** 边缘高光等纯装饰用 `HitTestMode.None`。修改覆盖结构后，同时检查真机键盘收起和展开时的主操作、选择和系统手势区域。动效遵循系统减少动画设置。
6. **异步结果跟随账号代次。** 网络、图片、导航和平台回调都要验证发起时的 owner 仍有效。退出时清理该账号的请求、媒体引用、凭据、路由与卡片摘要。Push 和卡片目标进入应用门禁，展示事实从后端同步。

## 新增页面或功能

1. 在 `features/<domain>/` 放页面、专用组件与流程，用既有 ViewModel 或功能协调器提供 UI 所需状态，接入 `app/` 的原生导航和门禁。先找同类页面的首次加载、已有数据失败、局部重试、返回和切号处理。
2. 契约及纯业务判断放 `business/`，DTO 转换和 HTTP Repository 实现放 `data/`，Kit 适配按能力放 `platform/<capability>/`。共享设计参数与反馈工具放 `ui/core/`，媒体封装放 `ui/media/`，跨功能的原生组件放 `ui/primitives/`。
3. 实施前更新逐状态验收表，改变架构边界时补 ADR。新增 Hypium 套件在 `entry/src/test/List.test.ets` 注册。宿主机运行 `scripts/hm.sh build && scripts/hm.sh lint && scripts/hm.sh test`，查看实际 Lint 和 Hypium 报告以及非零用例数。
4. 交互切片使用独立预览包、隔离 HTTPS 和 USB 直板机。对照同数据、同主题、同内容宽度原图并记录成功、失败重试、返回和账号变化。构建、签名、安装、网络、UI 和视觉对照分别登记实际结果。预览与正式打包按各自的配置执行。

[项目规则](../AGENTS.md) · [极光玻璃 v2 规范](design-system-aurora-glass-v2.md) · [架构决策](architecture-decisions.md) · [逐状态验收](feature-acceptance-matrix.md) · [固定工具链与预览](toolchain-and-tools.md#真机预览与正式打包)
