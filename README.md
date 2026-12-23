# 赴星之约 · HarmonyOS

Starward 的鸿蒙客户端，在手机上提供场次探索、原生答题、旅途来信、奇遇收藏和星途护照。工程使用 ArkTS、Stage、ArkUI V2 和原生 Navigation，按「极光玻璃 v2」实现界面。互动小游戏使用受控 ArkWeb。

研发基线为 API 26，配套 DevEco Studio 26.0.0.851、HarmonyOS SDK 26.0.0.105、DevEco CLI 1.3.0-stable。使用 Studio 自带的 Node、JBR 和 ohpm。[工具链记录](docs/toolchain-and-tools.md)

## 从这里读代码

| 位置 | 职责 |
| --- | --- |
| `entry/src/main/ets/pages/`、`app/` | 应用壳、会话与入口协调、原生导航 |
| `entry/src/main/ets/features/`、`features/<domain>/` | 页面、ViewModel、功能协调器和专用组件 |
| `entry/src/main/ets/business/`、`data/` | `Models.ets`、`AssignmentState.ets`、领域规则、Repository 契约、DTO 校验及数据实现 |
| `entry/src/main/ets/platform/<capability>/` | 网络、存储、媒体、Push、卡片、路由与窗口适配，打包环境读取位于 `platform/AppEnvironment.ets` |
| `entry/src/main/ets/ui/{core,media,primitives}/` | 共享设计参数与工具、媒体呈现、原生基础组件 |
| `entry/src/main/ets/widget/`、`jsapi/` | 桌面卡片、小游戏 JSAPI |
| `wear_common/`、`wearable/` | 手机与手表共用的消息协议、佩戴状态机和 Wear Engine 适配，以及手表独立 Stage 入口 |
| `entry/src/test/`、`scripts/` | Hypium 用例、本机构建与验收脚本 |

应用会话由 `createAppSessionViewModel()` 装配，入口页面通过 `AppSessionViewModel` 读取可观察状态。[会话 ViewModel](entry/src/main/ets/features/AppSessionViewModel.ets) · [会话工厂](entry/src/main/ets/features/createAppSessionViewModel.ets)

新接手项目先读[架构上手指南](docs/architecture-onboarding.md)和[项目规则](AGENTS.md)。页面样式、版式和动效以[极光玻璃 v2 原生规范](docs/design-system-aurora-glass-v2.md)为准。

## 本地开发

在装好固定工具链的宿主机，从项目根目录运行以下命令。

```sh
scripts/hm.sh doctor
scripts/hm.sh install
scripts/hm.sh build
scripts/hm.sh lint
scripts/hm.sh test
```

`test` 校验实际 Hypium 报告。用 `scripts/hm.sh test 'SuiteName#methodName'` 定向运行用例。默认验收摘要位于 `artifacts/validation/`。

已有本机签名配置的工程需对照 `build-profile.example.json5` 补齐 `wear_common`、`wearable` 两个模块，保留既有签名项。手表编译用 `scripts/hm.sh wear-build`，联合调试包用 `scripts/hm.sh wear-app`。后台「腕上星环」独立管理玩家档案和觉醒活动。参见[腕上星环的设备预览、配置与验收](docs/wearable-companion-validation-20261222.md)。

USB 真机使用独立的隔离预览工程与已有预览调试签名。按流程核对产物的包名和配置后，在预览工程运行 `scripts/hm.sh run --skip-build` 安装并启动。首次签名在 DevEco Studio 配置，根 `build-profile.json5` 保持本机忽略。版本库提供 `build-profile.example.json5`。[真机预览与正式打包](docs/toolchain-and-tools.md#真机预览与正式打包)

## 设计与验收索引

- [架构决策 ADR](docs/architecture-decisions.md) · [功能逐状态验收与架构重构记录](docs/feature-acceptance-matrix.md)
- [隔离 HTTPS 联调](docs/isolated-https-environment.md) · [固定隔离预览](docs/isolated-preview-environment.md)
- [首切片与 HTTPS 证据](docs/slice-01-https-and-visual-validation.md) · [护照与导航](docs/slice-02-profile-validation.md) · [答题](docs/slice-03-gameplay-validation.md) · [收藏](docs/slice-04-rewards-validation.md) · [来信归档](docs/mailbox-archive-verification-2026-12-02.md)
