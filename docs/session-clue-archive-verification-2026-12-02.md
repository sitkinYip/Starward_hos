# 来信的场次线索验证

2026-12-02 在 API 26 直板机使用 `com.sitkin.starward.preview` 和隔离 PocketBase HTTPS 环境。验收数据包含两个已通关的多题场次、一个进度为 1/2 的未通关场次、一个无授权线索的账号。一个已通关场次发放了两条组合线索，用于核对与场次入口一致的选择顺序。

## 构建与本地测试

| 检查 | 结果 |
| --- | --- |
| ArkTS / Hvigor | API 26 预览工程构建并生成签名 HAP。核对产物实际包名、调试标记和隔离 CA。 |
| 安装与启动 | USB 真机覆盖安装 `com.sitkin.starward.preview`，启动 `EntryAbility` 成功。 |
| Hypium | 351 项通过，失败和忽略均为 0。新增用例覆盖组合规则、详情重读、授权失效、换账号取消、慢剧情读取及并发认证失效。 |
| codelinter | 0 错误、0 告警。报告保留一项现有信纸模糊效果的性能建议。 |

```sh
# 在本机独立预览工程执行
scripts/hm.sh build
scripts/hm.sh run --skip-build

# 在源码工程执行
STARWARD_VALIDATION_DIR=artifacts/validation/session-clue-archive-20261202 scripts/hm.sh test
STARWARD_VALIDATION_DIR=artifacts/validation/session-clue-archive-20261202 scripts/hm.sh lint
```

预览签名和正式发布配置遵循 [真机预览与正式打包](toolchain-and-tools.md#真机预览与正式打包)。截图、夹具、安装和交互原始日志保存在本机私有验收目录。

[Hypium](../artifacts/validation/session-clue-archive-20261202/local-test-summary.json) · [codelinter](../artifacts/validation/session-clue-archive-20261202/lint.json)

## 隔离后端与直板机

| 操作 | 观测 |
| --- | --- |
| 点选「场次线索」 | 仅两场已通关项目入列。每场一个卡片，场次名为第一行。未通关场次和同场较早的组合线索均未出现。 |
| 左右横滑 | 「场次线索」与「星海信笺」可双向切换，胶囊选中项跟随原生 Tabs。 |
| 依次打开两场 | 每次发起一次当前账号的场次详情 GET，弹窗展示对应标题和完整文字。通过「收起线索」和系统返回均回到原分段。 |
| 打开正文中的隔离外链 | 预览应用实际进入后台。回到预览应用后仍在同一弹窗，隔离台账收到一次新的授权详情读取。 |
| 换账号再打开 | 空账号进入场次线索空态，原账号私密卡片消失。切回原隔离账号，两场恢复可见。 |
| 核对台账 | 真机阅读新增入场、答题、通知已读写入均为 0。 |

冻结 Web 基线 `46188fc585026066bd1e92d52ce162c3bb827cde` 的来信有两个分段。第三个分段沿用已迁移的原生胶囊和卡片样式。日间真机原图为 1260×2720 设备像素，分段、列表内容区和弹窗均测得 1130 像素宽。三项分段标签与两个场次标题完整可辨，弹窗沿用共享全窗蒙层和组合线索内容组件。弹窗外层采用来信原生淡入淡出，答题内仍使用原有的入退场动效。

本轮实际阅读样本为文字和外链。正文图片、视频、深色、系统减少动画和长列表滚动位置未专项实测。星海信笺的普通信纸正文在隔离后端直接读取为 200，既有预览代理拦截了该正文路径，手机普通信纸回读未验收。

[直板机脱敏结果](../artifacts/validation/session-clue-archive-20261202/native-session-clue-archive.json)
