# 答题 BGM 系统播控直板机验证

2026-12-02 在 API 26 USB 直板机使用 `com.sitkin.starward.preview` 和独立 PocketBase HTTPS 场次验收。音源为同一场次的两首合成 MP3，第一首带歌名、歌手、专辑和封面，第二首没有标签。按 [真机预览与正式打包](toolchain-and-tools.md#真机预览与正式打包) 复用已有预览签名。

## 进度显示与系统拖动

| 操作 | 真机观测 |
| --- | --- |
| 挂到后台并展开控制中心媒体卡片 | 系统显示总时长 `00:26` 和可拖动的进度条，AVPlayer 在同一代次继续播放并循环。 |
| 播放中拖动 | 系统请求 4,992 毫秒，AVPlayer 确认 4,992 毫秒，下一次系统取样推进至 6,835 毫秒。 |
| 系统暂停和拖动 | 系统暂停后进度稳定在 18,754 毫秒。拖动后 AVPlayer 确认 5,189 毫秒，系统连续两次取样均为 5,189 毫秒。 |
| 系统恢复 | 从 5,189 毫秒继续，系统连续取样得到 6,601 和 10,059 毫秒。 |
| 返回并切题 | 从控制中心回预览应用，同曲切题保持会话和进度。换曲后播放器读取新的 18,050 毫秒时长。 |
| 切到静音题 | AVPlayer 释放，系统服务中的预览音频会话消失。 |

进度由 AVSession 根据当前播放位置和采样时间推进。AVPlayer 在暂停、实际跳转完成及单曲循环时更新系统位置。AVSession 基础进度与 `seek` 回调自 API 10 提供，AVPlayer 跳转自 API 9 提供。见 [官方基础播控](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/basic-playback-control) 和 [AVPlayer 接口](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/arkts-apis-media-avplayer)。

## 歌曲信息和兜底

- 有标签曲目在展开卡片显示「星海航行曲」「隔离验收乐队」和内嵌封面。AVSession 元数据还包含「星光试音」专辑及 26,044 毫秒时长。
- 无标签曲目在展开卡片显示品牌名、品牌封面及 `00:18`。会话保留原有「答题背景音乐」副标题，验证机的系统界面选用歌手字段展示品牌名。
- 首轮真机 `setAVMetadata` 对传入的 `undefined` 可选字段返回 401。定版省略缺失字段，使用现有 HTTPS 响应字节异步读取标签与封面。有标签和无标签曲目均在定版完成系统显示。见 [AVMetadataExtractor](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/arkts-apis-media-avmetadataextractor)。

## 构建和验证记录

| 检查 | 结果 |
| --- | --- |
| 构建与签名 | 固定 API 26 ArkTS / Hvigor 构建成功，预览包 `0.1.0 (1)` 生成 signed HAP。 |
| 安装与启动 | USB 真机覆盖安装预览包成功，`EntryAbility` 启动并进入隔离场次。 |
| Hypium | 345/345，失败和忽略均为 0。移除旧会话的 seek 回调守卫后，对应单测确实失败。恢复源码后单测通过。 |
| codelinter | 0 错误、0 告警，1 项既有信纸性能建议。报告的 `filesChecked` 为 1。 |
| 隔离网络 | 主机 11 项严格 HTTPS 和媒体检查通过，真机使用同一 CA、隔离账号及音频。真机阶段新增入场与答题写入均为 0。 |
| 真机范围 | 系统控制中心的折叠及展开卡片、后台播放、暂停、恢复、拖动和切曲。 |

```sh
scripts/hm.sh doctor
scripts/hm.sh build
scripts/hm.sh run --skip-build
STARWARD_VALIDATION_DIR=artifacts/validation/bgm-system-controls-20261202 scripts/hm.sh test
STARWARD_VALIDATION_DIR=artifacts/validation/bgm-system-controls-20261202 scripts/hm.sh lint
```

构建和安装命令在独立预览工程执行。手机操作通过 DevEco CLI 和官方 UiTest 完成，原始截图与系统日志保存在本机私有验收目录。预览包留在第一首曲目的隔离场次，本机隔离服务继续提供该场次供查看。

[直板机观测](../artifacts/validation/bgm-system-controls-20261202/native-system-controls.json) · [Hypium](../artifacts/validation/bgm-system-controls-20261202/local-test-summary.json) · [codelinter](../artifacts/validation/bgm-system-controls-20261202/lint.json)
