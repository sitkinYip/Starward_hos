# 本机原生构建与测试入口核验

## 2026-12-23 穿戴服务复审

见[申请记录](wearable-companion-validation-20261222.md#2026-12-23-复审)和 [ADR-055](architecture-decisions.md#adr-055手机与智能穿戴共用协议)。保留既有原生提示、按钮、动画和佩戴事件处理。无对应 Web 页面。使用 API 26 及本机已配置的圆表模拟器。下方最后一条命令要求启动一台穿戴模拟器。

```sh
W="$PWD/artifacts/private/wear-reapply-20261223"
export STARWARD_VALIDATION_DIR="$W/recheck"
mkdir -p "$STARWARD_VALIDATION_DIR"
scripts/hm.sh wear-app >"$W/build.log" 2>&1
scripts/hm.sh test >"$W/tests-recheck.log" 2>&1
scripts/hm.sh lint >"$W/lint.log" 2>&1
scripts/hm.sh wear-preview ready >"$W/preview.log" 2>&1
```

| 范围 | 证据及边界 |
| --- | --- |
| 构建与检查 | 双端调试构建成功。DevEco 重新同步 ArkTS 工程后检查本次 9 个文件，无错误。共享适配器仍有设备范围和异常处理提示，测试替身有未使用参数。手机专用的安装检查与拉起在手机分支内，手表目标选择在表端分支内。codelinter 报告 0 错误、0 警告，原有 3 项模糊性能建议，三模块摘要计入文件数分别为 3、0、0。结果见 `recheck/arkts-diagnostics.txt` 和 `recheck/lint*.json`。 |
| 业务回归 | 首次报告混入一条 GC 日志，严格校验未通过，保留原校验器重新运行。核对 [Hypium 汇总](../artifacts/private/wear-reapply-20261223/recheck/local-test-summary.json)和 `recheck/test-result.txt`，919 项通过，失败、错误及忽略均为 0。覆盖拉起失败、手动重连、无活动时刷新、握手字段、手机退后台、网络失败、重启补发、旧账号消息和封面展示后确认。使用测试替身，未访问生产玩家。 |
| 圆表模拟器 | 调试包安装启动成功。模拟佩戴后点「同步」和默认等 8 秒两条路径均到「回到手机」，再点仍保留待办。对照 `waiting.png`、`ready.png`、`pending.png`、`retried.png` 和 `after-auto.png`，圆屏内文字及弧形按钮可读。模拟场景没有真实传感器、跨端网络或落盘，恢复逻辑另由本地测试覆盖。 |
| 真实设备 | 此次未更新手机包或分发正式包。审批后需核对 WATCH 6 的真实拉起返回值、同签名收发、蓝牙断连、杀进程后待办落盘、登录恢复、回执丢失和活动撤销。 |

## 2026-12-23 纪念日转场

见 [ADR-065](architecture-decisions.md#adr-065纪念日的列表转场和桌面入口)。原生扩展，冻结 Web `46188fc5` 没有对应页面，未做线上发布或网页像素对比。按 API 26 的 [ArkUI 共享元素转场](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/arkts-shared-element-transition)、[geometryTransition](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-transition-animation-geometrytransition) 和 [postCardAction](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-postcardaction) 核对 SDK 声明。窗口启动由系统处理，应用侧仅在当前窗口匹配同一日期的视图。不新增权限，不读取桌面位置或截图。

在仓库根目录执行。后两条命令依赖本机已有的固定隔离配置和私有预览脚本。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/daybook/motion"
mkdir -p "$STARWARD_VALIDATION_DIR"
scripts/hm.sh wear-app >"$STARWARD_VALIDATION_DIR/final-wear-app.log" 2>&1
scripts/hm.sh test >"$STARWARD_VALIDATION_DIR/final-test.log" 2>&1
scripts/hm.sh lint >"$STARWARD_VALIDATION_DIR/final-lint.log" 2>&1
git diff --check
python3 artifacts/private/daybook/phone-build.py fixed stage
python3 artifacts/private/daybook/phone-build.py fixed run
```

| 范围 | 复核结果 |
| --- | --- |
| 构建和自动化 | API 26 调试构建成功。核对 `test-result.txt` 和 `local-test-summary.json`，917 项通过，失败、忽略均为 0。新增用例覆盖重复打开、刷新时失效、恢复列表起点、草稿与返回层级、账号和改密门槛及独立照片隔离。隔离副本中反转同照片判断后有 1 项失败，恢复后纪念日套件 28 项通过。 |
| 静态与安装 | DevEco 重新同步工程后检查 13 个变更源码和测试文件，错误为 0。codelinter 无错误和警告，保留原有 3 条模糊性能建议。CLI 计入文件数为 3、0、0，不能据此认定全量检查。调试签名、固定预览端点与证书核对通过，覆盖安装并启动 `com.sitkin.starward.preview`。 |
| 列表与全屏 | 实测照片和经典版式，按下反馈交给系统。原行留在原位，圆角视口在 420 ms 内展开，340 ms 收回。按钮返回与系统返回共用同一事务。滚动后点开再返回，五个可见行的边界不变。快速反向后可继续操作。 |
| 可读性 | 用同一张卡片对照过渡帧，初版收回时照片纵向变形，改为固定内层画幅并裁切外层。文字在视口展开后淡入，收回前先淡出。取景切换只过渡目标比例的预览，不给拖动、缩放、输入或滑块叠加动画。 |
| 桌面 | 真机从 2×4「新年烟火」冷启动，系统启动图后进入相应详情。热启动交替打开 2×2「初次相遇」与 2×4，重复打开同一张。看到系统窗口展开，没有叠加侧滑。回到列表时按当前顺序定位卡片。沿用隔离 HTTPS 会话校验与表单实例绑定。 |
| 打断和手势 | 复现并修复从添加面板切到另一张桌面卡片后旧面板仍在的问题，见 `before-sheet-switch.png` 和 `after-sheet-switch.png`。最终包核对右滑露出添加操作，收起后点开、在全屏上纵滑并按系统返回，原卡片位置不变。 |
| 编辑 | 实测新建取消、编辑返回、分别取景、取景比例从列表切到全屏、切换版式、桌面尺寸从方形切到横向并关闭。取景退出后保留原编辑滚动位置。未保存测试草稿，未增删桌面卡片。 |
| 减少动画 | 用仅在私有预览副本中固定减少动画的包验证直接进出详情。验证后恢复正常配置。未修改系统设置。 |
| 证据与待验 | 本机忽略目录下的 `sw-dmotion-*` 为本轮抽帧，包含前后版本对照。抽帧不代表持续帧率。实际系统开关热切换、读屏、长标题极端字号、折叠分屏和低内存性能仍待验。 |

## 2026-12-23 纪念日文字阴影

沿用 [ADR-064](architecture-decisions.md#adr-064年度倒数和独立背景效果) 的本机外观。编辑页在「卡片版式」的「文字颜色」下方复用原生取色器与只响应拖动的滑块。阴影取 RGB，强度独立控制不透明度，0% 移除文字阴影。未设置时为 `#091528`、45%。旧版按字色亮度切换白影的逻辑已移除。没有新权限、云端字段或手表协议变更。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/daybook/shadow"
mkdir -p "$STARWARD_VALIDATION_DIR"
scripts/hm.sh wear-app >"$STARWARD_VALIDATION_DIR/final-wear-app.log" 2>&1
scripts/hm.sh test >"$STARWARD_VALIDATION_DIR/final-test.log" 2>&1
scripts/hm.sh lint >"$STARWARD_VALIDATION_DIR/final-lint.log" 2>&1
git diff --check
```

| 范围 | 结果 |
| --- | --- |
| 构建与测试 | API 26 调试构建成功，Hypium 报告 `local-test-summary.json` 为 914 项通过，失败、忽略均为 0。新增用例覆盖更换字色与版式、全部取景的外观复制、保存重开、账号隔离、默认值、坏值、照片不重算和表端数据排除。 |
| 关闭后重开的回归检查 | 在独立副本中将 `DateLook` 的强度复制条件改为真值判断，丢失 0 的行为触发桌面读取和保存重开两项失败。恢复后一次增量报告有 915 条用例记录、914 条结果，按不完整处理。干净副本重跑 `restore-check-1.txt` 与主工程 `test-result.txt` 均为 914 项全部通过。 |
| 静态检查 | `lint*.json` 无错误和警告。已有 3 条模糊性能建议。CLI 报告各模块检查文件数分别为 3、0、0，未据此认定全量覆盖。 |
| 签名与安装 | 本机私有目录下执行 `python3 artifacts/private/daybook/phone-build.py fixed stage`，核对调试包名、隔离端点和证书后用同脚本 `fixed run` 调用官方运行命令。覆盖安装并启动固定预览包，保留已存照片和外观。未发生产版。 |
| 直板机交互与可读性 | 同一张照片、同宽的编辑预览对照 `before.png` 和 `after-default.png`。橙色文字、14% 遮罩及 0% 模糊不变，白边消失。点按滑轨三次保持 45%。拖到 100%，选浅色阴影再拖到 0%，阴影消失。拖回 100% 后改字色，阴影仍为原设定。取消重开恢复橙色字和默认阴影。原图只在本机私有目录。 |
| 桌面与边界 | 真机核对列表、全屏、编辑页、应用内添加预览及系统 2×2 添加预览。没有实际放置或保存测试草稿。其他尺寸实际放置、已添加实例刷新和经典版式的真机逐项对照待验。没有对应的 Web 页面。 |

## 2026-12-23 每年循环与卡片背景

按 [ADR-064](architecture-decisions.md#adr-064年度倒数和独立背景效果) 验证。仅使用固定隔离服务和临时库，未发布生产。手机、卡片和手表共享 [Recurrence.ets](../wear_common/src/main/ets/business/Recurrence.ets)。与后台 `shared/recurrence.ts` 同源，服务端按能力返回原始规则或一次性日期。手机发送前按本次会话的表端能力降级。新表主动声明 `watch_annual_ready` 并保留原就绪包。重复、乱序和过期回执受会话与版本校验。未增加轮询、网络权限或图片同步。

API 26 核对 [ArkUI Slider](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-basic-components-slider)、[农历选日](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-methods-datepicker-dialog) 和[原生高斯模糊](https://developer.huawei.com/consumer/cn/doc/doccenter-dev-faq/arkgraphics2d-kit-faq-0001)。遮罩和模糊使用 SLIDE_ONLY，最小响应距离为数值单位 2。遮罩仅取所选 RGB，强度由 0 至 80% 滑块控制。模糊 0 至 100% 映射为 0 至 64 px，只处理背景层。色值和效果不进入照片缓存键。沿用全屏上下边缘的控件保护渐变。

在本仓库根目录执行。私有脚本和原图保存在本机忽略目录。涉及真机的步骤只在已授权固定预览、核对调试签名和目标设备后执行。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/daybook/annual"
scripts/hm.sh wear-app >"$STARWARD_VALIDATION_DIR/final-wear-app.log" 2>&1
scripts/hm.sh test >"$STARWARD_VALIDATION_DIR/final-test.log" 2>&1
scripts/hm.sh lint >"$STARWARD_VALIDATION_DIR/final-lint.log" 2>&1
cmp wear_common/src/main/ets/business/Recurrence.ets ../sitkin-pb-backend-management/shared/recurrence.ts
STARWARD_PROGRESS_NATIVE_CHECKOUT="$PWD" node --test ../sitkin-pb-backend-management/backend/tests/recurrence.test.mjs
git diff --check
python3 artifacts/private/daybook/phone-build.py fixed stage run
```

| 范围 | 已核对与限制 |
| --- | --- |
| 构建、静态检查 | [全模块调试构建](../artifacts/private/daybook/annual/final-wear-app.log)通过。[CLI 检查](../artifacts/private/daybook/annual/final-lint.log)报告错误、警告均为 0。仅报告 3、0、0 个文件，3 条建议来自既有的信件、媒体封面和照片补边模糊，未据此认定全量静态检查。 |
| 业务 | [Hypium 实际报告](../artifacts/private/daybook/annual/test-result.txt)共 911 项，911 通过，失败、错误、忽略均为 0。包含旧档和单独取景、切换账号、错误规则、闰月与短月、2 月 29 日、节日当天文案、兼容包、旧表能力及回执。与后台对比源码一致。日期遍历是内部一致性检查，不代表逐日天文历书实证。 |
| 反向检查 | 在临时副本将目标日滚动条件由小于改成小于等于，同步生成 hook。[测试捕获了提前切至 2028 年春节](../artifacts/private/daybook/annual/mutation.log)。还原后[重新通过](../artifacts/private/daybook/annual/mutation-restored.log)。 |
| USB 真机 | 已核验预览包名、调试签名、隔离 CA，覆盖安装并启动固定账号。原照片、取景、橙色文字、14% 遮罩保持一致。原实现会额外混入 31% 白色。改后列表和全屏恢复原有明暗。5 次轨道点按不跳值，拖动模糊至 51% 后仍为 14% 遮罩，再拖动遮罩至 50% 时保持 51% 模糊。[轨道测试记录](../artifacts/private/daybook/annual/slide2.log)。退出草稿，未保存测试效果。 |
| 网络 | 备份固定隔离库并按顺序升级。保留两个后台 ID 和两个真机本机日期，元旦年度化，加入春节。读取实际服务 200，无认证 401。现代接口返回参照日和规则，旧版只收到本次公历日期。固定 USB 映射和预览服务结束时复核可用。 |
| 模拟器和桌面 | 核对[公历](../artifacts/private/daybook/annual/solar.png)、[农历](../artifacts/private/daybook/annual/lunar.png)和[系统农历弹窗](../artifacts/private/daybook/annual/lunar-native.png)。输入法首次授权未代用户确认，私有测试包仅预填新建名称，在实际页面选农历、春节、固定手表、保存。恢复常规预览包后[本机条目和选中状态仍在](../artifacts/private/daybook/annual/local-reopened.png)。独立验了[取色和模糊](../artifacts/private/daybook/annual/tint-edit.png)、[系统加卡](../artifacts/private/daybook/annual/tint-host.png)、[2×2 实际桌面](../artifacts/private/daybook/annual/actual-desktop.png)的字形、日期和背景层。 |
| 腕表 | [466 像素圆表](../artifacts/private/daybook/annual/annual-watch.png)使用私有调试夹具注入春节参照日与农历循环，显示还有 45 天。测试后已恢复常规预览包。未验证蓝牙实表、实际离线跨夜唤醒、深色与极端字号、全尺寸桌面及生产环境。 |

## 2026-12-23 纪念日照片清晰度与固定预览同步

见 [ADR-063](architecture-decisions.md#adr-063纪念日照片按取景和显示尺寸生成)。沿用现有原生相册、日期视图、手势和桌面交互。参考 [Glide 的采样策略](https://github.com/bumptech/glide/blob/master/library/src/main/java/com/bumptech/glide/load/resource/bitmap/DownsampleStrategy.java) 和 [Coil 的目标尺寸计算](https://github.com/coil-kt/coil/blob/main/coil-core/src/commonMain/kotlin/coil3/decode/DecodeUtils.kt) 区分铺满与完整显示。实现采用 API 26 的 [HEIF 选取能力](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/heif-adapter-faq)、[先区域裁剪再下采样](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/image-region-and-downsampling)、[ArkUI 图片插值](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-basic-components-image)和[卡片数据绑定](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-app-form-formbindingdata)，无新增权限和运行时依赖。

在项目根目录执行。真机构建只适用于本机已有的固定隔离配置、调试签名与唯一授权 USB 直板机。私有脚本确认包名、CA 与隔离端点后通过官方 CLI 覆盖安装。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/daybook/clarity"
scripts/hm.sh wear-app >"$STARWARD_VALIDATION_DIR/final-wear-app.log" 2>&1
scripts/hm.sh test >"$STARWARD_VALIDATION_DIR/final-test.log" 2>&1
scripts/hm.sh lint >"$STARWARD_VALIDATION_DIR/final-lint.log" 2>&1
git diff --check
node scripts/preview-environment.mjs status
D="$STARWARD_VALIDATION_DIR" node "$STARWARD_VALIDATION_DIR/seed.mjs" read
python3 artifacts/private/daybook/phone-build.py fixed stage
python3 artifacts/private/daybook/phone-build.py fixed run
```

| 环节 | 结果与边界 |
| --- | --- |
| 构建与测试 | [双端构建](../artifacts/private/daybook/clarity/final-wear-app.log)完成两个 assembleHap。[测试日志](../artifacts/private/daybook/clarity/final-test.log)、[汇总](../artifacts/private/daybook/clarity/local-test-summary.json)和[逐项报告](../artifacts/private/daybook/clarity/test-result.txt)均为 906 项通过，失败和忽略各 0。覆盖尺寸预算、焦点等价、共用与分开裁剪、编码中断和换号、回退与真实空列表。一次[不完整报告](../artifacts/private/daybook/clarity/incomplete-result.txt)重复打印了用例名称，检查脚本拒绝后重跑，未放宽校验。 |
| 代码检查 | [codelinter](../artifacts/private/daybook/clarity/final-lint.log) 0 错误、0 警告。3 项已有模糊性能建议涉及 NarrativeLetterSubcomponents、StarwardMediaCover 和 DatePhoto 的背景补边。CLI 报告文件数 3、0、0，无法证明全量覆盖。编译器仍有其他既有告警。 |
| 网络与隔离 | 旧固定预览缺少纪念日迁移和玩家路由，网关也未允许 GET。停服备份并核对快照，在固定隔离库迁移至后端基线 c767018 加本机未提交的纪念日改动，保留原玩家、登录、CA 和历史数据。通过隔离管理员接口给固定玩家加入「赴星之约」和「新年烟火」。[HTTPS 读回](../artifacts/private/daybook/clarity/preview-dates.json)验证玩家身份、两条日期、默认顺序和腕上档案读取，未登录 401，玩家网关拒绝写入及管理入口。直板机从[原错误页](../artifacts/private/daybook/choice-phone-restored-final.png)直接点击重试后[四条同时显示](../artifacts/private/daybook/choice-phone-real-dates.png)。 |
| 真机照片 | 隔离测试包通过缓存文件替换系统选图结果，仅提供确定的测量输入，后续解码、裁剪、保存、展示均走实际代码。用 3410×6060、62,009,476 字节 PNG，原先长边 512 的缩略图只有约 288 像素宽。卡片实测 1144×455，新的[输出尺寸和文件字节数](../artifacts/private/daybook/clarity/final-photo-sizes.json)为列表和横卡共用 1260×787、方卡 706×941、大方卡 1260×1680、竖卡 1260×2239，本机保留 2660×4728。更换照片和再次裁剪时核对了旧文件清理。 |
| 可读性与取景 | [原图交互对比](../artifacts/private/daybook/clarity/compare.html)含等宽列表、编辑、全屏和细线样图，在 390、1240 两种窗口验证。树梢和山脊边缘恢复细节。[细线频率测量](../artifacts/private/daybook/clarity/pattern-contrast.json)在列表标题与日期之间取同一行段，4.03 像素周期亮度振幅由 0.8 提升至 37.9，仅用于本测试图。直板机[双指放大至 229%](../artifacts/private/daybook/clarity/zoom-framing.png)后对照[应用内横卡](../artifacts/private/daybook/clarity/zoom-wide.png)和[系统添加预览](../artifacts/private/daybook/clarity/zoom-host.png)，右下山峰位置一致。细线与 229% 截图采于合并相同输出前。 |
| 最终交付 | [构建与包检查](../artifacts/private/daybook/clarity/final-phone-build-verified.log)及[安装启动](../artifacts/private/daybook/clarity/final-phone-run-verified.log)核对 com.sitkin.starward.preview。已清除设备测试源图，最终包恢复系统选图，三个模块 ArkTS 和手机媒体逐文件核对一致。[重开记录](../artifacts/private/daybook/clarity/installed-verified.json)已确认两个后台和两个本机日期，未出现重试入口。[手机演示](../artifacts/private/daybook/clarity/preview-dates.png)第二条使用本机晚霞背景及写真版式。 |
| 待验 | 未读取用户相册或进行真实相机 HEIF 选取。长时间内存、滚动帧率、其他设备宽度及新照片长期上桌未实测。已压缩且无较大副本的旧独立照片需重新选取。未改线上数据，未发布。 |

## 2026-12-23 手表纪念日选择与同步

按 [ADR-062](architecture-decisions.md#adr-062单条手表纪念日与保存回执) 验证手机选择、手表保存后回执及旧版本兼容。无新增权限，未改线上服务，未发布。直板机使用原固定隔离预览，手机模拟器使用测试数据和模拟链路，圆表模拟器单独运行手表调试包。

在仓库根目录使用固定 API 26 工具链。后端用已有本机镜像启动独立测试库。最后两条命令分开执行，先确认私有预览工程、USB 映射、包名和唯一目标设备，手表预览使用本地穿戴模拟器。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/daybook"
scripts/hm.sh wear-app >"$STARWARD_VALIDATION_DIR/choice-wear.log" 2>&1
scripts/hm.sh test >"$STARWARD_VALIDATION_DIR/choice-final-tests.log" 2>&1
scripts/hm.sh lint >"$STARWARD_VALIDATION_DIR/choice-lint.log" 2>&1
git diff --check
( cd ../sitkin-pb-backend-management/backend && PB_DOCKER_IMAGE=questions-pocketbase:0.40.1-wearable-20261222-amd64 node --test --test-name-pattern='多条纪念日' tests/wearable.integration.test.mjs )
python3 "$STARWARD_VALIDATION_DIR/phone-build.py" fixed stage run
scripts/hm.sh wear-preview home bloom future
```

| 环节 | 核验结果与限制 |
| --- | --- |
| 构建和测试 | [双端构建](../artifacts/private/daybook/choice-wear.log)完成 entry 和 wearable 的 assembleHap。[测试日志](../artifacts/private/daybook/choice-final-tests.log)、[汇总](../artifacts/private/daybook/choice-summary.json)与[逐项结果](../artifacts/private/daybook/choice-final-results.txt)核对，903 项成功，失败和忽略各 0。覆盖固定与回退、账号隔离、仅本机图标覆盖、选项合并、回执错序、重试上限、旧连接与活动切换。首次测试发现确认后状态未刷新，修复后已回归。 |
| 静态检查 | [codelinter](../artifacts/private/daybook/choice-lint.log) 0 错误、0 警告。NarrativeLetterSubcomponents、StarwardMediaCover、DatePhoto 各有 1 项模糊性能建议。CLI 报告检查文件数为 3、0、0，全量覆盖未确认。编译器仍有既有告警。 |
| 后端 | [独立 PocketBase 测试](../artifacts/private/daybook/choice-backend-docker.log) 1 项通过，核对多日期的玩家隔离、稳定标识、过期写入与计日。固定手机预览服务缺少相应接口，只能验证暂不可用提示与本机操作。 |
| 直板机 | [固定包构建、安装与启动](../artifacts/private/daybook/fixed-final-verified.log)使用原调试签名和 com.sitkin.starward.preview。三个模块的 ArkTS 源码和手机媒体与工作树逐文件核对。通过 hdc shell uitest dumpLayout -b com.sitkin.starward.preview 定位控件。核对[图标菜单](../artifacts/private/daybook/choice-phone-bloom-menu.png)、[保存重开](../artifacts/private/daybook/choice-phone-bloom-reopen.png)、[换选](../artifacts/private/daybook/choice-phone-settings-test.png)、[恢复原选择](../artifacts/private/daybook/choice-phone-settings.png)和[重启](../artifacts/private/daybook/choice-phone-after-restart.png)。交付时已恢复原图标和「初次相遇」，[最终界面](../artifacts/private/daybook/choice-phone-restored-final.png)显示待连接。 |
| 隔离手机模拟器 | 用私有脚本 `python3 "$STARWARD_VALIDATION_DIR/choice-build.py" stage` 在独立工程替换测试入口，经 DevEco CLI [安装启动](../artifacts/private/daybook/choice-run-verified.log)。测试入口使用模拟传输和真实 WatchProfileReceiver，模拟保存成功，对指定记录丢弃回执。核对[跟随后台](../artifacts/private/daybook/choice-default.png)、[固定选择定位](../artifacts/private/daybook/choice-pinned.png)、[后台日期无图标选项](../artifacts/private/daybook/choice-cloud.png)、[等待重试](../artifacts/private/daybook/choice-on-retry.png)、[重试耗尽](../artifacts/private/daybook/choice-on-failure.png)与[恢复](../artifacts/private/daybook/choice-recovery.png)。恢复截图来自调整抽屉高度前的版本。测试入口未进入交付包。 |
| 视觉 | 属于原生新增入口，无冻结 Web 对照。[长列表](../artifacts/private/daybook/choice-picker-fit.png)保留来源、日期和底部操作，选中行有单选标记。直板机图标菜单显示手表同源缩略图，列表状态放在卡片外。圆表模拟器[启动](../artifacts/private/daybook/choice-watch-preview-verified.log)后核对[花信与倒计时](../artifacts/private/daybook/choice-watch-flower.png)，图标、天数与称号各占一行。 |
| 待验 | 真实 Wear Engine 双端配对、断链重连、落盘回执、旧版手表、长时间功耗、最大字号与深色主题、生产联调。手表离线可能保持上次保存的日期。 |

## 2026-12-23 纪念日照片裁剪

[ADR-061](architecture-decisions.md#adr-061护照纪念日的本机资料与过期可见性)沿用本机照片和每版式独立取景。交互参考用户提供的示意图、项目头像裁剪和[华为图片预览案例](https://developer.huawei.com/consumer/cn/doc/best-practices/bpta-picture-preview/)。[同图模糊补边案例](https://www.fumaomao.cc/pixmonta/guides/blurred-background/)用于比较构图，应用和卡片以 ArkUI 原生图层实现。未引入第三方图片服务。

在仓库根目录使用固定 API 26 工具链。真机命令仅在唯一授权 USB 直板机、私有预览工程及固定隔离映射就绪后使用。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/daybook"
scripts/hm.sh wear-app >"$STARWARD_VALIDATION_DIR/crop-wear.log" 2>&1
scripts/hm.sh test >"$STARWARD_VALIDATION_DIR/crop-tests.log" 2>&1
scripts/hm.sh lint >"$STARWARD_VALIDATION_DIR/crop-lint.log" 2>&1
git diff --check
python3 "$STARWARD_VALIDATION_DIR/phone-build.py" fixed stage run
```

| 环节 | 已核验与边界 |
| --- | --- |
| 构建与业务 | [双端构建](../artifacts/private/daybook/crop-wear.log)中 entry 与 wearable 均完成 assembleHap。[测试日志](../artifacts/private/daybook/crop-tests.log)、[汇总](../artifacts/private/daybook/crop-summary.json)与 entry/.test/default/intermediates/test/coverage_data/test_result.txt 核对，891 项成功，失败和忽略各 0。覆盖缩放锚点、横竖图移动边界、旧数据、共用与独立取景、撤销和单卡数据。 |
| 静态检查 | [codelinter](../artifacts/private/daybook/crop-lint.log) 0 错误、0 警告。3 项模糊性能建议涉及 NarrativeLetterSubcomponents、StarwardMediaCover 及本次 DatePhoto。仅在需要补边时启用模糊背景。CLI 报告文件数为 3、0、0，全量覆盖未确认。编译器仍有既有告警。 |
| 测试选图与撤销 | 私有脚本参数 fixed probe stage run 在隔离预览包替换选图返回值，提供 3410×6060、62,009,476 字节生成样图，走实际解码与存储。经[选图入框](../artifacts/private/daybook/crop-first.png)、[拖动](../artifacts/private/daybook/crop-panned.png)、[双指放大至 229%](../artifacts/private/daybook/crop-pinch.png)、[返回](../artifacts/private/daybook/crop-cancel.png)恢复之前的背景，派生文件从 8 个回到 5 个。列表单独换图只增加 1 个文件，撤销后回到 5 个。已移除测试源图，未读取私人相册。 |
| 签名、安装与交互 | [最终预览包](../artifacts/private/daybook/crop-fixed.log)恢复系统选图，核对三个模块的 ArkTS 源码与工作树一致。通过 scripts/hm.sh run --skip-build 安装启动 com.sitkin.starward.preview。使用 hdc shell uitest dumpLayout -b com.sitkin.starward.preview 核对 day-frame-preview 节点后，用 uitest uiInput swipe 拖动，双指缩放使用 hdc shell uinput -T -m 470 1160 261 1160 790 1160 999 1160。坐标仅适用于本机 1260×2720 竖屏取景页。 |
| 视觉与持久化 | 对照[横卡铺满](../artifacts/private/daybook/crop-final-wide.png)、[全屏比例](../artifacts/private/daybook/crop-test-full.png)、[方卡取景](../artifacts/private/daybook/crop-final-fit.png)与[桌面方卡](../artifacts/private/daybook/crop-on-desktop.png)，[横卡应用内预览](../artifacts/private/daybook/crop-sheet-wide.png)与[系统添加页](../artifacts/private/daybook/crop-on-wide.png)。白框内显示真实文案，照片外侧压暗，补边未盖住文字。横卡[保存前](../artifacts/private/daybook/crop-fit-wide-soft.png)和[重新打开后](../artifacts/private/daybook/crop-reopened.png)均为 163%，主体位置一致。预览账号的「初次相遇」保留方卡和横卡两种示例，列表与共用背景不变。 |
| 边界 | 固定隔离服务缺少日期接口，页面显示同步暂不可用，本机功能可用。真实系统相册操作、编辑中途换号、横卡实际上桌、另两种尺寸的融合效果、持续内存压力和生产联调未验证。未发布。 |

## 2026-12-23 护照纪念日与本机个性化

见 [ADR-061](architecture-decisions.md#adr-061护照纪念日的本机资料与过期可见性)。本节覆盖下方首版纪念日的入口、选择方式与可选尺寸。未发布。日志和真机原图保存在本机私有目录，未收录账号口令或用户相册原图。

在仓库根目录使用固定 API 26 运行时。最后一条命令仅适用于本机已有固定预览配置、USB 映射和唯一授权直板机的环境。私有脚本将当前源码置于隔离工程，执行安装依赖、构建、签名产物校验，再通过官方 CLI 运行。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/daybook"
scripts/hm.sh wear-app >"$STARWARD_VALIDATION_DIR/final-wear-app.log" 2>&1
scripts/hm.sh test >"$STARWARD_VALIDATION_DIR/final-tests.log" 2>&1
scripts/hm.sh lint >"$STARWARD_VALIDATION_DIR/final-lint.log" 2>&1
git diff --check
python3 "$STARWARD_VALIDATION_DIR/phone-build.py" fixed stage run
```

| 环节 | 已核验与边界 |
| --- | --- |
| 构建与业务测试 | [双端调试构建](../artifacts/private/daybook/final-wear-app.log)包含 entry、wearable 两个 assembleHap 成功。[Hypium 报告](../artifacts/private/daybook/final-tests.log)与 entry/.test/default/intermediates/test/coverage_data/test_result.txt 一致，888 项成功，失败、忽略各 0。覆盖计日、跨日、文案、六种取景、单张卡片只传目标图片、编辑回滚与文件引用、过期和账号切换、手表兼容分支。Previewer 的文件编码与读取为桩接口，日志文件读写在单测使用内存替身。真机另核对了文件持久化。 |
| 静态检查 | [codelinter](../artifacts/private/daybook/final-lint.log) 三份报告均为 0 错误、0 警告。既有两项模糊效果建议在 NarrativeLetterSubcomponents 与 StarwardMediaCover。CLI 报告检查文件数为 2、0、0，不能据此认定全量扫描。编译器仍有既有告警。git diff --check 无输出。 |
| 签名、安装、启动 | 核对唯一 USB 直板机、固定预览签名、隔离端点与 CA，私有工程执行 scripts/hm.sh run --skip-build。[最终预览包](../artifacts/private/daybook/pre-crop-fixed-final.log)为 com.sitkin.starward.preview 的 phone 调试包，安装启动成功。直接解包核对 resources/base/profile/form_config.json，纪念日仅注册 2×2、2×4、4×4、6×4，无锁屏卡片。正式包和线上环境未操作。 |
| 网络与账号 | 固定账号 starward_preview 登录真实隔离服务。该固定旧库没有日期路由，已验证错误提示、重试入口与本机编辑可用。日期接口的正常返回见下方首版隔离库证据。本轮后台合并和延迟响应仅由业务测试覆盖，未联调生产。 |
| 真机交互 | 使用 hdc shell uitest dumpLayout -b com.sitkin.starward.preview 核对节点，再用 uitest uiInput 点击、输入、滑动。经护照进入[空态](../artifacts/private/daybook/empty.png)，创建、保存、取消、[确认删除](../artifacts/private/daybook/delete-confirmation.png)、返回，[列表右滑](../artifacts/private/daybook/photo-swipe.png)及全屏内按钮打开系统添加页。使用系统日期选择、[颜色面板](../artifacts/private/daybook/picker-ink.png)、分段按钮、开关、选择框和滑杆。新建当日纪念日由[第 1 天](../artifacts/private/daybook/today-ordinal.png)切换至[自定义 16 字当天短句](../artifacts/private/daybook/today-long.png)。已删除该临时记录。 |
| 照片与性能 | 私有测试构建仅将系统选图返回值替换为生成的 3410×6060、62,009,476 字节 PNG。实际调用文件解码、降采样与无元数据 JPEG 编码，共用图大图、卡片、列表为 139579、41253、15372 字节。独立选图只产生相应档位，另测列表 15316、方卡 41161 字节。[整进程一次 RSS 采样](../artifacts/private/daybook/rss.log)从 281924 升至 344596、回落到 286300 KiB。样本已从手机缓存删除，最终版本恢复 PhotoViewPicker，未访问私人相册。未覆盖所有机型、编码、异常 EXIF、磁盘耗尽和极限内存。 |
| 隐私与恢复 | 私有测试工程注入普通续登 401，实测日期仍在，其他摘要已清，[桌面仍展示](../artifacts/private/daybook/expired-card.png)。最终无注入包在护照主动退出后，快照隐藏、原账号日志仍为两项，[桌面不再出现日期和照片](../artifacts/private/daybook/desktop-logout.png)。点击卡片登录同账号，回到[对应详情](../artifacts/private/daybook/phone-restored.png)，[原方卡取景恢复](../artifacts/private/daybook/desktop-photo-restored.png)。首次脚本只检查首页节点，因登录后直达详情未命中，随后核对详情、护照登录态、原账号日期与桌面结果。手机保留两条本机样例及一个 2×2 预览卡片。 |
| 手表 | 手表与手机共享计日规则，协议测试覆盖能力协商、直传一条本机日期、隐藏前缀、清除选择回到后台默认值、旧版不显示错误计数。硬件 P2P 与正式授权未验证。 |

### 文字与取景复核

原生新增页面按极光玻璃 v2 与用户示例审查。示例仅用作横卡版式参考。以同一个日期、相同天数、相同取景比较应用内预览与真机系统卡片，使用项目测试图，未使用示例里的私人照片。

- [经典](../artifacts/private/daybook/photo-classic-restored.png)把主数字与标题、日期对齐，前后缀贴近数字基线，按实际可用宽度给数字留空间。[关闭前缀](../artifacts/private/daybook/classic-plain.png)保留单位和原文案。[写真](../artifacts/private/daybook/photo-style.png)默认左对齐，连排数字和单位，短星期和日期在下方。切换两种样式可恢复独立位置和前缀设置。
- [最终列表](../artifacts/private/daybook/daybook-final.png)与[展开详情](../artifacts/private/daybook/phone-restored.png)独立。调整[缩放、左右、上下](../artifacts/private/daybook/list-framing-adjusted.png)时百分比同步刷新，单独[恢复列表共用](../artifacts/private/daybook/list-framing-reset.png)不改变[方卡取景](../artifacts/private/daybook/square-framing-reviewed.png)，退出编辑不保存保留原样。
- 系统添加页逐张对照[方卡](../artifacts/private/daybook/photo-card-square.png)、[横卡](../artifacts/private/daybook/photo-card-wide.png)、[大方卡](../artifacts/private/daybook/photo-card-large.png)、[竖卡](../artifacts/private/daybook/photo-card-portrait.png)。按实测比例修正[横卡取景](../artifacts/private/daybook/photo-wide.png)与[竖卡预览](../artifacts/private/daybook/photo-sheet-portrait.png)，竖卡独立分配标题、数字和日期间距。均不显示条目序号。手机桌面实际放置 2×2，其他尺寸验证至系统添加页。各设备最终边界由桌面宿主决定。
- 仍待验真机自然跨日和长期到期、第二个真实账号切换、隐私撤回、深色系统与极大字号、其他桌面网格、折叠及悬停。旧记录中的序号切换和设置入口已被本轮交互取代。

## 2026-12-23 纪念日与桌面卡片

见 [ADR-060](architecture-decisions.md#adr-060纪念日独立于穿戴档案)。仅使用私有临时库及预览包，未发布。下列命令在鸿蒙仓库根执行，使用 API 26 工具链。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/milestone"
scripts/hm.sh wear-app
scripts/hm.sh test
scripts/hm.sh lint
scripts/hm.sh wear-preview home planet future
```

| 证据 | 结果 |
| --- | --- |
| 构建与业务 | [双端调试构建](../artifacts/private/milestone/native4.log)成功。[Hypium](../artifacts/private/milestone/test4.log) 876 项通过，失败与忽略均为 0。首轮发现无日期字段的旧快照校验失败，修复后回归。另一次长时间暂停时前台轮询超时，重跑通过。 |
| 静态检查 | [codelinter](../artifacts/private/milestone/lint4.log) 三份输出均为 0 错误、0 警告，另有两项既有建议。CLI 报告的检查文件计数分别为 2、0、0，不据此认定全量静态覆盖。 |
| 后台 | 隔离库按玩家添加、设为默认并置顶、停用、放弃修改、移除确认及重载。Playwright 覆盖 1440、1024、390 像素宽度。[桌面配置](../artifacts/private/milestone/Admin.png)和[窄屏](../artifacts/private/milestone/AdminMobile.png)使用隔离玩家。 |
| 手机模拟器 | 私有离线样例复用实际卡片和系统扩展，未接入玩家服务。系统添加 2×2、2×4 两张卡片，[同屏独立选择](../artifacts/private/milestone/Desktop.png)，[方卡切至第三项](../artifacts/private/milestone/Today.png)时宽卡保持第二项。实测系统追加 action 和 params，已兼容并校验内外事件一致。 |
| 手机签名与安装 | 私有工程运行 `scripts/hm.sh install`、`scripts/hm.sh build`，检查 signed HAP 为 `com.sitkin.starward.preview`、debug、phone、隔离端点和对应 CA，排除正式标记后运行 `scripts/hm.sh run --skip-build`。[临时环境安装](../artifacts/private/milestone/trial-run.log)和[固定环境恢复](../artifacts/private/milestone/fixed-run.log)均成功，正式包未改。 |
| 真机业务及可读性 | 独立 CA 和临时 PocketBase，真实玩家令牌读取日期返回 200。进入[设置](../artifacts/private/milestone/USBSettings.png)，添加方卡，依次切至[还有 30 天](../artifacts/private/milestone/PhoneCard.png)和[就是今天](../artifacts/private/milestone/PhoneToday.png)。名称单行可读，数量和日期分层。后台停用当前日期，点卡片主体回到设置并回源，桌面[恢复第 520 天](../artifacts/private/milestone/PhoneDefault.png)，总数变为 2。宽卡系统预览同值。临时账号[退出后隐藏日期](../artifacts/private/milestone/PhoneLogout.png)。真机卡片截图只截取本次新增卡片区域。 |
| 恢复 | 已移除本次新增的真机方卡，停止临时内存库并清理其证书私钥。恢复原 USB 映射、原固定服务、当前源码及固定签名预览包。复核固定玩家 `starward_preview` 的登录与设置页，固定旧库未迁移。 |
| 手表 | [466 像素圆表](../artifacts/private/milestone/Watch.png)由模拟器演示入口生成。真实 WATCH 6 连接、锁屏整夜刷新、极端字号、深色对照、发行签名及生产联调待验。 |

## 2026-12-22 腕上多场景图标

见[双端构建命令、隔离管理端与模拟器实录](wearable-companion-validation-20261222.md#腕上多场景图标)。本轮 Hypium 871 项通过，调试包已在 466 像素圆表模拟器安装并启动。真表通信与正式发布待验。

## 2026-12-22 腕上星环独立配置与觉醒回执

见[隔离验收及本地复现](wearable-companion-validation-20261222.md#独立配置验收)。在 `STARWARD_VALIDATION_DIR="$PWD/artifacts/private/wear-domain"` 下运行 `scripts/hm.sh test`、`scripts/hm.sh lint`、`scripts/hm.sh wear-app`。Hypium 860 项通过，失败和忽略均为 0。三模块 0 错误、0 警告，另有两项既有性能建议。双端调试 APP 构建成功。手机真机在隔离 HTTPS 下完成模拟佩戴领信，随后已恢复无模拟适配器的固定预览包及账号。固定旧环境未迁移，已验证缺少接口时的提示。真表联调和发行验收待办。

## 2026-12-22 腕上星环原型

见[双端构建、验签、安装、隔离后端与圆表复现](wearable-companion-validation-20261222.md)。全量 853 项通过，失败、错误和忽略均为 0。三模块 codelinter 均为 0 错误、0 警告，手机保留两项既有性能建议。默认手机包与显式双端包分别实构并检查了未签名 release 内容。调试签名通过 SDK 验证，未执行发行签名或 AGC 发布。

## 2026-12-22 看图器全屏缩放

在鸿蒙仓库根执行。使用 Studio 26.0.0.851、SDK 26.0.0.105、Node 24.14.1、CLI 1.3.0-stable。构建与安装仅在独立的固定预览工程执行，入口检查当前源码、预览签名和已安装包。下列复核依赖本机私有配置。操作手机前启动只读代理，交还前关闭代理并重验原映射。

```sh
export V="$PWD/artifacts/private/fullscreen-zoom-20261222"
export STARWARD_VALIDATION_DIR="$V" DEVECO_CLI_STUDIO_PATH=/Applications/DevEco-Studio.app
export NODE_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/tools/node" JAVA_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/jbr/Contents/Home"
export DEVECO_SDK_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/sdk"
export PATH="$NODE_HOME/bin:$JAVA_HOME/bin:$DEVECO_CLI_STUDIO_PATH/Contents/tools/ohpm/bin:$DEVECO_SDK_HOME/default/openharmony/toolchains:$PATH"
scripts/hm.sh doctor
python3 artifacts/private/ui-polish-20261221/phase9/digest.py
python3 -B "$V/stage.py"
(cd "$V/preview" && devecocli build clean && scripts/hm.sh build)
scripts/hm.sh lint && scripts/hm.sh test
python3 -B "$V/verify.py" fixed
# 仅在确认固定预览只读代理与 USB 映射后执行
(cd "$V/preview" && scripts/hm.sh run --skip-build)
```

- **构建与自审。** `base-build.log` 与 `fourth-build.log` 均为 clean 后完整构建。交付包 0 错误，32 条既有 ArkTS 警告按文件、行列、内容与次数比较相同。前两次编译发现自定义尾随闭包和 SaveButton 不支持直接挂转场，改由普通 ArkUI 容器承接。第三版真机发现上层容器提前卸载截断普通控件淡出，第四版把转场移到直接出入树的节点，保存控件单独卸载。
- **静态与单元测试。** `approved-lint.log` 和 `lint.json` 为 0 错误、0 警告，保留信纸和取色背板两项既有性能建议。`approved-test.log`、`local-test-summary.json`、`approved-results.txt` 归档并核对 Hypium 真实结果 `entry/.test/default/intermediates/test/coverage_data/test_result.txt`，836/836 通过，失败、错误、忽略均为 0。私有副本反转窗口中心偏移符号后，`scripts/hm.sh test StarwardVisualsTests` 的 22 项中短轴居中、非对称边界两项按预期失败，见 `mutation/mutation.log`。已恢复该副本，实验版本未安装。
- **签名与启动。** `fourth-verify.log` 核对 475 个源码与资源文件、固定 HTTPS 端点和 CA、调试模式、SDK 验签与 Profile、唯一 USB 目标及已装预览包。`fourth-install.log` 确认覆盖安装并启动 `com.sitkin.starward.preview`。交付 HAP SHA-256 为 `f769f99ec0b9b236f54f359cdd3be93a87efb0e1d3a4650839b719dd819f1839`。未构建或安装正式包。
- **连续帧。** 用 DevEco 真机投屏记录第 4 题打开、放大、单击隐藏和呼回、双击复位、单击返回。雾白和深空各 124 帧，原始 693 × 1496，平均 12.8 和 12.6 帧/秒。关闭开始至动画完成分别为 275 和 271ms。取完成后最接近 300ms 的帧作参照，模态离开后 500ms 内各采到 4、6 帧。主按钮、按钮阴影和输入区的 RGB 平均绝对差均为 0，星轨区域最高分别为 0.074 和 0.130（0–255，向上取整到三位小数）。未见回亮、爆框或重影。投屏接收时间有延迟，采样不能覆盖每个物理刷新帧。原始记录与区域计算见 `$V/{light,dark}-final.{frames,raw,close}`、`$V/{light,dark}-final-analysis.log`。
- **手势与相册。** 用 UiTest 的单击、双击、长按、滑动和系统双触点输入，逐状态读取预览包树并用 `snapshot_display` 留存 1260 × 2720 原图。见 `$V/phone/`、`light-screens.log`、`dark-screens.log`、`light-pages.log`、`theme-light.log` 和 `save-final.log`。实点顶栏空白和胶囊倍率均可切换沉浸。最终包从隐藏状态呼回后点击原生 SaveButton，`phone/save.log` 中授权和错误码均为 0，关闭文件前已核对 1,581,800 字节，`phone/save-receipt.png` 显示成功提示。前一版还实存一张方图，共新增两张，未删除照片。

- **视口边缘。** `verify-shots.log` 核对 42 张原始 PNG。UiTest 树顶端按可交互区从 124px 计，原图可见画面铺至系统栏后方。雾白方图 320% 拖至下边时，树中底坐标为 2719，屏高 2720。原图最后两行的 RGB 逐像素一致，末行标准差 45.422，未见底色空边。控件树与原图核验结果均保留在 `checks/viewer-geometry.csv` 与 `checks/verification.json`。
- **隔离网络与交还。** 固定预览库通过本机 TLS 代理读取。仅放行认证和文件令牌所需的 POST，另 6 次 POST 被拦截。用 `phase9/digest.py` 在只读事务中逐表执行 `SELECT * ORDER BY id` 并计算行数及 SHA-256。场次分配、关卡进度、答题提交、通知回执、线索解锁、玩家奖励和首页信浏览分别为 19、30、56、4、6、0、5 行。`before.sha`、`guarded-after.sha`、`after.sha` 用 `cmp` 比较完全一致。已停用代理，恢复固定预览 USB 反向映射，核实原账号与雾白「启程 → 待赴」。见 `guard.log`、`usb-restored.log`、`restore-home.log`、`phone/handover.png` 和 `verify-installed.log`。未做生产联调。

复核保存在本机的真机证据时，将 `MEDIA` 设为本次交付目录 `previews/media-v9` 的绝对路径。下列命令读取已归档的截图、控件树、日志和摘要，无需再次保存照片。

```sh
uv run --offline --no-project --with pillow --with numpy python -B "$V/verify_shots.py"
uv run --offline --no-project --with pillow --with numpy python -B "$V/frames.py" light-final 90 121 08-light-shrink-and-close-filmstrip.png
uv run --offline --no-project --with pillow --with numpy python -B "$V/frames.py" dark-final 87 118 09-dark-shrink-and-close-filmstrip.png
```

## 2026-12-22 云端邀请、全局首页信和音频

本地基线为鸿蒙 `88ec5d2`、PocketBase 和管理端 `23f8fdc`、运营页 `2789544`、玩家 Web `cd7bcd0`，均含本次工作树增量。使用 API 26、DevEco Studio 26.0.0.851 及配套运行时。下列构建命令依赖本机私有预览配置、签名和 USB 设备，工作目录为鸿蒙仓库根。一次性库和服务端私钥已清理，重做隔离联调须重新准备相应库及 CA。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/letter-delivery-20261222"
export DEVECO_CLI_STUDIO_PATH=/Applications/DevEco-Studio.app
export NODE_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/tools/node" JAVA_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/jbr/Contents/Home"
export DEVECO_SDK_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/sdk"
export PATH="$NODE_HOME/bin:$JAVA_HOME/bin:$DEVECO_CLI_STUDIO_PATH/Contents/tools/ohpm/bin:$DEVECO_SDK_HOME/default/openharmony/toolchains:$PATH"
scripts/hm.sh lint
scripts/hm.sh test
for mode in trial release fixed; do
  python3 "$STARWARD_VALIDATION_DIR/packages/preview.py" "$mode" "$mode-final" stage build
  python3 "$STARWARD_VALIDATION_DIR/verify.py" "$mode"
done
python3 "$STARWARD_VALIDATION_DIR/packages/preview.py" fixed fixed-final install
```

- **宿主机。** `final-lint.log`、`lint.json` 为 0 错误、0 警告及 2 项原有模糊性能建议。`final-test.log` 和 `local-test-summary.json` 对照 Hypium 的 `entry/.test/default/intermediates/test/coverage_data/test_result.txt`，830 项全过，0 忽略。测试编译的 29 条 ArkTS 警告与本轮首份日志按文件、消息和次数比对一致。另见 `slot-test-before.log`，在收藏页只剩一个自动展示名额时，大厅候选曾挡住全局信。修复前新增用例单独失败，按页面先筛选后计数，最终全量通过。
- **编译与验签。** 两个 Debug 预览工程用 `scripts/hm.sh build`，预览 Release 用配套 Hvigor 的 `buildMode=release assembleHap`。见 `packages/{trial,release,fixed}-final-build.json` 与 `{trial,release,fixed}-verify.log`。三份 HAP 均核对包名、端点、CA、475 份源码资源和 SDK 工具 `verify-app`、`verify-profile`。两份最终 Debug 的 `ets/modules.abc` 摘要一致。Release 仅构建和验签，未安装，未生成正式发布包。
- **安装与恢复。** 独立调试包用本地设备替身模拟通知身份，日志为 `packages/push-device-double-*.json`。固定预览从当前原始工作树重建，已确认移除替身。核对唯一在线 USB 和已安装的 `com.sitkin.starward.preview` 后执行 `scripts/hm.sh run --skip-build`。`packages/fixed-final-install.json` 记录安装和拉起，`return-check.json` 记录固定预览账号、HTTPS、USB 映射和系统动效恢复。保留固定库原有来信待查看。
- **网络和交互。** 真实隔离 PocketBase 采用一次性容器、内存库及专用账号。用系统启动 URI、通知操作、UiTest 及系统音频状态核验。`events.jsonl` 记录 8 次成功和 1 次失效的匿名邀请读取，9 次认证定向取信含 2 次预期的 404，全局列表 32 次成功。10 封信的回执均为 200，10 个不同请求标识均与返回值匹配。隔离账号入场一次，未提交答案。测试替身退出时另有一次未匹配的匿名 POST 返回 404，未验证真实推送解绑。真机图在 `shots/`，几何数据在同级目录的 `*-geometry.json`。见[逐状态结果](feature-acceptance-matrix.md#2026-12-22-云端邀请全局首页信和音频)。

### 跨仓库联测

在各自仓库执行。浏览器使用本机 Chromium，管理后台使用 `docs/live-editor-preview.md` 的双端开发服务。运营页的 `EXPECTED_STORE_URL` 来自构建所用的固定应用市场地址，截图只保存在本机。

```sh
# sitkin-pb-backend-management
PB_PUSH_VALIDATE_OPENSSL=1 STARWARD_PROGRESS_NATIVE_CHECKOUT="$PWD/../starward_hm" PB_DOCKER_IMAGE=questions-pocketbase:0.40.1-minigame-arm64 pnpm test:backend
pnpm check:contracts && pnpm test:admin && pnpm build
uv run --offline --no-project --with playwright==1.64.0 python tests/home-letter-preview-browser.py
# starward_operations
pnpm test && pnpm typecheck && pnpm build && pnpm check:dist
# 在另一个终端启动 pnpm preview 后，使用本机邀请测试配置
export EXPECTED_STORE_URL="$(node --env-file=.env.local --input-type=module -e 'process.stdout.write(new URL(process.env.VITE_INVITE_TEST_URL).href)')"
uv run --offline --no-project --with playwright==1.64.0 python tests/capture-deeplinks.py "$STARWARD_VALIDATION_DIR/operations" --test-invite
# questions-web
HOME_LETTER_SHOTS="$STARWARD_VALIDATION_DIR/web-verified-shots" caffeinate -i pnpm verify:release
```

- 后端 224 项、管理端 224 项均通过且无跳过，契约和后台构建通过。三份前向迁移仅在隔离环境执行。核对云端制卡、受众限制、改绑前后二维码、频次、推送去重和出队复验。推送只允许已订阅个人旅途通知且符合条件的指定玩家。预览跨端 7 个场景通过，另测模拟推送权限、取消和确认入队计数。日志见 `/tmp/starward-letter-backend4.log`、`/tmp/starward-letter-admin6.log`、`/tmp/starward-letter-admin-browser3.log`。
- 运营页 39 项测试、类型检查、构建和产物检查通过。22 个浏览器用例涵盖旧卡、纯短码、短链、微信引导、超时和隐私。另在私有副本反转短码输出条件，16 项中 11 项按预期失败，恢复后通过。日志见 `/tmp/starward-letter-ops2.log` 和 `/tmp/starward-letter-ops-browser2.log`。
- **Web 完整验证通过。** 云壳放行后，用 Node 24.13.0 和 pnpm 10.28.2 重跑 `pnpm verify:release`，退出码为 0。格式、样式、动效、lint、预览与正式构建及产物核对均通过。83 组 558 项单测、Chromium 199 项、移动 WebKit 41 项全部通过。浏览器回归使用模拟业务响应。保留既有 `network-preview.tsx` 热更新提示。日志为 `web-release-after-allow.log`，截图见 `web-verified-shots/`。
- **线上只读探测和开发域名复测。** 放行前曾遇到证书链错误及云壳 403，使用开发页来源也未解决。放行后原脚本按默认配置请求 `https://api.sitkin.top/api/questions/v1/me`，匿名 GET 如期返回 401。从 `http://local.sitkin.top:5173` 打开的 Chromium 页面返回 200，跨域匿名请求同样可读取 401，未重定向。详见 `web-origin-after-allow.log`。未修改 API 地址、证书校验或状态码断言。本次未做线上登录业务验收、远端 CI 或部署。

## 2026-12-21 选择题未选提交引导

DevEco Studio 26.0.0.851、SDK 26.0.0.105、CLI 1.3.0-stable。使用本机已有的私有预览工程和调试签名，构建前同步本轮工作树，保留私有隔离端点和 CA。主工程执行 CodeLinter 和 Hypium。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/choice-prompt-20261221"
export DEVECO_CLI_STUDIO_PATH=/Applications/DevEco-Studio.app
export NODE_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/tools/node" JAVA_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/jbr/Contents/Home"
export DEVECO_SDK_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/sdk"
export PATH="$NODE_HOME/bin:$JAVA_HOME/bin:$DEVECO_CLI_STUDIO_PATH/Contents/tools/ohpm/bin:$PATH"
(cd "$STARWARD_VALIDATION_DIR/preview" && devecocli build clean && scripts/hm.sh build)
scripts/hm.sh lint && scripts/hm.sh test
python3 "$STARWARD_VALIDATION_DIR/verify.py" fixed
python3 artifacts/private/ui-polish-20261221/phase9/digest.py
```

- **构建与测试。** `base-build.log`、`stable-trial-build.log` 和 `final-build.log` 均构建成功，32 条 ArkTS 警告按源文件、内容和次数比对一致。`lint.json` 为 0 错误、0 警告、2 项已有的模糊性能建议。`final-result.txt` 归档自 `entry/.test/default/intermediates/test/coverage_data/test_result.txt`，820 项全部通过，0 失败、错误或忽略。新增 7 项。私有副本反转有效选项判断时，`scripts/hm.sh test GameplayPageCoordinator` 4 项中 2 项按预期失败，见 `mutation/results.txt`。实验版本未装机。
- **签名与安装。** `stable-check.log` 与 `final-check.log` 核对了 475 份源码和资源、独立 CA、端点、签名、Profile 及唯一在线 USB。两包 `ets/modules.abc` 的 SHA-256 一致。固定包安装前重验并比对 `final-preinstall.log`，随后在私有预览工程执行 `scripts/hm.sh run --skip-build`，见 `final-install.log`。设备记录 `com.sitkin.starward.preview` 更新时间为 16:46:11，HAP SHA-256 为 `a33dbc8c2777f1d699fd3fb6d0bfe808502074f97ab958f38b5a1a46e25d23a2`。根签名配置摘要一致。
- **直板机。** 固定账号只有一道已答选择题，实拍改用一次性 PocketBase、独立账号和 CA。用 UiTest 在未选时点提交，检查 `gameplay-choice-status`、四个未选 Radio 和无顶部校验，再分别关闭、手动重开、回填。四份 `final-0*.png` 与同名控件树对应。DevEco 投屏的 `final-light-close` 和 `final-dark-close` 分别保留 55、52 个有效采样帧，复核了标题随面板退出。详见[逐状态结果](feature-acceptance-matrix.md#2026-12-21-选择题未选提交引导)。
- **网络与交还。** `guard.log` 中无入场或作答请求。恢复固定账号后，关闭首页信产生的 3 次回执均由本机代理拦截，未到达后端。临时库 `trial-before.sha` 与 `trial-stopped.sha` 一致，作答表始终 0 行。固定库 `before.sha`、`guarded-after.sha` 与恢复原 USB 映射后的 `after.sha` 七表全行摘要一致。已核对固定账号和雾白待赴，移除一次性容器、库与临时密钥。未向生产环境发起请求。

## 2026-12-21 答题页图片关闭闪烁

本轮只在私有预览工程构建签名包。主工程执行静态检查和 Hypium，根签名配置及正式包保持原状。固定 DevEco Studio 26.0.0.851、SDK 26.0.0.105、CLI 1.3.0-stable。复核使用已准备的私有工程、固定调试签名和配套运行时。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/close-flash-20261221"
export DEVECO_CLI_STUDIO_PATH=/Applications/DevEco-Studio.app
export NODE_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/tools/node" JAVA_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/jbr/Contents/Home"
export DEVECO_SDK_HOME="$DEVECO_CLI_STUDIO_PATH/Contents/sdk"
export PATH="$NODE_HOME/bin:$JAVA_HOME/bin:$DEVECO_CLI_STUDIO_PATH/Contents/tools/ohpm/bin:$PATH"
(cd "$STARWARD_VALIDATION_DIR/preview" && devecocli build clean && scripts/hm.sh build)
scripts/hm.sh lint && scripts/hm.sh test
python3 artifacts/private/ui-polish-20261221/phase9/digest.py
```

工作目录下 `base-build.log` 和 `approved-build.log` 为原包源码与交付源码各自 clean 后的全量构建。交付包 0 错误，32 条 ArkTS 警告按文件及内容比对无新增。`lint.json` 0 错误、0 警告、2 条原有模糊建议。`approved-results.txt` 归档自 `entry/.test/default/intermediates/test/coverage_data/test_result.txt`，813 项通过，0 失败、0 忽略。临时去掉编辑守卫后 `scripts/hm.sh test GameplayOverlayGate` 12 项中草稿保护用例按预期失败，恢复后重跑全量。变异版本没有安装。

安装前核对 475 份源码和资源、`com.sitkin.starward.preview`、签名归属、CA、隔离端点及唯一在线 USB。私有预览目录执行 `scripts/hm.sh run --skip-build` 安装启动成功，见 `approved-check.log`、`approved-install.log`。HAP SHA-256 为 `3658fd5987ff37b90d6e53bc89da60693f3eeb4d365f44c4da0075ff5311879d`。系统安装更新时间 16:12:49，已核对固定账号、雾白待赴和原 USB 映射。只读代理拦截首页信写入，`before.sha`、`guarded-after.sha` 与复原后 `final.sha` 七表按 id 排序的全行摘要一致。

同一台 1260×2720 直板机，UiTest 操作第 4 题与组合线索，DevEco 投屏采集原始 JPEG。以设备完成回调为零点，用首包时间和单调接收时间估计帧位置。主录像有效约 9–12 fps。保留每个样本，未补帧。时钟、星轨光晕和背景动效照常运行。脚本 `probe.py`、`evidence.py`、`strips.py`、`layout.py`、`proof.py` 及原始流保存在工作目录。私有交付目录 `scratch/previews/media-v8/` 下 `frames/<场景>/` 含时间、区域、相邻差分、完成和静置对照，`checks/` 含全尺寸图、控件边界和模糊对照。雾白与深空各两次单图关闭，开始至完成回调 273–291 ms，继续 4–7 ms 到消失。未发现底栏恢复亮度或独立的整屏色温跳变。不能由投屏推断 RenderService 内部执行次数。未测生产环境。业务与视觉范围见[验收对照](feature-acceptance-matrix.md#2026-12-21-答题页看图前后保持底页原貌)。

## 2026-12-21 媒体磨砂与安全保存

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/ui-polish-20261221/phase10"
scripts/hm.sh build && scripts/hm.sh lint && scripts/hm.sh test
(cd artifacts/private/ui-polish-20261221/preview && scripts/hm.sh build)
python3 artifacts/private/ui-polish-20261221/phase9/verify.py
(cd artifacts/private/ui-polish-20261221/preview && scripts/hm.sh run --skip-build)
```

DevEco Studio 26.0.0.851、SDK 26.0.0.105、CLI 1.3.0-stable。另执行 `devecocli build clean` 后重跑根构建，`build-clean.log` 的 32 条警告与第七轮同位置同内容，含 3 条首页信重复 ID。预览 `preview-build.log` 的 29 条与第九轮相同。编译器把 createAsset 标为常驻权限接口，对该行按 SDK 明示的 SaveButton 例外做局部标注，不增加应用权限。Lint `lint.json` 为 0 错误、0 警告、2 条性能建议，涉及既有信纸和本轮图片色彩背板。Hypium `hypium-result.txt` 与 `local-test-summary.json` 为 806/806，失败、错误、忽略均 0。反转保存锁后单测如期失败，已恢复并运行全量。

私有预览包 `com.sitkin.starward.preview` 的 475 份源码和资源、签名、Profile、隔离配置、CA、唯一在线 USB 核验通过，安装启动成功。HAP SHA-256 为 `6cce9d51522ef437cf3159df236b8f9829718b81c2d92f8fd038a87f31b39d63`。实拍与原始树保留于上述私有目录。`save.log` 记录取消、授权成功、相册文件关闭及校验长度 127850 字节，不记录路径。`snow`、`space` 为 DevEco 投屏插件连续帧，`close.log` 中 6 次模态消失为 286–314 ms。`guard.py` 在验收期间拒绝业务写入，结束后还原固定映射。第九轮只读 `digest.py` 的七表结果 `before.sha`、`guarded-after.sha`、`after.sha` 与 `final.sha` 相同。见[逐状态结果](feature-acceptance-matrix.md#2026-12-21-媒体磨砂控制与保存图片)。

## 2026-12-21 看图关闭计时与逐帧核验

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/ui-polish-20261221/phase9"
scripts/hm.sh build && scripts/hm.sh lint && scripts/hm.sh test
(cd artifacts/private/ui-polish-20261221/preview && scripts/hm.sh build)
python3 "$STARWARD_VALIDATION_DIR/verify.py"
(cd artifacts/private/ui-polish-20261221/preview && scripts/hm.sh run --skip-build)
```

根工程与私有预览各 29 条既有 ArkTS 警告，按路径、行列和内容与第八轮比较一致。Lint 0 错误、0 警告，原信纸模糊建议 1 条。一次测试明细少 1 条，保留为 `incomplete.txt` 且判无效。原样重跑后 `hypium-result.txt` 和 `local-test-summary.json` 一致，802/802，失败、错误、忽略均为 0。私有预览 474 份源码与资源一致，包名、签名、Profile、调试模式、隔离地址、CA 和唯一在线 USB 设备核对通过。仅覆盖安装启动 `com.sitkin.starward.preview`，HAP SHA-256 为 `9853f104bcce793cd098d94aa7bdc320cb1a47b5eda6ab18a9efa08d8d7d353f`。

私有目录中 `guard.py` 在固定 USB 映射上阻止业务写入，`digest.py` 对七表按 id 排序的全行取摘要。已复原映射。沿用第八轮 `Frames.java` 和 DevEco 投屏插件请求 60 fps。运行 `inspect_frames.py` 解码原流，`export.py`、`multi_export.py` 导出，`check.py` 校验原像素和视频时间。雾白 `snow` 149 帧，深空 `space` 147 帧，组合图 `multi` 64 帧，平均 13.96、13.59、9.89 fps。无补帧。胶片以首个选中样本为零点，视频时间取主机接收时间。设备仅在隔离环境通过 `hdc shell hilog -x -T StarwardImageClose` 核验关闭动画入口、完成回调与模态消失耗时，记录见 `close.log`。单击识别等待、渲染及投屏延迟另计，不以胶片推算触摸响应时间。见[逐状态结果](feature-acceptance-matrix.md#2026-12-21-看图器关闭与源图交接)。

## 2026-12-21 图片裁切与共享阴影

根目录复核使用固定工具链，原始报告保留在以下私有目录。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/ui-polish-20261221/phase8"
scripts/hm.sh build && scripts/hm.sh lint && scripts/hm.sh test
```

根工程 Debug 和私有预览均成功，各 29 条 ArkTS 警告。按相对路径、行列与第七轮比较，无新增。Lint 为 0 错误、0 警告，另有原信纸模糊建议 1 条。中间一次 Hypium 报告混入系统日志，记录数不匹配，保留为 `incomplete.txt` 并判无效。最终版本 `local-test-summary.json` 与 `hypium-result.txt` 均为 799/799，失败、错误、忽略均为 0。新增缩放代次、捏合与阴影透明度断言，扩展共享配对检查。

同步私有工程的变更源码，保留本机隔离配置、CA 与签名。运行 `artifacts/private/ui-polish-20261221/preview/scripts/hm.sh build`。沿用上轮 `verify.py`，设备列表过滤 Offline 后与普通列表核对，确认唯一在线 USB 真机。474 项源码、HAP 签名、Profile、包名、隔离端点及 CA 一致。仅私有工程执行 `scripts/hm.sh run --skip-build`。安装启动的 `com.sitkin.starward.preview` SHA-256 为 `99064a31dc6865e2e613d98566a5b340eab5d680f9141ab30ce9ed48a778b4ea`。

DevEco Studio 投屏插件视频通道缺类，改以 `Frames.java` 请求 60 fps 的连续图像流，按接收时间导出可变帧率视频。最终雾白 `snow` 140 帧、深空 `space` 153 帧，实际全段约 13.6 fps。横图为 `widezoom`、`nightwide`，捏合后拖动为 `pan3`。各自保留 `.raw`、`.frames`、JPEG 与毫秒索引。`measurements.txt` 为相对落定图的拟合估计，非系统动画回调。胶片逐格比对原始解码图，视频解码帧数相同且时间戳误差低于 0.5 ms。取证不能代替逐刷新帧原生分辨率测量。[逐状态结果](feature-acceptance-matrix.md#2026-12-21-图片缩放裁切与共享画框)

## 2026-12-21 媒体开合防闪

在仓库根目录运行以下命令，保留真实报告和编译日志。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/ui-polish-20261221/phase7"
scripts/hm.sh build && scripts/hm.sh lint && scripts/hm.sh test
```

根工程 Debug 成功，ArkTS 报 32 条警告，其中 3 条为首页信两种模板已有的同名节点。私有预览 Debug 成功，29 条警告。Lint 为 0 错误、0 警告，另有信纸模糊建议 1 条。Hypium 的 `hypium-result.txt` 和 `local-test-summary.json` 均为 797 项通过，失败、错误和忽略均为 0。新增用例覆盖关闭途中保留显示引用、重开和过期回调。

沿用第六轮私有工程、签名和只读代理。同步 `entry/src` 时排除 `integration.json` 与 `integration-ca.pem`。私有工程执行 `scripts/hm.sh build` 后，从根目录运行 `python3 artifacts/private/ui-polish-20261221/verify.py`，验签并核对包名、隔离端点、CA、USB 和 474 项同源文件。仅在私有工程运行 `scripts/hm.sh run --skip-build` 安装启动。验收包 SHA-256 为 `7c99b7e2abada6e2551da71499a0bce5382a0840673d899e45adec75651406cd`。

设备无 `aa screenrecord`，使用 DevEco Studio 投屏插件的 `startImageScreenCapture` 连续采集，保留原顺序和接收时间。上述目录的 `light`、`dark`、`lightvideo`、`darkvideo` 各有原始流、帧索引和 JPEG 目录。按同一固定区域复核清晰度变化，结合共享图轮廓和整屏亮度逐帧检查。采样间隔可变，未插帧。见[逐状态记录](feature-acceptance-matrix.md#2026-12-21-媒体预览渐进磨砂)。

## 2026-12-21 看图器共享转场与识图

证据目录为 `artifacts/private/ui-polish-20261221/phase6`。根工程保持原有本机配置，复查命令如下。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/ui-polish-20261221/phase6"
scripts/hm.sh build && scripts/hm.sh lint && scripts/hm.sh test
```

主工程和私有预览 Debug 均构建成功，29 条 ArkTS 警告与第五轮按相对文件、行、列对照一致。Lint 的 `lint.json` 为 0 错误、0 警告，原有信纸模糊建议 1 条。核对 `local-test-summary.json` 和 `hypium-result.txt`，796 个用例全部成功，失败、错误、忽略均为 0。临时换回按舞台计算平移的旧公式，`limitsPanningToOverflowOfEachFittedAxis` 检出短边越界 36vp，恢复后重跑全量通过。

沿用第五轮私有预览工程，排除隔离配置与证书同步源码。私有 `verify.py` 核对 474 个文件、HAP、Profile、调试标记、隔离端点、CA 和已连接 USB 目标，通过后在预览工程执行 `scripts/hm.sh run --skip-build`。见 `preview-build.log`、`verification.log`、`install.log`。仅覆盖安装 `com.sitkin.starward.preview`，浏览固定库期间临时拦截业务写入。交互范围见[看图器逐状态记录](feature-acceptance-matrix.md#2026-12-21-看图器贴图画框共享转场和系统识图)。

核验日期：2026-10-27。本文是工程创建前的工具与模板核验，不代表应用已经构建、签名或通过测试。实际执行结果以 `docs/toolchain-and-tools.md` 或首切片验收记录为准。

## 2026-12-21 双主题媒体预览

在仓库根目录使用本机固定工具链，报告写入私有目录。复验时另选空目录保留原始结果。

```sh
export STARWARD_VALIDATION_DIR="$PWD/artifacts/private/ui-polish-20261221/phase5"
scripts/hm.sh build && scripts/hm.sh lint && scripts/hm.sh test
```

- Debug 构建成功；`build.log` 中 29 条 ArkTS 警告的文件、行、列与上一轮完全一致。`lint.json` 为 0 错误、0 警告，保留 `NarrativeLetterSubcomponents.ets:186` 的一条既有建议。`local-test-summary.json` 与 Hypium 原始 `test_result.txt` 核对：792 项成功，失败、忽略均为 0。
- 私有预览工程在 `artifacts/private/ui-polish-20261221/preview`。同步 `entry/src` 时排除本机 `integration.json` 与 `integration-ca.pem`，在预览工程执行 `scripts/hm.sh build`。核对 472 个源文件、签名、Profile、预览包名、CA、端点和 USB 目标后，使用该工程 `scripts/hm.sh run --skip-build` 安装并启动。对应 `preview-build.log`、`verification.log`、`install.log`。未构建或安装正式发布包。
- 真机证据为同目录 `proof-*.png` 及同名 UiTest 布局树。使用固定预览账号已完成场次，业务写入由临时只读转发拦截；不在固定库构造媒体或故障数据。具体范围见[逐状态验收](feature-acceptance-matrix.md#2026-12-21-双主题媒体预览)。

## 2026-12-15 星海信笺封面文案

在[三款新样式](#2026-12-15-星海信笺三款新样式)的私有预览工程复验，保留各自的隔离环境和预览签名。沿用下节的 `ROOT`、`WORK`、Studio 环境与 Hvigor 命令。仅将 `entry/src/main/ets/` 和 `entry/src/test/` 的 ArkTS 源文件同步到 `$WORK/debug`、`$WORK/release` 对应目录。两份工程各 387 个文件均与工作树的 SHA-256 清单一致。

本轮证据目录为 `RUN="$WORK/covermeta7-Z5KTaH"`。复跑时新建 `RUN`，全量测试前移走上次生成的 `test_result.txt`，将下节验报、静态检查和引擎日志的输出分别改到 `$RUN/local-test-summary.json`、`$RUN/lint.json`、`$RUN/codelinter.json`、`$RUN/codelinter-engine.log`。两种构建均在各自预览工程运行，另用 SDK `hap-sign-tool.jar` 的 `verify-app` 和 `verify-profile` 逐包验签。

| 分项 | 结果与证据（相对本轮证据目录） |
| --- | --- |
| 数据和文案 | `contract-check.json`、`source-manifest.json`：只读核对后端与 Web 工作树，七个键名、后端上限和 Web 默认文案一致。未进行网络联调。 |
| Hypium | `test_result.txt`、`local-test-summary.json`：783 项通过，失败、错误、忽略均为 0。原 777 项全部保留，新增 6 项覆盖解码、非法输入、首码点、长签和邮戳回退。 |
| codelinter | `arkPerfCheck.log` 记录 311 个主源码文件。CLI 与引擎两份报告均为 0 错误、0 警告，另有 1 条原有图片模糊优化建议。 |
| 构建和签名 | `debug-build.log`、`release-build.log`、`packages.json`：两份 `com.sitkin.starward.preview` 均成功编译、打包、签名和验签。已核对调试标志、隔离配置、字节码与压缩包完整性。每种构建各有 29 处非本次改动文件的 ArkTS 编译告警，预览 Release 另有混淆配置提示。 |

未操作设备、安装应用或启动后端。青瓷方印、来邮水印、长文案省略及启封按钮的实际效果仍按[逐状态验收表](feature-acceptance-matrix.md#2026-12-15-星海信笺封面文案)另验。

## 2026-12-15 星海信笺三款新样式

青瓷松烟、暮霭暗香、远方来邮沿用现有授权阅读会话。以当前工作树（含未提交的沉浸式首页信）准备两个私有预览工程，复用本机预览签名与隔离配置；不在仓库根目录执行会初始化签名配置的包装命令。两份工程的 `entry/src` 下 386 个 ArkTS 文件均与工作树逐一比对一致，模块清单未改。SDK 26.0.0.105，Studio 配套 Node 24.14.1。

在仓库根目录设置环境，以下命令复用本轮已准备好的预览工程。重复执行静态检查时换用新的输出文件名。

```sh
export ROOT="$PWD" WORK="$PWD/artifacts/private/letter-literary-20261215-SmKvup"
export STUDIO=/Applications/DevEco-Studio.app/Contents
export NODE_HOME="$STUDIO/tools/node" JAVA_HOME="$STUDIO/jbr/Contents/Home"
export DEVECO_SDK_HOME="$STUDIO/sdk" DEVECO_CLI_STUDIO_PATH=/Applications/DevEco-Studio.app
export PATH="$NODE_HOME/bin:$JAVA_HOME/bin:$STUDIO/tools/ohpm/bin:$PATH"
HVIGOR="$STUDIO/tools/hvigor/bin/hvigorw"
(cd "$WORK/debug" && "$HVIGOR" test -p module=entry -p coverage=false --no-daemon &&
  python3 "$ROOT/scripts/verify-test-result.py" entry/.test/default/intermediates/test/coverage_data/test_result.txt "$WORK/local-test-summary.json")
(cd "$WORK/release" && devecocli check lint entry/src/main/ets --config-path code-linter.json5 \
  --product default --format json --output-path "$WORK/lint-final.json")
(cd "$WORK/release" && logPath="$WORK/codelinter-engine.log" "$NODE_HOME/bin/node" \
  "$STUDIO/plugins/codelinter/run/index.js" -c code-linter.json5 -p default -f json \
  -o "$WORK/codelinter.json" -e error,warn entry/src/main/ets)
for mode in debug release; do
  (cd "$WORK/$mode" && "$HVIGOR" --mode module -p product=default -p module=entry@default \
    -p buildMode="$mode" assembleHap --no-daemon) || break
done
```

- Hypium 实际报告：777 项通过，失败、错误、忽略均为 0。单独的隔离变异检查将非空文案判定反转，目标用例如期失败，验报脚本拒绝该报告。还原隔离副本后复跑正常源码全量通过。
- `lint-final.json` 与 `codelinter.json` 按严重级别核对均为 0 错误、0 警告。原有图片氛围模糊调用有 1 条优化建议；不是警告。Debug 的 Hvigor 编译器另有既存告警，未定位到本轮信笺代码。
- Debug、预览 Release 均完成 `CompileArkTS`、`PackageHap`、`SignHap`，结果见 `$WORK/debug-build.json`、`$WORK/release-build.json`。两份 `entry/build/default/outputs/default/entry-default-signed.hap` 均为 `com.sitkin.starward.preview`，核对了调试标志、模块方向、字节码、隔离配置与压缩包完整性。
- 未安装、启动或操作手机，未运行后端、联调网络或验收真机画面。三端竖屏对照范围见 [逐状态验收表](feature-acceptance-matrix.md#2026-12-15-星海信笺--青瓷松烟暮霭暗香远方来邮)。

## 2026-12-15 首页信排队与预加载

本轮只构建默认方向的 `com.sitkin.starward.preview`。Release 编译也使用该包名，未安装 Release 产物。运行环境为 API 26、Studio 26.0.0.851、SDK 26.0.0.105、Node 24.14.1。以下命令在仓库根目录执行，依赖本机私有的预览工程、签名和隔离配置。

```sh
W="$PWD/artifacts/private/home-immersive-20261215/phase3b"
STARWARD_VALIDATION_DIR="$W/final" scripts/hm.sh test
STARWARD_VALIDATION_DIR="$W/final" scripts/hm.sh lint
python3 "$W/preview.py" trial v2 stage build
python3 "$W/preview.py" release release-final stage build
python3 "$W/preview.py" fixed handoff stage build
export V="${V:?请先将 V 设为本次真机原图目录 verify-phase3b 的绝对路径}"
python3 "$W/evidence.py" packages
python3 "$W/evidence.py" screenshots
```

| 验证项 | 结果与私有证据 |
| --- | --- |
| 全量 Hypium | `entry/.test/default/intermediates/test/coverage_data/test_result.txt` 逐项和尾部统计一致。770 项通过，失败、错误、忽略均为 0。首页信 30 项。`$W/final/local-test-summary.json`。 |
| 失败检出 | 仅在私有副本中反转强制信跳过判断，运行 `scripts/hm.sh test 'HomeLetter#showsRingAt2500AndSkipsARequiredDownloadWithoutReceiptOrRetry'`。校验实际报告为 1 项失败，随后恢复副本并比对源码。`$W/mutant-report/local-test-summary.json`。 |
| codelinter | 0 错误、0 警告、1 条既有建议，位于 `NarrativeLetterSubcomponents.ets:183`。`$W/final/lint.json`。 |
| Hvigor 与验签 | 调试构建调用 `scripts/hm.sh build`。Release 使用 Studio 的 `hvigorw --mode module -p product=default -p module=entry@default -p buildMode=release assembleHap --no-daemon`。三份产物均完成 ArkTS 编译、签名，ArkTS 警告均为 0。SDK 分别验证 HAP、Profile，核对预览包名、默认方向、端点和 CA。三份工程的 384 个 ArkTS 文件与工作区一致，隔离与固定调试包的 `modules.abc` 相同。见 `$W/{v2,release-final,handoff}-build.json` 和 `$W/checked-builds.json`。 |
| USB 安装与启动 | 仅在各自 HTTPS 映射就绪后分别执行 `python3 "$W/preview.py" trial v2 install`、`python3 "$W/preview.py" fixed handoff install`。脚本先校验产物，再调用 `scripts/hm.sh run --skip-build`。安装与启动均成功。见 `$W/{v2,handoff}-install.json` 和 `$W/handoff-state.json`。 |
| 网络与交互 | 独立 Docker 临时库加载后端只读路由。通过 HTTPS、UiTest 布局、系统无障碍树、真机截图与实际频次记录交叉确认。计时、复用、断流和回执分别见 `$W/native-timing-*.json`、`single-run.json`、`streams.json`、`ack-summary.json`、`skip-summary.json`、`receipts.json`。临时服务已停止，固定预览 USB 和账号已恢复。 |
| 视觉与范围 | `$W/verified-images.json` 对应 44 张竖屏真机原图和 21 张 Web 对照图，几何与无障碍抽样见 `$W/*-geometry.json` 和 `$W/*-semantics.json`。对照 Web `06e270f` 工作区和后端 `827c453` 工作区。未验证线上版本、生产签名、生产网络或其他方向。详见[逐状态验收](feature-acceptance-matrix.md#2026-12-15-首页信排队与预加载)。 |

## 2026-12-15 首页信沉浸版

本机私有证据根目录为 `artifacts/private/home-immersive-20261215`，以下用 `$P` 指代其绝对路径。API 26，使用项目脚本固定的 Studio 与 Node。对照 Web 和后端均为一期工作区内容，线上未核验。

| 执行位置和命令 | 已核实的结果 |
| --- | --- |
| 工程根目录 `STARWARD_VALIDATION_DIR="$P/final" scripts/hm.sh test` | `entry/.test/default/intermediates/test/coverage_data/test_result.txt` 逐例和尾部统计一致。757 项全部通过，失败、错误、忽略均为 0。`HomeLetter` 17 项。汇总为 `$P/final/local-test-summary.json`。 |
| 私有测试副本 `scripts/hm.sh test 'HomeLetter#hidesOnlyOptionalEmptyImmersiveActions'` | 反转按钮可关闭条件后 1 项运行、1 项失败。恢复副本且与源码逐字节比对，再运行上述全量测试。 |
| 根目录 `STARWARD_VALIDATION_DIR="$P/final" scripts/hm.sh lint` | `$P/final/lint.json` 记录 0 错误、0 警告、1 条既有建议，位于 `NarrativeLetterSubcomponents.ets:183`。 |
| 各私有预览工程 `scripts/hm.sh build` | 隔离包、横屏对照包和固定预览包均完成 ArkTS 编译与签名，ArkTS 警告为 0。安装前读取 HAP 的包名、调试模式及隔离端点，三个包均为 `com.sitkin.starward.preview`，`ets/modules.abc` 摘要一致。横屏仅在单独的预览副本声明启动方向。 |
| 核对包名后在对应目录 `scripts/hm.sh run --skip-build` | USB 直板机。隔离 HTTPS 转发到独立 PocketBase，采用只读实际路由、临时数据库和测试媒体。通过 `devecocli ui layout --format json --mode full`、UiTest、系统无障碍树和 `devecocli ui screenshot --path` 分开核对渲染与交互。 |

构建、安装的独立报告以 `v5`、`landscape`、`handoff` 为前缀，后接 `-build.json` 或 `-install.json`。同一私有目录中，`receipts.json` 为已核对的匿名回执，`geometry-and-fingerprints.json` 为原图尺寸、控件边界及摘要，`web-shots/` 为同数据 Web 对照。详见[逐状态验收](feature-acceptance-matrix.md#2026-12-15首页信沉浸版逐状态验收)。未执行正式构建和生产联调。

## 2026-12-04 浏览器 Deep Linking

在 API 26 主工程依次执行下列命令。测试与 lint 使用 `STARWARD_VALIDATION_DIR=artifacts/private/nfc-invite-deep-link`，本机日志与报告保存在同一目录。

| 命令 | 实际结果 |
| --- | --- |
| `scripts/hm.sh build` | 签名 debug HAP 构建成功。从 `entry/build/default/outputs/default/entry-default-signed.hap` 读取 `module.json`，确认独立的 `starward://invite` skill 含 `viewData` 和 `entity.system.browsable`，原有五条 skill 逐项一致。报告 `hap-module-check.json`。 |
| `scripts/hm.sh test` | Hypium 532 项全部通过，失败、错误、忽略均为 0。解析器 110 项，邀请协调器 54 项。新增 Deep Link 用例 30 项。报告 `local-test-summary.json`，逐例结果位于 `entry/.test/default/intermediates/test/coverage_data/test_result.txt`。 |
| `scripts/hm.sh lint` | 0 错误、0 警告，保留 `StarwardNarrativeLetter.ets` 的 1 条既有模糊效果建议。报告 `lint.json`。 |
| `git diff --check` | 通过。 |

在一台 USB 直板机上，用 `scripts/hm.sh run --skip-build` 安装同源码的签名隔离预览包。华为浏览器点击经 USB 转发的本机测试页，验证了三种状态。仅场次链接冷启动后恢复会话并进入指定场次。纯拉起链接复用原进程并保留当前场次。账号加场次链接在原进程中从首页打开指定场次。验收后在护照核对固定账号 `starward_preview`，返回启程首页并确认原 USB 映射。真机报告为 `artifacts/private/nfc-invite-deep-link/browser-device-check.json`。相机扫码落地页与实际定制邀请函页待实测。

## 2026-12-02 桌面卡片构建与测试

DevEco Studio 26.0.0.851、HarmonyOS SDK 26.0.0.105（API 26）、CLI 1.3.0-stable、Node 24.14.1。固定脚本的构建包装器退出 `spawn EPERM`，通过下列已安装的 Hvigor 和 codelinter 入口完成构建与检查。

```sh
export NODE_HOME=/Applications/DevEco-Studio.app/Contents/tools/node
export JAVA_HOME=/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
export PATH="$NODE_HOME/bin:$JAVA_HOME/bin:/Applications/DevEco-Studio.app/Contents/tools/ohpm/bin:$PATH"
export STARWARD_VALIDATION_DIR=artifacts/validation/desktop-widgets-20261202/final

scripts/hm.sh doctor
scripts/hm.sh build
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw --mode module \
  -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
logPath="$PWD/$STARWARD_VALIDATION_DIR/codelinter-engine.log" "$NODE_HOME/bin/node" \
  /Applications/DevEco-Studio.app/Contents/plugins/codelinter/run/index.js \
  -c code-linter.json5 -p default -f json -o "$STARWARD_VALIDATION_DIR/codelinter.json" \
  -e error,warn entry/src/main/ets
scripts/hm.sh test
"$NODE_HOME/bin/node" artifacts/private/desktop-widgets-20261202/host-tests.cjs
STARWARD_WIDGET_MUTATION=stale-grant "$NODE_HOME/bin/node" artifacts/private/desktop-widgets-20261202/host-tests.cjs
```

| 环节 | 实际结果 |
| --- | --- |
| 固定 SDK 构建与打包 | `CompileArkTS`、`SignHap`、`assembleHap` 成功。签名 HAP 含 `EntryFormAbility`、三类双尺寸配置及 `ets/widgets.abc`。 [构建日志](../artifacts/validation/desktop-widgets-20261202/final/hvigor-build.log) · [HAP 检查](../artifacts/validation/desktop-widgets-20261202/final/hap-form-profile.json) |
| codelinter | 直接入口退出 0，0 错误、0 警告、1 条既有信笺模糊建议。CLI 包装器写出结果后报 `spawn EPERM` 且退出 1。 [codelinter 报告](../artifacts/validation/desktop-widgets-20261202/final/codelinter.json) |
| 官方 Local Test | `UnitTestArkTS` 编译成功。Previewer 的本地连接和 WebSocket 启动失败，等待后终止，未生成 `test_result.txt`。 [Hvigor 测试日志](../artifacts/validation/desktop-widgets-20261202/final/native-test.log) · [Previewer 日志](../artifacts/validation/desktop-widgets-20261202/final/native-test-runtime.log) |
| 主机业务补跑 | 固定 Node、SDK 转译器和项目原版 Hypium 1.0.25 执行 8 个相关套件，96 项通过，无失败、错误或忽略。宿主替代 ArkUI 状态装饰器与随机 UUID。对同一撤权测试在内存中移除旧响应拦截时出现预期的 1 项失败，仓库源码保留检查。 [主机报告](../artifacts/validation/desktop-widgets-20261202/final/host-test-summary.json) · [变异自检](../artifacts/validation/desktop-widgets-20261202/final/mutation-summary.json) |
| 安装、桌面、业务联调 | `scripts/hm.sh doctor` 报告 0 台设备。API 26 直板机加卡、系统主题、冷/热启动路由、刷新及隔离 HTTPS 均待实测。 [F01 逐状态验收](feature-acceptance-matrix.md#f01-桌面卡片逐状态验收2026-12-02) |

## 2026-12-02 桌面卡片复审与 USB 真机

复审移除每秒触发的桌面计时器，同行宽卡用本机 `MM-DD HH:mm`。星途动态宽卡按实际未读及待领计数决定是否显示提醒点。首轮深色桌面原图在宽卡四角出现双重轮廓，修复后由系统桌面统一裁切直角背景。 [HarmonyOS 卡片圆角规范](https://developer.huawei.com/consumer/cn/doc/design-guides/system-features-service-widget-0000002087671904/)

下列命令在最后一次源码修复后运行。SDK 仍为 26.0.0.105（API 26），DevEco CLI 为 1.3.0-stable。

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/desktop-widgets-20261202/review
./scripts/hm.sh test
./scripts/hm.sh lint
./scripts/hm.sh build
```

| 环节 | 实际结果 |
| --- | --- |
| 官方 Local Test | `test_result.txt` 共 358 项，358 通过、0 失败、0 忽略。 [测试摘要](../artifacts/validation/desktop-widgets-20261202/review/local-test-summary.json) · [运行日志](../artifacts/validation/desktop-widgets-20261202/review/test.log) |
| codelinter | 退出 0，0 错误、0 警告，1 条既有信笺模糊建议。 [报告](../artifacts/validation/desktop-widgets-20261202/review/lint.json) |
| 仓库构建 | `scripts/hm.sh build` 退出 0，Hvigor 完成 ArkTS 编译、打包和签名。 [构建日志](../artifacts/validation/desktop-widgets-20261202/review/source-build.log) |
| USB 真机 | `scripts/hm.sh doctor` 识别 1 台 USB 手机，系统参数 `const.ohos.apiversion` 返回 `26`。桌面由官方 UiTest 操作，截图由 `devecocli ui screenshot` 获取。 |

固定预览和临时同行验收分别在 `artifacts/private/` 的独立工程内运行 `./scripts/hm.sh build`，复用本机 `com.sitkin.starward.preview` 的调试签名。签名 HAP 均核对包名、版本、独立 CA、三类双尺寸 `auto` 配置和卡片字节码。 [验包摘要](../artifacts/validation/desktop-widgets-20261202/review/preview-package.json)

固定预览后端的进度订阅接口返回 `404 NOT_FOUND`。为核验授权态，使用固定数据库的独立快照和当前后端源码，在临时隔离服务中按实际接口创建另一位测试玩家、已发布场次和授权订阅，完成一次答题。固定预览账号从临时服务回源得到「星轨实机验收场次」、1/2 和最近答对。提醒、撤权及强制改密场景的数据改动均在该临时服务执行。

用预览工程的 `./scripts/hm.sh run --skip-build` 安装并启动后，从系统选择器添加三类双尺寸共六张卡片。同一批卡片更新签名包后继续显示，系统深浅主题切换保留业务值，绝对时间保持 `12-02 16:34`。放大深浅原图核对外形，修订后的宽卡外边缘无第二条自绘轮廓或描边断裂。同一宽卡的未读数从零变为一后显示冰蓝点。退出后首次返回桌面时六张均已清空。 [实拍与逐状态结果](feature-acceptance-matrix.md#f01-桌面卡片逐状态验收2026-12-02)

以 `hdc shell aa force-stop com.sitkin.starward.preview` 确认停止预览进程后，从桌面操作冷启动。有效同行订阅进入对应详情，未登录进入空登录表单，`mustChangePassword=true` 进入强制改密。撤权后，详情回源返回 404，旧桌面卡片不能进入订阅页，两种尺寸回到兜底态。网络、外观和路由结果均来自隔离真机。锁屏下到期及系统刷新配额仍待专项核验。

验收结束后恢复固定预览 USB 映射，在固定预览工程运行 `./scripts/hm.sh run --skip-build`，官方 CLI 确认安装和启动成功。真机重新登录后，从护照核对只读登录账号 `starward_preview`，系统显示恢复浅色，临时服务已停止。手机留在固定预览的护照和同行卡所在桌面页。星途动态和护照显示固定环境数据，同行显示无订阅兜底。 [固定账号实拍](../artifacts/validation/desktop-widgets-20261202/device/14-fixed-preview-account-restored.png) · [交付桌面](../artifacts/validation/desktop-widgets-20261202/device/15-fixed-preview-desktop.png) · [固定预览星途动态](../artifacts/validation/desktop-widgets-20261202/device/16-fixed-preview-journey.png)

## 2026-12-02 桌面卡片四芒星复验

用户目视复核发现原图里的四芒星缩小并偏向左上。本机 API 26 SDK 声明和官方参考均确认 `Path.commands` 的坐标单位为 `px`，`Polygon.points` 和绘制区域尺寸使用 `vp`。`WidgetVisuals.ets` 以同一尺寸计算八个对称顶点，描边厚度随尺寸缩放，描边折角使用圆角连接。 [Path](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-drawing-components-path/) · [Polygon](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-drawing-components-polygon/)

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/desktop-widgets-20261202/review-v2
./scripts/hm.sh test
./scripts/hm.sh lint
./scripts/hm.sh build
```

| 环节 | 实际结果 |
| --- | --- |
| 官方 Local Test | 358 项全部通过，0 失败、0 忽略。 [测试摘要](../artifacts/validation/desktop-widgets-20261202/review-v2/local-test-summary.json) |
| codelinter | 退出 0，0 错误、0 警告，保留 1 条既有信笺模糊建议。 [报告](../artifacts/validation/desktop-widgets-20261202/review-v2/lint.json) |
| ArkTS 构建与签名 | 官方 `CompileArkTS`、`SignHap` 成功。两套私有预览工程使用本机调试签名，核对 `com.sitkin.starward.preview`、各自 CA、三类双尺寸 `auto`、卡片字节码与修订源码。 [构建日志](../artifacts/validation/desktop-widgets-20261202/review-v2/source-build.log) · [验包摘要](../artifacts/validation/desktop-widgets-20261202/review-v2/preview-package.json) |

`hdc shell param get const.ohos.apiversion` 返回 `26`。同一组桌面实例通过临时隔离进度订阅接收真实数据。浅色和深色原图中，护照小卡和宽卡描边星的主色像素宽度分别为 86px、141px，描边星与金点的像素包围框中心在每轴相差 1px。两种进行中卡的环顶星和同行宽卡标题左侧星标完整可辨。 [雾白原图](../artifacts/validation/desktop-widgets-20261202/device-v2/02-light-passport-companion.png) · [深空原图](../artifacts/validation/desktop-widgets-20261202/device-v2/04-dark-passport-companion.png)

临时隔离后端正常发布并派发验收场次，通过入场和判题生成一份待领收藏。在副本中撤回该账号原有未完场次，双尺寸星途动态按真实数据进入荣耀金状态。深浅均核对待领星与圆形徽章。显式退出后，逐页核对未登录星环和同行兜底虚线圆。截图使用 `devecocli ui screenshot` 直接保存。 [状态与原图](feature-acceptance-matrix.md#四芒星真机复验)

两套 `com.sitkin.starward.preview` 均通过 `./scripts/hm.sh run --skip-build` 在 USB 真机上安装并启动。复验后恢复固定预览 USB 映射，重新登录并在护照核对 `starward_preview`，系统恢复浅色，临时后端停止。交付桌面的护照双尺寸显示 18 已解开、10 场次、0 收藏，同行卡显示无订阅兜底。 [账号核对](../artifacts/validation/desktop-widgets-20261202/device-v2/11-fixed-preview-account.png) · [交付桌面](../artifacts/validation/desktop-widgets-20261202/device-v2/12-fixed-preview-desktop.png)

## 2026-12-02 星途护照头像

本机 DevEco Studio 26.0.0.851、SDK 26.0.0.105（API 26）、DevEco CLI 1.3.0-stable。SDK 声明确认 `createFormBindingData` 与 Promise 版 `updateForm` 起于 API 9，属于 `SystemCapability.Ability.Form`。API 20 起，共享内存刷新上限为 10 MB、20 张图片。护照单图仍限制 2 MiB。Stage 扩展 `onAddForm` 同步返回，`onSizeChanged` 起于 API 20。官方传图示例在 `await updateForm` 后关闭 FD，`Image('memory://…')` 使用相同的图像键。API 26 SDK 中 `Image.onComplete` 和 `Image.onError` 均支持卡片。 [FormBindingData](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-app-form-formbindingdata/) · [卡片图片刷新](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/arkts-ui-widget-image-update/)

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/desktop-widgets-20261202/review-v3
./scripts/hm.sh test
./scripts/hm.sh lint
./scripts/hm.sh build
```

| 环节 | 实际结果 |
| --- | --- |
| 官方 Local Test | 368 项通过、0 失败、0 忽略。头像用例覆盖摘要派生、字段白名单、二进制大小和格式、换图键更新、迟到响应及账号清理。Previewer 的磁盘用例使用确定的账号摘要和版本键读写真实临时文件，跳过该运行时未实现的跨进程锁。主机手动放宽白名单后，相关定向用例按预期失败，随后恢复规则并复跑全量。 [测试摘要](../artifacts/validation/desktop-widgets-20261202/review-v3/local-test-summary.json) · [运行日志](../artifacts/validation/desktop-widgets-20261202/review-v3/test.log) |
| codelinter | 退出 0，0 错误、0 警告、1 条既有信笺模糊建议。 [报告](../artifacts/validation/desktop-widgets-20261202/review-v3/lint.json) |
| 构建与签名 | 根工程完成 `CompileArkTS`、`SignHap`。固定与一次性预览 HAP 均使用现有 `com.sitkin.starward.preview` 调试签名。隔离验收阶段的两个包核对了包名、各自 CA、双尺寸及自动主题配置，App 与卡片 ArkTS 字节码一致。交付包额外修正宽卡统计的状态绑定，封装、传图和账号清理代码与隔离验收一致。 [构建日志](../artifacts/validation/desktop-widgets-20261202/review-v3/build.log) · [隔离验包](../artifacts/validation/desktop-widgets-20261202/review-v3/preview-package.json) · [交付验包](../artifacts/validation/desktop-widgets-20261202/review-v3/final-fixed-preview-package.json) |
| 安装与受保护文件请求 | 两套包均用 `./scripts/hm.sh run --skip-build` 安装并启动在 API 26 USB 真机上。临时玩家在 App 内经系统选图、裁剪和保存后产生一次资料 PATCH，随后重新取文件凭据并收到新头像的 200 二进制响应，原有双尺寸卡片均换图。 [App 保存前](../artifacts/validation/desktop-widgets-20261202/device-v3/03-isolated-avatar-before-change.png) · [App 保存后](../artifacts/validation/desktop-widgets-20261202/device-v3/04-isolated-avatar-after-app-save.png) |
| 扩展读盘 | 停止 App 后，从系统选择器新增 2×2 护照，再通过桌面拖动扩成 4×2，两次均显示刚保存的头像。隔离网关在加卡及调整尺寸期间没有新增请求。 [加卡原图](../artifacts/validation/desktop-widgets-20261202/device-v3/05-added-avatar-from-disk.png) · [调整尺寸原图](../artifacts/validation/desktop-widgets-20261202/device-v3/06-resized-avatar-from-disk.png) |

在隔离服务清空头像后，App 从真实资料回源识别变化，两张已安装护照恢复四芒星徽章。显式退出、另一位玩家登录、服务端轮换密码导致原会话收到 401，以及服务端要求强制改密，均在同一台手机逐项核对。 [逐状态与原图](feature-acceptance-matrix.md#星途护照头像复验)

交付复核从真机布局读到宽卡重登后三项统计停留在占位符。将统计改为接收当前摘要的 V2 参数，随后用 `./scripts/hm.sh run --skip-build` 安装定版并再次退出、重登。在雾白和深空下，真机布局均读到 18 已解开、10 场次、0 收藏，原图核对双尺寸头像、环间距与细描边。固定 USB 映射已恢复，护照核对账号为 `starward_preview`。一次性后端、临时数据库、测试卡片及相册中的自有验收图均已清理。 [雾白](../artifacts/validation/desktop-widgets-20261202/device-v3/01-light-passport-avatar.png) · [深空](../artifacts/validation/desktop-widgets-20261202/device-v3/02-dark-passport-avatar.png) · [定版退出](../artifacts/validation/desktop-widgets-20261202/device-v3/13-final-preview-logout-safe.png) · [账号恢复](../artifacts/validation/desktop-widgets-20261202/device-v3/12-fixed-preview-account-restored.png)

## 2026-11-25 极光玻璃 v2 资源基线

固定 DevEco Studio 26.0.0.851、SDK 26.0.0.105（API 26）、DevEco CLI 1.3.0-stable。启动窗配置核对 CLI 官方指南 `launch-page-config`、`launch-page-resource-config` 和 SDK `modulecheck/startWindow.json`。增强启动窗图标字段自 API 19 起可用，同进程主题选项自 API 20 起可用。

```sh
scripts/hm.sh build
STARWARD_VALIDATION_DIR=artifacts/validation/aurora-glass-v2-20261125/slice-0/final scripts/hm.sh lint
STARWARD_VALIDATION_DIR=artifacts/validation/aurora-glass-v2-20261125/slice-0/final scripts/hm.sh test
scripts/hm.sh run --skip-build
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --themes --output artifacts/validation/profile/aurora-v2-slice-0-runtime.json
python3 -B scripts/device-aurora-preview-smoke.py --runtime-report artifacts/validation/profile/aurora-v2-slice-0-runtime.json --output artifacts/validation/aurora-glass-v2-20261125/slice-0/final/current-preview-smoke.json
```

- 构建及 SDK `verify-app`、`verify-profile` 通过。signed HAP SHA-256 为 `8502073c0247a5bd81da86bb91b80f05fe12b280d8a990a902a4f8041efec56a`。包内包含增强启动配置和与冻结 Web 字节一致的透明星标、应用图标。
- [codelinter](../artifacts/validation/aurora-glass-v2-20261125/slice-0/final/lint.json) 为 0 错误、0 警告、1 条建议。[Hypium 报告](../artifacts/validation/aurora-glass-v2-20261125/slice-0/final/local-test-summary.json) 为 300/300 通过，失败和忽略均为 0。
- 官方 CLI 在直板机确认安装及启动。[运行报告](../artifacts/validation/profile/aurora-v2-slice-0-runtime.json) 的 6 项窗口、双主题状态栏及隔离 TLS 检查通过。旧冒烟先因预览 list 比种子新增 6 条而停止，保留[失败报告](../artifacts/validation/aurora-glass-v2-20261125/slice-0/final/device-preview-smoke.json)。[当前快照冒烟](../artifacts/validation/aurora-glass-v2-20261125/slice-0/final/current-preview-smoke.json) 的 3 项检查通过，直板机直接进入首页，两栏分别 5 条，10 条均与当前 HTTPS 场次匹配。
- 原生空登录深浅原图 dpr 3.25、宽 387.69vp、字号系数 1。对应 Web 临时隔离 Mock `/login` 视口 388×771，实际主题切换待转场落稳。四张原图均已目视，配色和表单可读性在本片核对，登录结构和星环效果由切片 1 验收。暗／浅原生图 SHA-256 前缀 `79df20105d61`／`cec9fe154dce`，Web 为 `7078a2d50a18`／`10dfe8a06083`。原图位于本机私有 `artifacts/private/aurora-glass-v2-20261125/slice-0/`。启动窗资源通过 SDK 声明与包内核对，系统瞬时起窗帧未单独实拍。

## 2026-11-25 极光玻璃 v2 壳层与登录

固定 SDK 26 的 `ReadonlyEnvKey.WINDOW_SIZE` 和 `WINDOW_AVOID_AREA` 提供 vp 窗口和安全区尺寸，保持现有 `Scroll` 与 `KeyboardAvoidMode.RESIZE`。按用户确认去除 Web 冻结版带来的 380vp 主视觉下限及整窗比例留白。星环按未缩减窗口约束，表单组件使用原生自然布局，空表单首张 UI 树在任何滚动、输入或辅助定位前核查。

- [壳层及首屏报告](../artifacts/validation/aurora-glass-v2-20261125/slice-1/auth-overflow/shell-and-login.json) 的 16 项直板机检查通过。覆盖头像直达护照、设置真实版本及返回、各根页标题、四键悬浮栏拖动松手、退出空表单、双主题完整首屏、帮助与错误不移动主视觉、真实输入法缩窗与返回、隔离 HTTPS 重新登录。两主题原生安全视口均为物理像素 `[0,422,1260,2629]`，登录整卡 y=`1137–2269`，主按钮 y=`1837–2006`，帮助入口 y=`2045–2188`。HAP `3880a1a444d76a200b80776b6f89f579da48d2cf08f140eefa3d46b6c90b693b` 对应该轮证据。
- 逐图目视核对 387.69vp 深浅原生与 388px Web 原图。按用户确认的采集顺序，在冻结 Web 中先设置 388×771 手机视口，再直接访问 `/login`。全新深浅会话均在动画结清且零滚动时测得提交按钮 y=`790.09–834.09`，位于该视口首屏下方。桌面切回手机的响应式场景另行复现。原生保留星环、标题、玻璃卡和表单文案，压缩留白后显示完整表单。两张原生深色采样帧显示外轨星点与弧段旋转，内轨星点反向变化。采样图用于核对可见变化，时长和减少动画开关未真机验证。原图位于私有 `artifacts/private/aurora-glass-v2-20261125/slice-1/` 的 `auth-overflow/` 和 `web-login-mobile-first-settled-388x771/`。
- [最终间距修正套件](../artifacts/validation/aurora-glass-v2-20261125/slice-1/auth-spacing/) 对应包 `4c1dbc41fbff142b5874cb08403b50c751e0ebddfbd76234ee106bcfdffbce3c`。官方 `scripts/hm.sh run` 构建、安装及启动，SDK `verify-app` 和 `verify-profile` 均通过。`scripts/hm.sh lint` 为 0 错误、0 警告、1 条建议，`scripts/hm.sh test` 为 305/305 通过。以 `python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output artifacts/validation/profile/aurora-v2-auth-spacing-runtime.json` 核五项窗口、系统栏和隔离 TLS 检查全部通过。[真机间距报告](../artifacts/validation/aurora-glass-v2-20261125/slice-1/auth-spacing/device.json) 记录 4 项通过，两主题上界面说明至表单下边缘均为 39 物理像素，即 12vp。两张最终深浅原图已目视核对，位于私有 `artifacts/private/aurora-glass-v2-20261125/slice-1/auth-spacing/`。
- [贴底与帮助 Sheet 补验](../artifacts/validation/aurora-glass-v2-20261125/slice-1/auth-sheet/device.json) 使用 `aff5847961e7b496d8229be2076562c81e2c78471e08bb7bd50c22c790694e71`，按固定 SDK 核对 `onAreaChange`、`bindSheet`、`SheetSize.FIT_CONTENT` 与 `SheetType.BOTTOM` 后，复用现有原生 Sheet 封装。配置实际安装并启动，SDK 应用与 Profile 双验签通过，lint 为 0 错误、0 警告、1 条建议，Hypium 305/305。[该包运行时报告](../artifacts/validation/profile/aurora-v2-auth-sheet-runtime.json) 五项通过。八项设备检查核对安全区上方 52px（16vp）、说明距卡片 39px（12vp）、深浅 Sheet 文案、系统返回、同一草稿、真实输入法和隔离登录。深浅各两张完整首屏与 Sheet 原图已逐张目视核对，位于私有 `artifacts/private/aurora-glass-v2-20261125/slice-1/auth-sheet/`。

## 2026-11-25 极光玻璃 v2 启程大厅

固定预览最终包 `b256f1ed4f38ac2c45330b881943d7ae60d1a15d7902dea1a3a4f49866a77cde`。官方 `scripts/hm.sh run` 构建、安装、启动，SDK 应用和 Profile 验签通过。[lint](../artifacts/validation/aurora-glass-v2-20261125/slice-2/rounded-preview/lint.json) 为 0 错误、0 警告、1 条建议，[Hypium](../artifacts/validation/aurora-glass-v2-20261125/slice-2/rounded-preview/local-test-summary.json) 为 305/305。早期有一轮 Hypium 报告混入 ArkCompiler GC 日志而触发解析器不完整保护，保留[当轮计数](../artifacts/validation/aurora-glass-v2-20261125/slice-2/preview/local-test-summary.json)。

```sh
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output artifacts/validation/profile/aurora-v2-slice-2-rounded-preview-runtime.json
python3 -B scripts/device-aurora-preview-smoke.py --runtime-report artifacts/validation/profile/aurora-v2-slice-2-rounded-preview-runtime.json --output artifacts/validation/aurora-glass-v2-20261125/slice-2/rounded-preview/device.json
```

- [固定预览跑通报告](../artifacts/validation/aurora-glass-v2-20261125/slice-2/rounded-preview/device.json) 记录 5 项通过。真实 HTTPS 有 10 张场次，原生待赴与回响各 5 张全部可达，两栏同步说明可滚到悬浮栏上方。初始[第一轮](../artifacts/validation/aurora-glass-v2-20261125/slice-2/preview/device.json)和[第二轮](../artifacts/validation/aurora-glass-v2-20261125/slice-2/final-preview/device.json)保留。复查首项与 Scroll 上缘对齐，原工具要求首项离上缘至少 8px，已调整为按真实 Scroll 和浮栏边界验完整可用空间。
- Web 使用冻结 `46188fc` 的手机优先上下文，回放同一固定预览的实际 DTO。四张 388×771 原图都有实际零滚动的 viewport 几何。按相同有效宽度逐张核对深浅主题与两个分段。四张首卡原生范围一致，实测约 340×96vp，分段约 352×54vp。旧样本发现边框调用覆盖 24vp 圆角，通用阴影描出方框。通过 ArkUI `border` 的 `radius` 及 `RingStyleOptions.shadow` 修正。[完整首卡与官方横滑报告](../artifacts/validation/aurora-glass-v2-20261125/slice-2/rounded-preview/native-visual-full-cards.json) 记录修正包、几何及原图 SHA。第一次修正包截图里待赴已向下滚动，首卡高度为 224px，该轮保留为[过程记录](../artifacts/validation/aurora-glass-v2-20261125/slice-2/rounded-preview/native-visual.json)。完整复拍验证首卡的 312px 实测高度。
- 同一修正包七张深色采样中，第五张显示进行中卡片左侧扫光带，和静态帧对照有 21,524 像素的最大 RGB 通道差至少 8。图像采样验证可见扫光。绝对节奏和系统减少动画下的胶囊默认过渡仍待实测。正式原图在私有 `artifacts/private/aurora-glass-v2-20261125/slice-2/`。
- [一次性隔离验收](../artifacts/validation/aurora-glass-v2-20261125/slice-2/disposable/lobby-device-03.json) 4 项通过，后端 `9377248537609a5bd4f4f12bca76d2040b53f956`，独立 CA 签名包 `8e74f75d3603aa2824f7f29d9fe9760291942a48addef3a14a3ae206924fcf11`。官方构建、安装和 SDK 双验签成功，[该包运行时](../artifacts/validation/aurora-glass-v2-20261125/slice-2/disposable/runtime.json) 五项通过。记录真实首载 503 及点击重试的后续成功、锁定卡打开限制说明且原始树的入场按钮禁用、真实回响空态、官方下拉后的单次真实 GET。该 GET 距上一次轮询 4219ms，早于下一轮，禁止业务写入数为 0，四场进度和经验前后相等，已退出专用玩家。[前轮](../artifacts/validation/aurora-glass-v2-20261125/slice-2/disposable/lobby-device-02.json) 的锁卡被采集器 94vp 高度断言拒绝，原始结果保留。锁卡只用等级标志，需要独立按 44vp 可达范围判定。
- 用户要求的主题呼吸光版本使用 HAP `286d8050014affdbec761aaa76accd1c041399ac9cdae97fb053b44d51cae3d0`。官方构建、安装、启动及 SDK 两项验签均通过。[运行时](../artifacts/validation/profile/aurora-v2-journey-glow-runtime.json) 的 5 项通过。[深浅固定预览报告](../artifacts/validation/aurora-glass-v2-20261125/slice-2/active-glow/native-device.json) 记录相同场次首卡的 2 张原图与每主题 5 张采样。对固定的 115×60px 光晕区域，深色平均 B 通道在 94.54 到 100.58 之间变化，浅色平均 B−R 在 28.34 到 30.33 之间变化。两主题原图目视检查描边、光晕位置和文字对比度，采样确认呼吸可见。系统减少动画仅核代码门控，设备开关仍待实测。原图位于私有 `artifacts/private/aurora-glass-v2-20261125/slice-2/native-active-glow-387.69vp/`。

## 2026-11-25 极光玻璃 v2 答题页阶段验收

答题页初始可验包 `0d80b6a4137a0c6050641e0a43790c12f593f12be2a76eddc81e1763dbcb0def`。官方编译、安装、启动、SDK 应用和 Profile 验签通过。[隔离运行时](../artifacts/validation/aurora-glass-v2-20261125/slice-3/disposable/runtime.json) 五项通过，配套[lint](../artifacts/validation/aurora-glass-v2-20261125/slice-3/final-source/lint.json) 为 0 错误、0 警告、1 条建议，[本地测试](../artifacts/validation/aurora-glass-v2-20261125/slice-3/final-source/local-test-summary.json) 为 305/305。

- [首载与取消](../artifacts/validation/aurora-glass-v2-20261125/slice-3/disposable/text-hint-device-01.json) 已观察真实延迟 10.5 秒的首个详情 GET、全屏星环与保留系统状态栏、在返回后同一路由的迟到成功未恢复场次。该轮启动实测也发生，脚本因把仅在多题显示的星点导航误作单题要求而中断，保留结果。
- [同一已入场填空夹具续验](../artifacts/validation/aurora-glass-v2-20261125/slice-3/disposable/text-hint-device-03.json) 7 项通过，覆盖单题省略分段、题干先于实际透明题图、独立悬浮作答栏、唯一提示 Sheet、草稿保留、真实输入法下控件可达及返回。真实权威台账一条入场回执、零答题和零经验，清除该隔离账号的设备登录。续验前一轮 DTO 把 `session` ID 当成对象造成脚本类型错误，保留[失败记录](../artifacts/validation/aurora-glass-v2-20261125/slice-3/disposable/text-hint-device-02.json)。
- [已答选项与图集](../artifacts/validation/aurora-glass-v2-20261125/slice-3/disposable/choice-readonly-device-02.json) 对应包 `e3e3fdd7a4e802b28174fe7d4721bb41dab68454045a2a77b2fe82912351c04a`，7 项通过。深浅主题均验证默认折叠、四个原生 Radio 禁用且服务端选中项一致、选项原图可点进并返回原 Sheet。授权选择、EXP 和回执保持一致。原生与冻结 Web 的同数据原图保存在本机私有 `slice-3/disposable/choice-with-images/`。
- [长题顶栏与键盘](../artifacts/validation/aurora-glass-v2-20261125/slice-3/disposable/long-text-scroll-device-01.json) 和[可编辑短选项](../artifacts/validation/aurora-glass-v2-20261125/slice-3/disposable/active-choice-device-01.json) 各 5 项通过，绑定包 `fa103225d46e32648ef48c527316e0992a6049fc3fbfbe07e6a6f428e2ccd524`。官方安装启动、SDK 两项签名及[隔离运行时](../artifacts/validation/aurora-glass-v2-20261125/slice-3/disposable/runtime-final.json) 五项通过。各自真机新入场且未提交答题，退出后登录已清理。长题同数据 Web 先设置 388×771 手机视口，再进入页面，捕获两主题顶栏三个状态，原生实测与对应浅色 Web 样板已目视核对。短选择 Sheet 同屏两个选项，选择后关闭，重开保持选中并与选择前水平对齐。配套 [lint](../artifacts/validation/aurora-glass-v2-20261125/slice-3/reviewed-source/lint.json) 0 错误、0 警告、1 条既有建议，[本地测试](../artifacts/validation/aurora-glass-v2-20261125/slice-3/reviewed-source/local-test-summary.json) 305/305。当前隔离端点的视频资源返回 404，未取得本片真机实播或音频播放证据。

## 2026-11-25 极光玻璃 v2 星芒与升级礼赞

- 原生星芒使用固定 SDK 的有限 `Particle`、`Shape` 和 `UIContext` 关键帧；帧回调只绘制 EXP 递增，页面和 ViewModel 决定出现、停止及导航。Rank 沿用官方自定义弹窗的所有权与进退场。HAP `b9aad48969d229b903071797831f76935ddbe2debcfa34fd6e0c008367735c99` 官方构建、安装及启动，SDK 两项签名验证通过。配套[隔离运行时](../artifacts/validation/aurora-glass-v2-20261125/slice-4/disposable/runtime.json) 五项、[本地测试](../artifacts/validation/aurora-glass-v2-20261125/slice-4/source/local-test-summary.json) 308 项通过。[lint](../artifacts/validation/aurora-glass-v2-20261125/slice-4/source/lint.json) 0 错误、0 警告、1 条既有建议。
- 三个初始未入场账号各执行一次原生入场与答题。[手动](../artifacts/validation/aurora-glass-v2-20261125/slice-4/disposable/manual-device-01.json) 5 项，[自动](../artifacts/validation/aurora-glass-v2-20261125/slice-4/disposable/auto-next-device-01.json) 3 项，[升级](../artifacts/validation/aurora-glass-v2-20261125/slice-4/disposable/rank-device-01.json) 7 项通过。每轮核对权威结算与清除登录。顺序是暗色 50 EXP 手动切题、浅色 50 EXP 有星芒时自动切题、暗色 100 EXP 先星芒再开 Lv.2 礼赞。目视核对原生星芒深浅、礼赞深色与冻结 Web 的对应状态。Web 388×771 先设手机视口，以隔离相同 DTO 的本地回放采 28 张深浅原图，无 Web 业务写入。原图保存在私有 `slice-4/disposable/`。系统减少动画、礼赞浅色以及线索／终章的新包真机回归待各自专项。

## 2026-11-25 极光玻璃 v2 护照、收藏与来信

- API 26 复用原生胶囊分段、`GridRow`、`bindSheet` 与现有媒体覆盖层。护照首访可读取真实统计，深浅统计组件显式订阅 V2 值。首轮设备见收藏接口成功而护照显示占位，改为 V2 数值子组件后以同一隔离账号核对 `已解开 0／场次 0／收藏 4`，并核对 86vp 原生经验环。昵称草稿关闭再打开仍保留，回源昵称保持原值。见[护照实机回合](../artifacts/validation/aurora-glass-v2-20261125/slice-5/disposable/populated-device-06.json)。该回合随后在旧键盘避让方式下中止，密码验证单独记录。
- 用户追加将护照「设置」移到「外观」正下方，沿用同款整行按钮。真机核对两行同宽、顺序相邻、入口唯一；点按进入原生设置、显示安装包版本并可回原 Tab。[设置行进入与返回](../artifacts/validation/aurora-glass-v2-20261125/slice-5/disposable/passport-settings-row-device.json) 绑定 HAP `1d72db30ac7e4a4b905d6d1b904deb34097283b89a096b01467f6435ab81ed24`。
- 私有 Web 回放在导航前按主题新建 388×771 手机视口。对照输入为相同 HTTPS 账号只读响应，护照 8 张、收藏 18 张、旅途来信 8 张。隔离媒体补齐三个精确本地路径，证书指纹与 USB 反向映射保持同一受控环境，PNG 和两条 MP4 的真实字节、完整读取与 Range 都经主机核验。真实设备播放与主机媒体检查分别记录。
- 收藏横滑复用启程和来信的官方 ArkUI `Tabs` 两页容器，每页保留自己的纵向滚动与刷新，胶囊与内容使用同一个选中值。组合包 `f70d99e2b2c2e18a8384762491fee4c1f5e1a47b66ba1969bcf5aeeed80fc583` 通过官方构建、安装、启动、SDK 应用和 Profile 签名验证、[隔离运行时](../artifacts/validation/aurora-glass-v2-20261125/slice-5/disposable/runtime-swipe.json) 五项、[Hypium](../artifacts/validation/aurora-glass-v2-20261125/slice-5/swipe-source/local-test-summary.json) 316 项及 [lint](../artifacts/validation/aurora-glass-v2-20261125/slice-5/swipe-source/lint.json) 零错误／零警告／一条既有建议。[收藏横滑真机](../artifacts/validation/aurora-glass-v2-20261125/slice-5/disposable/collection-swipe-device-01.json) 五项确认左滑到已领、右滑到待领、点按与横滑同步、切换后仍可打开真实奖品详情、后端奖品数据保持不变。目视核对两张分组选中原图，真实奖品图片和胶囊高亮可见。
- 同包[改密键盘与收藏综合轮](../artifacts/validation/aurora-glass-v2-20261125/slice-5/disposable/populated-device-12.json) 核实使用 `TRANSLATE_AND_SCROLL` 后，真实 IME 显示时焦点字段完整，关面板后密码草稿清空。该轮因通用测试手势未定位到详情的纵向滚动区域而中止；[详情隐私专项](../artifacts/validation/aurora-glass-v2-20261125/slice-5/disposable/reward-detail-privacy-device.json) 定位官方详情内部 Scroll，验证待领可见获授权的私密指引，已领和失效不显示私密区，三项通过并清除隔离登录。
- 来信首轮发现把自定义 Refresh 直接放在 ArkUI 内容回调由编译器作为普通构造调用，实机进入时异常。改用所属页 `@Builder` 后，[普通关闭轮](../artifacts/validation/aurora-glass-v2-20261125/slice-5/disposable/journey-device-04.json) 在深浅主题分别打开阅读并通过系统返回，服务端仍为两条未读且无回执。该轮发现单条来信页脚的弹性占位把确认按钮挤出可见区域。去掉占位，以原生 Flex 右对齐后，HAP `8249eaeb913a58de8aeadd84a9953b57494f0a9cc6fad2f2f338dc147c21e9ae` 的[来信确认轮](../artifacts/validation/aurora-glass-v2-20261125/slice-5/disposable/journey-device-05.json) 通过三项，旅途来信和星海信笺可双向横滑、确认按钮完整可达、明确点击仅产生一个成功回执且另一条仍未读。退出已清理。原始列表深浅图与同数据 Web 逐图核对。

## 2026-11-25 蒙层与系统栏连续性

- 直板机宽 387.69vp、密度 3.25。首轮 `bindContentCover` 底层在浅色成为近实色。全窗口原生弹窗曾在状态栏和手势区留下横边。改为根页面共享的 ArkUI 高斯蒙层、原生居中面板及独立安全间距后，深浅主题真机 9 项通过，绑定应用及 Profile 均验签的 HAP `ba9fef6ff73fc5d1bc7d8a4add8e4d7f6356068c09dcdacf7b7fff9cdf5d6482`。逐张核对隔离来信原图，标题、列表和底栏可辨且有高斯模糊，状态栏和手势区延续同一底景。两主题截图中的边界亮度差均小于 0.001。原生外观 Sheet 使用半透明遮罩，透出上方护照内容。点遮罩和系统返回回原列表，服务端回执保持一致，退出隔离账号。 [深浅主题真机报告](../artifacts/validation/aurora-glass-v2-20261125/modal-mask/disposable/device-visual-06.json) · [窗口与严格 TLS](../artifacts/validation/aurora-glass-v2-20261125/modal-mask/disposable/runtime-06.json)
- 答题滚动真机 7 项通过，绑定 HAP `0875b3886fc4434fbac6c1bb75ed765e8b4a64438a821241d918e68004e0d789`。在隔离只读服务重开同一已入场长题，逐图核对页首安全距离、题面滚入状态栏和胶囊背后、回滑恢复胶囊、作答栏固定及真实键盘。使用 ArkUI Scroll 原生边缘渐隐减弱状态栏图标后面的题面，同时保留连续底景。退出后核同场次答题和进度数据保持一致。最终源码 Hypium 316 项通过，lint 无错误或警告。 [答题真机报告](../artifacts/validation/aurora-glass-v2-20261125/modal-mask/disposable/gameplay-immersive-07.json) · [Hypium](../artifacts/validation/aurora-glass-v2-20261125/modal-mask/final-immersive-source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/modal-mask/final-immersive-source/lint.json)
- 重启后恢复固定隔离预览数据库和原 CA。最终 HAP `5a681af1da307820c0c3d3f79e49ddade940acf3c0ee9d4182d720f552f20027` 官方构建、安装启动和双验签成功。窗口与隔离 TLS 五项通过，固定账号真机直接登录，启程两栏 10 张场次卡及两条末尾提示可达，设备留在启程。 [最终预览窗口与 TLS](../artifacts/validation/profile/aurora-v2-final-preview-runtime.json) · [预览真机五项](../artifacts/validation/aurora-glass-v2-20261125/modal-mask/preview-smoke-verified.json)

## 2026-11-25 答题整页源码复核

- 读 `3f3aae6` 的正式手机端提交并核对冻结 `46188fc` 最终源码。题头、星点、题板、提示、作答栏、选项和反馈分别以 `GamePlayScene.tsx`、`QuestCard.tsx`、`QuestAnswerForm.tsx`、`ChoiceOptions.tsx` 和实际生效的 `quest.css`、`answer-feedback.css` 为准。通关线索、组合浮标和剧情提醒以 `CluePanel.tsx`、`MultiClueLauncher.tsx`、`NarrativeAttentionBeacon.tsx` 和 `clue-presentation.ts` 为准。
- 取得冻结 Web 真正 388×771 手机视口的深浅主题参考原图及 DOM 几何。短提示、长题提示和已完成带图选项使用历史真实 DTO 只读回放，Web 网络路由只匹配登记的同一原始图片字节。原图及几何位于本机私有 `artifacts/private/aurora-glass-v2-20261125/gameplay-parity/web-reference-388x771/`。
- 鸿蒙调试 HAP `59d4e735889c840c02877fbd161afdf09987c0ddeba98746291110703894c8e2` 在同一历史长题、已完成选择题、已完成组合线索和剧情线索四场次完成 12 项隔离真机检查。逐图核对深浅提示与选项、完整原始选项图、组合胶囊和弹窗、两题之间的信笺和祝福。长选项滚动在同一浮层内，完成态四个 Radio 使用官方 UiTest 的原始 enabled 值核实。图片仅使用本机的四条精确 HTTPS 路径，按题图和 A、B、C 原始 JPEG 校验。看图返回后保留浮层。选项视频另测。 [隔离手机报告](../artifacts/validation/aurora-glass-v2-20261125/gameplay-parity/device-parity-02.json) · [窗口和 TLS](../artifacts/validation/aurora-glass-v2-20261125/gameplay-parity/runtime-replay-02.json)
- 深色提示颜色复核使用 HAP `bb091e43510da17adfe9a1ea6d2ab1a84386454cc37f3960df3c4a0f0ebafad2`。官方 Sheet 改用与选项统一的主题色，独立 ArkUI 蒙层承担页面高斯模糊。原图核对与像素取样确认深空底色，系统返回回原题。最终源码 Hypium 318 项通过，lint 无错误或警告。 [深色提示复核](../artifacts/validation/aurora-glass-v2-20261125/gameplay-parity/device-hint-final-01.json) · [Hypium](../artifacts/validation/aurora-glass-v2-20261125/gameplay-parity/release-source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/gameplay-parity/release-source/lint.json)
- 同包使用三名本地隔离测试账号，回放历史题面和模拟正确结算。原生快速布局确认自动模式只显示「正在跳转下一题」，点击空白后进入第 2 题。手动模式有按钮，点击背景或等待自动收起后均留在第 1 题。三组各只有一次模拟入场、一次模拟答题。UI 轮询只确认结果，1500ms 和 3000ms 分别由 ViewModel 的持续计时管理。 [星芒真机分支](../artifacts/validation/aurora-glass-v2-20261125/gameplay-parity/device-burst-01.json)
- 固定隔离预览已恢复，最终 HAP `7645295dd8d8b7da5480f01dba7c57f40efd3f340f2d96149756e3e302b647c2` 官方构建、双验签、安装启动及窗口与严格 TLS 通过。真机冷启动直接登录，核过两栏 10 张场次卡和两条列表末尾提示，设备留在「启程」。 [固定预览真机](../artifacts/validation/aurora-glass-v2-20261125/gameplay-parity/preview-smoke.json) · [窗口和 TLS](../artifacts/validation/profile/aurora-gameplay-parity-preview-runtime.json)

## 2026-11-25 入场前场次简介

- 对照 Web `feat/ui-glass-v2` 冻结版本 `46188fc`、重构提交 `3f3aae6` 与实际移动端样式。固定预览同一可入场场次的 Web 快照在导航前设定 388×771，深浅两色，动效落定后卡片为 289px 宽。鸿蒙按用户确认保留宽卡和横向条件行。启程身份栏与场次标题使用共用 ArkUI 头部，简介和答题共用返回及标题槽位。
- 固定 API 26 打包 HAP `0fcbcbef9aaef574577f35c812126be1d47e91ed135d6ff3407be1cadc4b5144`。`scripts/hm.sh build` 与 `scripts/hm.sh run --skip-build` 成功，`hap-sign-tool` 验证 HAP 和签名 profile 成功。相同源码 `scripts/hm.sh test` 通过 318 项，`scripts/hm.sh lint` 零错误、零警告，有一条既有性能建议。签名包在直板机观察到 387.69vp、字号 1、透明系统栏与严格隔离 TLS。 [构建](../artifacts/validation/aurora-glass-v2-20261125/assignment-briefing/source/build.log) · [安装](../artifacts/validation/aurora-glass-v2-20261125/assignment-briefing/source/install.log) · [单测](../artifacts/validation/aurora-glass-v2-20261125/assignment-briefing/source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/assignment-briefing/source/lint.json) · [窗口和 TLS](../artifacts/validation/profile/aurora-assignment-briefing-runtime.json)
- 固定预览可入场态有浅色实机目视记录。复核期间服务端状态转为进行中，固定预览当前已无可入场样本，因此深浅主题的几何、日期及禁用实测采用同一已过期场次。等级限制、等待开放、撤回和入场失败重试未在本轮真机复测。
- 在同一过期场次的 388px Web 与 387.69vp 鸿蒙上核对两种主题。两端均显示截止时间 `2026年10月29日 14:00`、过期解释及禁用状态。两张原生原图的卡片均宽 360vp、左右各约 14vp，四行取值与标签在同一行并抵达右边缘，顶栏返回命中区为 44vp。正向手点顶栏和卡内返回，系统返回检查通过，进行中和已完成场次直接恢复内容。测试结束恢复浅色并留在启程。报告可由 `python3 artifacts/private/aurora-glass-v2-20261125/assignment-briefing-preview-native/smoke.py --expired-first` 在固定预览重跑。 [真机六项](../artifacts/validation/aurora-glass-v2-20261125/assignment-briefing/fixed-preview.json)

## 2026-11-25 启程头部页签切换

- 起初全局 Navigation 的标题栏滑动让正文和身份短暂移向状态栏。最终在启程页签内预留 `70vp + 顶部安全区`，玻璃、身份和星标使用一次 240ms ArkUI 淡入。减少动画时选用 `TransitionEffect.IDENTITY`。
- API 26 直板机固定预览采集收藏切回启程的 20 帧。启程标题首次出现时的位置与落定帧相同，期间能看到身份和星标逐步显现。原生标题、正文的落定位置与修改前一致。逐帧仅证明可见过渡与位置，时长为源码配置。实机系统减少动画开关未切换验证。 [真机切换记录](../artifacts/validation/aurora-glass-v2-20261125/lobby-header-transition/device.json)
- 最终调试包 `bb955bdb5674e41bf5f037d290c795177badbeae48e22d6679d6d8e62319011f` 构建、双验签、安装启动成功。`scripts/hm.sh test` 318 项通过。`scripts/hm.sh lint` 零错误、零警告，有一条既有性能建议。 [单测](../artifacts/validation/aurora-glass-v2-20261125/lobby-header-transition/source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/lobby-header-transition/source/lint.json)

## 2026-11-25 原生转场补齐

- 按冻结 Web `46188fc` 的动效令牌和已生效样式核对 ArkUI API 26。主、分类页签使用原生控制器，场次和剧情使用系统淡入淡出，设置使用系统横向转场。简介、信笺提示、终章入口和视频准备完毕使用一次短入场。普通原生 Sheet 继续使用系统转场，可缩放图片沿用整层过渡。
- 答题恢复按题目 ID 固定原生页节点。真机复现响应式修饰器重写声明式初始索引，会闪回初始题。最终移除 `.index`，让控制器等首次布局完成后定位。相邻题由 ArkUI 跟手和落定，远距跳题直接定位，落定后才在必要时滚回题首。手势、程序切题和迟到结束信号有独立回归断言。
- 调试包 `416fa953e6d48103344a2667c87b12d4823706315641f4e8595bd948252d4ea5` 完成构建、双验签、安装和启动。Hypium 323 项通过，lint 无错误或警告。 [单测](../artifacts/validation/aurora-glass-v2-20261125/native-transitions/source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/native-transitions/source/lint.json)
- 同一签名包在固定隔离预览直板机核对左右滑、星点远距跳题、作答栏、提示和只读选项关闭、场次返回。第一题到第二题的 8 个分时画面显示连续位移及正确题面。启程、收藏和来信分别验证胶囊点按与横滑，护照和设置验证程序跳转、原生入场与系统返回。帧耗指标和真机减少动画开关本轮未采集。 [答题真机报告](../artifacts/validation/aurora-glass-v2-20261125/native-transitions/quest-after.json) · [页签与设置真机报告](../artifacts/validation/aurora-glass-v2-20261125/native-transitions/shell-device.json)
- 固定预览的已完成场次「清宫那点事」通过通关线索打开六秒视频。真机观察到原生播放画面，复跑在播放中按系统返回，关闭全屏并保留第 1 题。设备最终回到启程。 [视频真机报告](../artifacts/validation/aurora-glass-v2-20261125/native-transitions/media-device.json)

## 2026-11-26 场次进度订阅

进度页面沿用极光玻璃 v2 的设置标题、轻量内容卡、冰蓝控制和安全区，使用同一个隔离场次和同一台直板机检查深浅主题。现有冻结 Web 仅作为版式与语义资源参考。运营台在 1440、1024、768、390 和 320 px 五种宽度下核对深浅主题和页面横向溢出，实际操作了新增授权、空字段校验、移动端调整期限抽屉及返回。

| 检查 | 结果 |
| --- | --- |
| 构建、签名、安装启动 | `scripts/hm.sh build` 和隔离副本的 `scripts/hm.sh run` 通过。直板机更新安装并成功启动 Ability。 |
| ArkTS 测试 | `scripts/hm.sh test` 335 通过、0 失败、0 忽略。覆盖旧账号异步失效、场景消息路由、两段订阅和后台恢复后的幂等重试。 |
| 代码检查 | `scripts/hm.sh lint` 0 错误、0 警告、1 条既有信笺模糊效果建议。 |
| PocketBase 与迁移 | 单独隔离的 PocketBase 0.40.1 中执行完整套件 158 通过、0 失败、0 跳过。覆盖空库、旧库副本升级与重启、真实判题事件、取消、到期、撤权、设备归属及分类准备状态。将隔离副本的通关结果改为答对后，测试会捕获两条答对任务。 |
| 运营台 | 48 项测试、TypeScript、共享协议检查和 Vite 生产构建通过。浏览器指向隔离 API，保存授权收到服务端 200。 |
| 真机业务与视觉 | 普通账号设置页无入口，授权账号用真实 HTTPS 读取「1 / 3 关」、当前第 2 关和近期答对及答错。选中答对和通关并保存，从系统返回回到设置，更换深色后重新打开，观察选项持久化并取消。最终签名包实测运营台撤权后，本机从后台恢复时清空已打开的详情，返回设置时入口消失，随后退出隔离账号。 |
| 服务端拾取时延 | 隔离 PocketBase 使用实际定时调度和替身发送器。启动时首条等待 51.29 秒，进入扫描循环后三条分别耗时 1.88、2.03、2.03 秒。该测量截至后端任务被发送器接受。 |
| 华为正式推送 | 待确认跨玩家进度提醒的场景权益，待验独立通知确认、锁屏送达、实际投递延迟和系统通知点击回源。后端投递测试使用替身。 |

原图与报告见[隔离验收证据](../artifacts/validation/progress-watches-20261126/)，授权模型见 [ADR-042](architecture-decisions.md#adr-042指定场次的进度订阅)。签名、安装和隔离业务验证分别记录，设备标识、登录凭据及生产数据留在验收范围外。

同日补充答错详情。`scripts/hm.sh build` 成功，`scripts/hm.sh test` 340 通过、0 失败、0 忽略，`scripts/hm.sh lint` 0 错误、0 警告，保留一条既有模糊效果建议。通过 `scripts/hm.sh run` 构建并安装签名 HAP `8af153bd…`。在直板机亮色主题通过隔离 HTTPS 实际读取合成玩家与场次，核对选择题作答的选项键和文案、填空长文本原始换行和自动换行、正确记录只显示判题结果，以及返回设置与退出账号。补充内容的夜间原图及华为锁屏通知送达和点击待后续验证。[测试报告](../artifacts/validation/progress-watches-followup-20261126-native/local-test-summary.json) · [真机报告](../artifacts/validation/progress-watches-followup-20261126-native/isolated-device-report.json) · [亮色原图](../artifacts/validation/progress-watches-followup-20261126-native/isolated-wrong-answers.png)

## 2026-11-26 答题横滑落定闪屏

- 用户录屏的 2.631–2.679 秒内，连续三帧显示保留下来的顶栏和底部控件。中间区域的近白像素占比约 98.6%，前后两帧约 14%。题面、进度和背景同时消失的范围支持优先处理 `Scroll.fadingEdge`。ArkUI 官方实现为整个滚动区绘制遮罩并进行离屏混合。 [ArkUI 边缘渐隐文档](https://github.com/openharmony/docs/blob/master/zh-cn/application-dev/reference/apis-arkui/arkui-ts/ts-container-scrollable-common.md#fadingedge14)
- 改用滚动层之外、仅覆盖状态栏边缘的主题渐变。签名包 `3bd6bf8487163a443037f2ac443e3e56111599432fb8df05588bc25d08212e6a` 构建、双验签、安装启动成功，Hypium 323 项通过，lint 无错误或警告。 [验签](../artifacts/validation/aurora-glass-v2-20261125/switch-black-flash-20261126/source/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/switch-black-flash-20261126/source/local-test-summary.json)
- 固定隔离预览浅色直板机的第 4、5 题交替横滑六次，48 张分时画面中的中间区域近白比例最高 32.8%，近黑比例最高 0.8%。题目均落到对应位置。向下滚动时内容到达视口上缘，顶栏隐藏后可恢复，点返回可到启程。验证结束把应用留在第 4 题。 [真机报告](../artifacts/validation/aurora-glass-v2-20261125/switch-black-flash-20261126/device.json)

## 2026-11-26 启程、收藏与来信未读

- API 26 调试包通过 `scripts/hm.sh build` 和 SDK 双验签。`scripts/hm.sh test` 330 项通过。codelinter 零错误、零警告，保留原有模糊性能建议。 [验签](../artifacts/validation/lobby-unread-20261126/signature.json) · [单测](../artifacts/validation/lobby-unread-20261126/local-test-summary.json) · [lint](../artifacts/validation/lobby-unread-20261126/lint.json)
- 使用相同功能源码的独立测试包经 DevEco 安装，在独立 PocketBase 库中用测试账号验证。直板机首屏同时显示三个数量角标，一次空闲采样记录 1 次 `/home`、1 次 `/me`，以及 0 次独立列表请求。打开场次简介后对应未读点消失，场次继续显示待赴。清空待领奖品提示后卡片仍在。清空来信用 1 次批量回执，邮件仍可访问。冷启动保留清空结果，护照通过「设置」打开完整设置页。 [真机报告](../artifacts/validation/lobby-unread-20261126/device.json)
- 清空并重启后，隔离库为原账号各新增一个场次、一份奖品和一封来信。三栏角标分别恢复为 1。随后按用户反馈将待赴未读点改为圆角呼吸光晕，帧采样核对深浅两色的边缘明暗变化，真机确认进行中卡片的原有光晕和两张卡的进度环均可见。浏览简介后，新场次卡与进度环保留，未读光晕和底栏数字消失。最终源码再次构建并通过 330 项测试，系统减少动画开关尚待直板机操作验证。 [最终包验签](../artifacts/validation/lobby-unread-20261126/glow-signature.json) · [光晕真机报告](../artifacts/validation/lobby-unread-20261126/glow-device.json)

### 主界面切栏请求复核

- Web 正式构建经浏览器请求拦截验证。聚合模式和 404 回退模式各连续切换主栏六次，切换采样窗均为零 GET。聚合模式的空闲周期各发一次 `/home` 和 `/me`。两个可见性事件共用在途 `/home`。选择星海信笺后，原有详情查询按两个可读场次分别发出，切回旅途来信后停止详情轮询。 [浏览器请求序列](../artifacts/validation/lobby-tab-poll-20261126/web-requests.json)
- 鸿蒙独立真实 HTTPS 直板机首屏读取 `/home` 一次。七次主栏切换的采样窗只有 12 轮 `/home` 与 `/me`。主动切到星海信笺复用当前目录，只读两个场次详情各一次，随后空闲周期继续走聚合。用一次 404 `NOT_FOUND` 模拟旧服务后，七次主栏切换保留各独立轮询，旅途来信相邻请求间隔 4.989 至 5.020 秒。 [真机请求计数](../artifacts/validation/lobby-tab-poll-20261126/device-requests.json)
- DevEco 构建与 332 项本地测试通过。真机使用独立回环端口及 CA 的调试包。前后台、手动刷新及信笺正文往返本轮完成源码复核，未逐项采集真机请求。 [本地测试](../artifacts/validation/lobby-tab-poll-20261126/local-test-summary.json)

## 2026-11-26 答题横滑题图与线索过渡

- 冻结 Web `46188fc` 的 `GamePlayPage.tsx` 在切题时从已读场次数据切换题目。原生继续使用 ArkUI Swiper 跟手滑动，前后可读题的题卡同时从 `ordinaryClues` 投影各自已授权的线索与未读标记。未选中题的点击及读屏仍由 Swiper 屏蔽。真实新增的当前题线索面板复用项目的短入场。 [ArkUI Swiper](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-container-swiper/) · [ArkUI 组件内转场](https://developer.huawei.com/consumer/en/doc/HarmonyOS-Guides/arkts-enter-exit-transition/)
- 结构化题图和题干内联图片复用同一主题占位与 ArkUI 渐显。先按可用宽度和 16:9 预留空间，解码后按自然尺寸及原有高度上限布局，过渡时长复用 240ms。缓存命中直接显示，冷加载沿用选中题的下载时机和重试。减少动画时直接应用尺寸与内容。
- 调试包 `4f3e2eefa7515fd54d7cfd8db392eedd12459c5c7408b53f7114ad12403767dc` 完成 `scripts/hm.sh build`、HAP 和签名 profile 双验签及 `scripts/hm.sh run --skip-build` 安装启动。`scripts/hm.sh test` 通过 326 项，`scripts/hm.sh lint` 零错误、零警告，保留一条既有模糊性能建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/question-media-transition-20261126/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/question-media-transition-20261126/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/question-media-transition-20261126/lint.json)
- 固定隔离预览直板机执行 `python3 artifacts/private/aurora-glass-v2-20261125/question-media-transition-20261126/probe.py`。从第 4 题滑到第 5 题、滑回第 4 题、再滑到第 5 题。题图均显示，第 4、5 题分别显示 1、2 张对应线索卡。第 5 题题图和图片线索可打开，系统返回保留原题，再次返回启程。深色原图核对题图完整。受控弱网的动画逐帧时序、失败重试、读屏及减少动画开关待专项复测。 [真机报告](../artifacts/validation/aurora-glass-v2-20261125/question-media-transition-20261126/device.json)

## 2026-11-26 看图器双击缩放

- 共享看图器使用 ArkUI API 26 的单指 `TapGesture`，与原生拖动、双指捏合并行识别。双击在已有缩放边界内保持点按位置，放大后再次双击回到 100%。系统减少动画时直接应用缩放结果。
- 调试包 `3966e4fb76f5febcc3b187a32cf1f018787e743ddfa63e0baa6749c39a243770` 完成 `scripts/hm.sh build`、HAP 与签名 profile 双验签和 `scripts/hm.sh run --skip-build` 安装启动。`scripts/hm.sh test` 通过 323 项，`scripts/hm.sh lint` 零错误、零警告，有一条既有建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/image-viewer-double-tap-20261126/source/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/image-viewer-double-tap-20261126/source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/image-viewer-double-tap-20261126/source/lint.json)
- 固定隔离预览直板机，通过 `python3 artifacts/private/aurora-glass-v2-20261125/image-viewer-double-tap-20261126/probe.py` 在第 5 题实测。偏心双击放大到 200%，偏移约 `-35.8vp / 24.1vp`，单指拖动后偏移随手势更新，再次双击恢复到 100% 和零偏移。单击、复位按钮与关闭返回通过，实机原图核对底部提示完整。双指捏合、图集切换与减少动画开关未在本轮真机复测。 [真机报告](../artifacts/validation/aurora-glass-v2-20261125/image-viewer-double-tap-20261126/device.json)

## 2026-11-27 看图器开合与跟手翻页

- 题图、线索、收藏和来信共用 `StarwardImageViewerCover`。ArkUI 全屏模态负责 240ms 淡入缩放、反向关闭及系统返回。入场从 102.5% 缩放至原尺寸，四周在过渡中保持整窗遮罩。模态消失后退出暗色系统栏并释放该次查看。所有者失效时立即取消读图并清理。 [ArkUI 全屏模态](https://developer.huawei.com/consumer/en/doc/harmonyos-references/ts-universal-attributes-modal-transition/)
- `Swiper` 负责跟手位移、首尾回弹和页码落定，按钮也通过同一个 `SwiperController` 翻页。缩放超过 100% 时单指拖动当前图片，双指序列由原生捏合手势处理。保留当前和相邻图片的内存引用，邻图调用同一加载器和缓存策略。系统减少动画时取消开合转场和翻页惯性动画。 [ArkUI Swiper](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-container-swiper/) · [手势拦截](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-gesture-blocking-enhancement)
- 冻结 Web `46188fc` 的 `MediaViewer`、`ZoomableImage` 与实际样式在 388×771 的触屏视口重放。使用预览的三张有序图片，在浅色和深色下确认 Web 在松手后切图。原生沿用同样的内容结构、原图比例和控件，采用用户要求的跟手翻页。两端分别复核第一张原图。原生保留已确认的浅色缩放百分比。 [Web 对照](../artifacts/validation/image-viewer-swipe-20261127/web.json)

```sh
scripts/hm.sh build
scripts/hm.sh run --skip-build
STARWARD_VALIDATION_DIR=artifacts/validation/image-viewer-swipe-20261127 scripts/hm.sh lint
STARWARD_VALIDATION_DIR=artifacts/validation/image-viewer-swipe-20261127 scripts/hm.sh test
python3 artifacts/private/image-viewer-swipe-20261127/verify.py final
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output artifacts/validation/image-viewer-swipe-20261127/runtime.json
```

- 固定 DevEco Studio 26.0.0.851、SDK 26.0.0.105 和 DevEco CLI 1.3.0-stable。调试包 `55ee1455d3142b035120b65bb9f5117faa7b14535a9cac0c90fcb1a6885d6b17` 已构建，SDK 已验证 HAP 和签名 Profile，官方 CLI 已安装并启动。Hypium 344 项全过。codelinter 无错误或警告，有一条信笺模糊的既有建议。 [验签](../artifacts/validation/image-viewer-swipe-20261127/signature.json) · [Hypium](../artifacts/validation/image-viewer-swipe-20261127/local-test-summary.json) · [codelinter](../artifacts/validation/image-viewer-swipe-20261127/lint.json)
- 固定隔离 HTTPS 直板机验证单张题图和三张图片线索。三图在手指抬起前同时显示滑出的当前图和滑入的下一张，落定后通过短滑、首尾边界、反向滑动、上一张及下一张。双击、双指缩放、放大拖图与复位通过。关闭按钮、蒙层、系统返回均恢复原位置。点击后紧接系统返回做了三轮，每次回到原位并成功重新打开。已授权线索切回前台后仍停在原图。 [真机交互](../artifacts/validation/image-viewer-swipe-20261127/device.json)
- 原生有效视口实测 387.69×771.08vp，三图舞台约 359.69×501.23vp。Web 对照舞台为 360×501.14px。从全屏原图复核单图入退场采样中的遮罩到屏幕边缘，关闭后状态栏前景恢复。采样用于确认可见变化，动画时长未做逐帧测量。隔离 TLS 及透明系统栏检查通过，验收窗口内答题、命令、经验和已读记录增量均为零。系统减少动画开关、余指接续和媒体失败重试未在本轮独立注入。 [运行时](../artifacts/validation/image-viewer-swipe-20261127/runtime.json)

## 2026-11-26 护照抽屉玻璃蒙层

- 「修改资料」「修改密码」「外观」沿用同一个原生 `bindSheet`。此前仅设定背景蒙层颜色，面板材质只影响面板自身。现在通过现有 `StarwardModalBackdropState` 在入场时登记根窗口的 `StarwardGlassBackdrop`，关闭完成或编辑会话失效时释放。原生 Sheet 继续处理蒙层点击、手势和键盘避让。 [ArkUI 半模态参考](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-universal-attributes-sheet-transition)
- 调试包 `a29f71d4a34e28a84eea6fa78f405d2b706488be8ed2cac48ffce7f0ed9bdb09` 完成 `scripts/hm.sh build`、HAP 和签名 profile 双验签以及 `scripts/hm.sh run --skip-build` 安装启动。`scripts/hm.sh test` 323 项通过，`scripts/hm.sh lint` 无错误和警告，保留一条既有建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/passport-sheet-backdrop-20261126/source/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/passport-sheet-backdrop-20261126/source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/passport-sheet-backdrop-20261126/source/lint.json)
- 固定隔离预览直板机以 `python3 artifacts/private/aurora-glass-v2-20261125/passport-sheet-backdrop-20261126/probe.py after` 顺序核对资料、密码、外观。护照标题采样区在旧版浅色蒙层下保留 95.7% 强边缘，改后的三个抽屉在深浅两色均为 0%，关闭后的采样恢复到无抽屉基准。两主题密码抽屉原图核对状态栏背景连续，底层卡片轮廓和表单文字可辨。点遮罩、系统返回、重新打开、切换主题，以及昵称输入时先返回收键盘、再返回关闭均实测通过。未触发资料或密码保存，测试后恢复原主题。账号切换清理及关闭系统材质的回退本轮未单独注入。 [真机报告](../artifacts/validation/aurora-glass-v2-20261125/passport-sheet-backdrop-20261126/device.json)

## 2026-11-26 填空作答栏编辑材质

- 同一个 ArkUI `TextInput` 通过 `onEditChange` 切换后方的圆角背景。编辑态使用原生 `backdropBlur` 与现有深浅主题抬升底色，应用关闭材质时以实色保持对比度。胶囊高 50vp，原生键盘、焦点、输入草稿和作答栏布局沿用现有路径。该版本空闲层配置了 `THIN`，页面内生效限制及修正见后续空闲玻璃记录。 [输入编辑状态](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-basic-components-textinput/) · [ArkUI 背景模糊](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-universal-attributes-background/)
- 调试包 `161083c5023728c14ccc4b8e3f2e02a95f9debf0b7b1b79c703ee848c7ec3ed7` 完成 `scripts/hm.sh build`、HAP 和签名 profile 双验签，以及 `scripts/hm.sh run --skip-build` 安装启动。`scripts/hm.sh test` 通过 323 项，`scripts/hm.sh lint` 无错误或警告，有一条既有建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/gameplay-input-material-20261126/source/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/gameplay-input-material-20261126/source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/gameplay-input-material-20261126/source/lint.json)
- 固定隔离预览直板机在「关于初见的故事」第 5 题实点输入框并按系统返回，对照深浅原图与键盘避让。编辑态胶囊位于键盘上方，输入提示与光标可辨。浅色修改前后同位置采样的平均水平灰度边缘差从 5.149 降至 1.177，胶囊外同图取样不变。两种主题收起键盘后，输入框内部采样与各自未编辑原图像素一致。实测输入、收起键盘、再次聚焦保留草稿，随后清空测试草稿、恢复原主题。使用 `devecocli ui layout --mode full --format json`、`devecocli ui screenshot --path` 和 `hdc shell uitest uiInput keyEvent Back` 采集，深色采集和对照计算见私有证据目录的 `probe.py` 和 `compare.py`。只读题和应用关闭材质后的回退未在本轮真机复测。 [真机报告](../artifacts/validation/aurora-glass-v2-20261125/gameplay-input-material-20261126/device.json)

## 2026-11-26 作答栏空闲玻璃

- API 26 的完整系统折射在指定区域和组件中生效。作答区的未编辑输入和折叠选择栏共用 `StarwardAnswerCapsuleMaterial`，用 ArkUI `backgroundEffect` 实时采样背后的题面，复用 `glass_floating` 并按能力启用 UIDesignKit 静态边缘光。窗口失活时由 ArkUI 切至主题抬升色。光效初始化失败时玻璃底板继续绘制，编辑态沿用已验证的局部模糊。 [沉浸光感生效范围](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/arkts-immersive-light-sense-faq/) · [UIDesignKit 点光源](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/ui-design-hdseffect/)
- 调试包 `9a15bb5bb9b2e429e8aef3188d234cc38ae9f41df3e506fe289221eee4a82ad0` 完成 `scripts/hm.sh build`、HAP 和签名 profile 双验签，以及 `scripts/hm.sh run --skip-build` 安装启动。`scripts/hm.sh test` 通过 323 项，`scripts/hm.sh lint` 无错误或警告，有一条既有建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/gameplay-idle-glass-20261126/source/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/gameplay-idle-glass-20261126/source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/gameplay-idle-glass-20261126/source/lint.json)
- 固定隔离预览直板机通过私有 `gameplay-idle-glass-20261126/probe.py after --interaction --editing` 采集第 3 至 5 题。深浅原图核对填空和选择胶囊后方的线索依稀可辨，答案和操作文本可读。浅色同位置内部灰度边缘均值由 12.372 降至 1.176（只读填空），由 17.809 降至 1.164（折叠选择）。空闲胶囊几何一致，选项展开和 Back 关闭通过。填空键盘起落通过，编辑态采样与上一版一致，收键盘后回到空闲玻璃。应用材质关停和失活回退未单独注入。 [真机报告](../artifacts/validation/aurora-glass-v2-20261125/gameplay-idle-glass-20261126/device.json)

## 2026-11-26 原生光感宿主

- 独立签名包通过 `python3 artifacts/private/starward-native-tabs-probe/run-probe.py --mode arkui hds control` 对照 ArkUI Tabs、HdsTabs 与普通作答底座。明确设置页签宽高后，两种页签都显示原生折射，真机通过文本焦点、键盘避让、输入草稿、Back 后位置恢复和单独按钮。ArkUI 点击输入／按钮各额外派发一次页签点击，HdsTabs 两次均为零；两者都保留原生 `TabBar` 祖先。正式答题页的 Swiper 和锚定选项联动、读屏及外接键盘未纳入独立实验。 [试验报告](../artifacts/validation/aurora-glass-v2-20261125/native-glass-hosts-20261126/tab-host-experiment.json)
- 旧头像侧栏由官方 `PromptAction.openCustomDialog` 使用 `THICK` 沉浸材质。答题选择沿用原生 `bindPopup` 锚点并通过 `CustomPopupOptions.systemMaterial` 采用同档材质。首个整合签名包实测浮层与作答栏相距 12vp，四个 Radio 均禁用，关闭按钮、外侧点按、系统返回均回到同题。题图的红绿轮廓透过浮层可辨。该固定样本不具备可操作的选项媒体和超长选项，未在本轮实测。 [弹层参考](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/ts-universal-attributes-popup/) · [选择浮层整套实测](../artifacts/validation/aurora-glass-v2-20261125/native-glass-hosts-20261126/choice-popup-device.json)
- 启程在自身页签内用 `Navigation.title` 承载身份和品牌标记。原生标题宿主透明，`THICK` 材质作用在各胶囊表面。关闭材质阴影后，旧标题下沿的分界消失，15 个跨边界像素全部与页面原底色一致。收藏切回启程的 20 帧均保持正文可见，头像到护照及返回通过。用私有 `native-glass-hosts-20261126/lobby.py` 复现。 [启程真机报告](../artifacts/validation/aurora-glass-v2-20261125/native-glass-hosts-20261126/lobby-title-device.json)
- 答题在透明 `NavDestination.title` 中绘制返回与场次名胶囊，材质为 `THICK`，背景延续原有页面与状态栏过渡。浅色真机同题取胶囊外和状态栏 8 个点，与原页面最大通道差 1。上下滚动显隐时答题视口尺寸一致，真实 IME 期间标题常显，点返回到启程。选择浮层打开和 Back 返回在最终包通过。用私有 `native-glass-hosts-20261126/gameplay-title-probe.py` 复现。正确星芒期间标题按实际遮挡状态隐藏，该状态及深色标题本轮未单独实测。 [答题真机报告](../artifacts/validation/aurora-glass-v2-20261125/native-glass-hosts-20261126/gameplay-title.json)
- 调试包 `511a058014d194781bcece607fddf9f0fabc48d9d9224afc7060464df3b50a33` 完成 `scripts/hm.sh build`、HAP 和签名 profile 双验签，以及 `scripts/hm.sh run --skip-build` 安装启动。`scripts/hm.sh test` 通过 323 项。`scripts/hm.sh lint` 无错误或警告，保留一条既有建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/native-glass-hosts-20261126/source/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/native-glass-hosts-20261126/source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/native-glass-hosts-20261126/source/lint.json)

## 2026-11-26 正式作答栏浮动页签

- 用户批准在已推送的 `a00fc45` 上接入。单内容页 HdsTabs 承载答题视口和原生浮动底板，现有题目 Swiper 管理切题。50vp 输入和主操作位于 58vp 原生栏内，启用原生背景折射时只使用一层底板。编辑时切到透明栏，保留原生输入实例及局部 18vp 高斯模糊。设备不支持沉浸材质时采用已有作答容器。 [HdsTabs 原生材质](https://developer.huawei.com/consumer/cn/doc/doccenter-references/api/ui-design-hdstabs/)
- 隔离真机运行私有 `native-answer-dock-20261126/probe.py --hap <签名包> --label final`。`0f6b5a9b…` 隔离预览通过只读填空、下一题主操作、原生选项及四个禁用 Radio、点击外侧与系统返回、真实 IME、草稿及双向横滑。三个状态的作答栏上下边缘均与推送版相差 1px，编辑态恢复原先宽度。 [完整真机行为](../artifacts/validation/aurora-glass-v2-20261125/native-answer-dock-20261126/device.json)
- 最终包 `223263aee30331b1baf1fed3844de80838dc1eda1c5a6195f6bc03a5b872cce6` 额外关掉编辑态的系统分隔线，完成构建、双验签和安装启动。`scripts/hm.sh test` 323 项通过，lint 零错误、零警告与一条既有建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/native-answer-dock-20261126/source/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/native-answer-dock-20261126/source/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/native-answer-dock-20261126/source/lint.json)
- 最终包用私有 `ime_quick.py` 和 `scroll_check.py` 在同一隔离预览复验。真实 IME 收起后，浮动栏和内容视口恢复原坐标。输入框外三个采样点与已批准编辑态的最大 RGB 通道差为 1。上下滚动时题面移动、标题隐显，作答栏与视口位置固定，随后通过进度星点切题。本轮使用浅色主题及触控，未单独测试深色、无材质设备、无作答内容状态、读屏和外接键盘。 [最终包真机报告](../artifacts/validation/aurora-glass-v2-20261125/native-answer-dock-20261126/final-package-device.json)

## 2026-11-27 作答栏独立胶囊和智感握姿

- 在直板机独立示例上验证 HdsTabs 的 MiniBar。收起时迷你栏固定 58vp，展开至 120vp 时主栏收缩为 58vp。正式作答栏保留透明的原生 TabBar。输入／选项与可执行的空闲主操作各用 `THICK`。主操作在材质上铺到边缘的半透明冰蓝渐变，使用白色前景。禁用使用原生背景模糊与低强调冰蓝色，取消操作阴影。 [MiniBar 探针](../artifacts/validation/aurora-glass-v2-20261125/split-dock-20261127/minibar-probe.json) · [系统材质生效范围](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/arkts-immersive-light-sense-component-adaptation/)
- `HoldingHand.ets` 使用 API 26 SDK 的 `motion.on('holdingHandChanged')`。仅在当前可见答题栏监听，离开时释放，识别结果只在本地驱动布局。清单中的 `ohos.permission.DETECT_GESTURE` 属系统授权。未握持、两手和未知状态按默认右侧显示。 [官方动作感知指南](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/motion-guidelines/) · [系统授权权限](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/permissions-for-all/#ohospermissiondetect_gesture)
- 先前候选在固定隔离直板机验证了实际键盘避让、重聚焦草稿、原生横滑及「前往下一题」。选择浮层居中，四项只读，关闭按钮、外侧点击与系统返回可关闭。独立包注入左侧事件后验证镜像及同一浮层锚点。用户随后在真机确认真实左右手换握可切换按钮位置。 [真机交互](../artifacts/validation/aurora-glass-v2-20261125/split-dock-20261127/device.json) · [左侧布局检查](../artifacts/validation/aurora-glass-v2-20261125/split-dock-20261127/injected-left.json)
- 蓝底白字版本 `scripts/hm.sh build` 成功，SDK 完成 HAP 与 profile 验签。 `scripts/hm.sh test` 通过 340 项，`scripts/hm.sh lint` 为零错误、零警告及一条既有建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/split-dock-20261127/blue/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/split-dock-20261127/blue/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/split-dock-20261127/blue/lint.json)
- 蓝底白字候选装至固定隔离直板机，浅色和深色均核对可用蓝底白色前景、无白色描边、浮层展开后的原生禁用和浮层居中。外观已恢复「跟随系统」。 [深浅主题真机报告](../artifacts/validation/aurora-glass-v2-20261125/split-dock-20261127/color-device.json)
- 以归档的权威永久锁定选择题快照，在隔离 HTTPS 真机验证淡冰蓝禁用操作。测试包只更换隔离 CA。点击提交无效且下缘无残影，四个选项可看但不可改选，系统返回后锁定及错误次数保持原值。服务收到零次答题及入场请求。已恢复固定预览连接并安装最新签名包。深色锁定、无材质设备、读屏和外接键盘未单独实测。 [锁定真机报告](../artifacts/validation/aurora-glass-v2-20261125/split-dock-20261127/blue/locked-ice-device.json) · [截图](../artifacts/validation/aurora-glass-v2-20261125/split-dock-20261127/blue/locked-ice-dock.png) · [最新验签](../artifacts/validation/aurora-glass-v2-20261125/split-dock-20261127/inactive/signature.json)

## 2026-11-27 全局抽屉头部与玻璃

- 五处原生 `bindSheet` 共用 `StarwardSheetStyle`。选择题的锚定浮层和各底部抽屉共用 `StarwardSheetHeader`，各功能仍持有滚动、关闭、账号与媒体生命周期。首次隐私同意保留不可跳过的系统门槛。 [API 26 系统材质](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/arkts-immersive-light-sense-component-adaptation/)
- 同一题图、同一台直板机分别装包。显式透明底色与 `THICK` 仍录得均匀 RGB。给 `THICK` 叠加 `COMPONENT_THIN` 后五点各通道最大只差 1 级。单独采用透明底色与原生 `COMPONENT_THIN` 时，同一行红通道差 24 级且能看见题图的蓝色轮廓。最终底部抽屉使用这套原生参数，顶栏至系统区的共享透明蒙层在各次关闭后恢复。 [透明配置](../artifacts/validation/aurora-glass-v2-20261125/global-sheet-20261127/explicit-transparent-experiment.json) · [叠加配置](../artifacts/validation/aurora-glass-v2-20261125/global-sheet-20261127/thick-with-thin-experiment.json) · [原生模糊对照](../artifacts/validation/aurora-glass-v2-20261125/global-sheet-20261127/native-thin-experiment.json)
- 头部候选验证提示、护照资料／密码／外观、登录帮助和已领奖励，覆盖头部关闭、外点、返回和真实键盘优先 Back。最终固定预览包复验提示和护照资料。源码一致的隔离 CA 包复验登录帮助和已领奖励，回放零次业务写入。头像裁剪、首次隐私同意、深色和外接键盘本轮未单独复验。 [六处交互](../artifacts/validation/aurora-glass-v2-20261125/global-sheet-20261127/device.json) · [最终包真机](../artifacts/validation/aurora-glass-v2-20261125/global-sheet-20261127/final-native-thin-device.json)
- 底部锚定 `bindPopup` 隔离原型以选择题相同的 `THICK` 渲染同一条提示。五点红通道差 46 级，相同位置最终 `bindSheet` 差 24 级。原型两侧各 12vp，距屏底约 29vp，点关闭、系统返回和点蒙层均留在原题。只验证了阅读提示，表单、拖拽和隐私门槛未用此宿主验证。设备已恢复固定预览签名包和原连接。 [THICK Popup 对照](../artifacts/validation/aurora-glass-v2-20261125/global-sheet-20261127/hint-thick-popup-device.json)
- 最终包构建及 HAP、profile 验签通过。测试 340 项通过。lint 无错误、无警告，保留一条叙事页面的既有建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/global-sheet-20261127/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/global-sheet-20261127/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/global-sheet-20261127/lint.json)

## 2026-11-27 题卡文字层级与设置会话

- 同一固定隔离真机用 `scripts/hm.sh run --skip-build` 对照旧包及新版。第 7 题保持两行标题和六行正文，标题框从 190px 增至 218px，题干框从 576px 收至 546px，配图尺寸一致。隐藏标题题保持正文起点和图文顺序。浅色原图保存在私有目录，报告保留几何及哈希。深色、宽窗和长纯文本题未单独实测。 [排版对照](../artifacts/validation/aurora-glass-v2-20261125/question-typography-20261127/device.json)
- 旧包从护照点「设置」触发 `/me/progress-watches` 的 `404 NOT_FOUND`，同时 `/me` 为 200。进度订阅现在和 Push 订阅共用会话失效判定。相同真机和隔离接口再次验证进入、返回及重新进入设置，登录保留。 [设置复现与复验](../artifacts/validation/aurora-glass-v2-20261125/question-typography-20261127/settings-404-device.json)
- `scripts/hm.sh build`、HAP 和 profile 双验签、安装启动通过。 `scripts/hm.sh test` 通过 344 项，包括 4 项进度订阅回归。 `scripts/hm.sh lint` 零错误、零警告及一条既有建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/question-typography-20261127/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/question-typography-20261127/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/question-typography-20261127/lint.json)

## 2026-11-26 全屏判题反馈与圆角

- 最终包复用答对星芒的全屏蒙层和位置。答错暖玫瑰色双环、提示图标与进度条直叠玻璃。一次性真机 HTTPS 选择题验证关闭后的原题、有效答题回执以及 503 的胶囊重试恢复。两帧进度线实心段从 245px 缩到 69px，之后自动关闭。另用早期包验证草稿清空重进、各类关闭和正确 EXP 回执。保留两个签名包的独立行为记录。 [全屏反馈](../artifacts/validation/aurora-glass-v2-20261125/answer-judgment-20261126/countdown-device.json) · [草稿与回执](../artifacts/validation/aurora-glass-v2-20261125/answer-judgment-20261126/isolated-device.json)
- `AnswerHaptics` 使用 API 26 SensorServiceKit。按有效回执选择成功、失败预设，不支持指定预设时各用一次不同时长的触摸反馈。两版 HAP 含 `ohos.permission.VIBRATE`。实际马达振感、系统触感关闭后的行为、减少动画和深色外观均未单独实测。 [华为振动接口](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-vibrator/)
- 固定预览及一次性隔离包通过 SDK HAP 与 profile 验签，编译产物及模块清单逐字节一致。最终包已通过官方 `scripts/hm.sh run --skip-build` 装机并恢复到固定预览首页。 `scripts/hm.sh test` 通过 324 项，lint 零错误与警告，有一条既有建议。一次性测试环境已停止。 [验签](../artifacts/validation/aurora-glass-v2-20261125/answer-judgment-20261126/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/answer-judgment-20261126/local-test-summary.json) · [lint](../artifacts/validation/aurora-glass-v2-20261125/answer-judgment-20261126/lint.json)

## 2026-11-26 答题触感与作答栏切题过渡

- `ohos.permission.VIBRATE` 为已声明的系统授权，权限校验拒绝使用 `201`。应用按 `physicalFeedback` 调用，受系统触感反馈开关控制。本机该开关原为关闭，预设及短振回退返回 `14600101`。临时启用后，两种预设都成功，随后恢复原系统状态。另核对应用开关默认开启、关闭值跨冷启动保留，以及应用内入口打开官方声音和振动页面。 [权限清单](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/permissions-for-all/) · [振动场景和权限错误](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-vibrator/) · [设备操作错误](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/errorcode-vibrator/) · [系统开关复原](../artifacts/validation/aurora-glass-v2-20261125/answer-haptics-transition-20261126/system-switch.json)
- 最终隔离包验证已答填空与待答选择双向横滑、恢复已选项、相同的浮动底板边界和选择浮层命中。包含多次自动化输入的第一轮收到 3 个有效回执，超出原计划的 2 个，保留原报告并拆分补验。最终同包单次选择题点击产生 1 个新回执和 1 次成功下发的失败振动，短滑取消无额外回执。只记录系统接受调用，未人工判断触感强弱或逐帧量测动画。 [双向滑动与预设回执](../artifacts/validation/aurora-glass-v2-20261125/answer-haptics-transition-20261126/device-final.json) · [单击与系统设置入口](../artifacts/validation/aurora-glass-v2-20261125/answer-haptics-transition-20261126/device-link-and-motion.json)
- 固定预览包和隔离包均完成 SDK 双验签，编译代码和模块清单一致。已安装固定预览包并停止一次性隔离环境。本地测试 324 项通过，lint 无错误和警告，保留一条既有建议。 [验签](../artifacts/validation/aurora-glass-v2-20261125/answer-haptics-transition-20261126/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/answer-haptics-transition-20261126/local-test-summary.json)

## 2026-11-26 答题视频全屏方向

- 答题的原生 ArkUI Video 收到当前尝试的全屏事件后，使用现有旋转校正后的显示尺寸选择方向。主窗口通过 `getPreferredOrientation` 保存原策略并串行更新。离开全屏、失败、关闭和授权失效释放对应请求。 [华为窗口方向 API](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/arkts-apis-window-window/)
- 固定隔离预览已完成场次「清宫那点事」的通关线索，普通封面打开保持 1260×2720，点原生全屏后为 2720×1260，第一次系统返回回到竖屏视频预览，第二次返回第 1 题。试验只读取现有进度和视频。竖版、旋转元数据样本的实播以及独立的 BGM 交互未复验。 [真机报告](../artifacts/validation/aurora-glass-v2-20261125/video-fullscreen-20261126/landscape-device.json)
- 官方调试构建、安装与 SDK 双验签通过。本地 Hypium 326 项通过，两项新增覆盖比例选择、保存原策略和并发进入退出。lint 无错误和警告，有一条既有建议。 [签名](../artifacts/validation/aurora-glass-v2-20261125/video-fullscreen-20261126/signature.json) · [单测](../artifacts/validation/aurora-glass-v2-20261125/video-fullscreen-20261126/local-test-summary.json)

## 官方本机输入

- IDE：`/Applications/DevEco-Studio.app/Contents`。
- 工程模板：`plugins/openharmony/lib/templates/project/New Project/code template/`。
- 模块模板：`plugins/openharmony/lib/templates/module/New Module/code template/`。
- Empty Ability：`plugins/openharmony/lib/templates/ability/Empty Ability/code template/`。
- 工程配置 schema：`tools/hvigor/hvigor-ohos-plugin/res/schemas/ohos-project-build-profile-schema.json`。
- 模块配置 schema：同目录 `ohos-module-build-profile-schema.json`。

工程级 `hvigorfile.ts` 导入 `appTasks`；HAP 模块导入 `hapTasks`，来源都是 `@ohos/hvigor-ohos-plugin`。二者导出 `{ system: appTasks/hapTasks, plugins: [] }`。工程 `build-profile.json5` 负责 products、SDK、runtimeOS、签名与 modules；模块文件负责 `apiType: stageMode`、buildOption、targets。模板中的 `signingConfig: default` 不能证明签名材料存在。

SDK 安装元数据为 HarmonyOS 26.0.0 Release / API26 / 26.0.0.105。商业 HarmonyOS 工程使用 `runtimeOS: HarmonyOS`；SDK 字符串应与工程生成器结果和真实编译器核验。不要因为 SDK 内含 `openharmony` 目录改为 OpenHarmony 目标。

## 命令入口

以下命令应在本项目根目录执行，构建脚本统一使用 IDE 配套运行时。

```sh
export NODE_HOME=/Applications/DevEco-Studio.app/Contents/tools/node
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
export PATH="$NODE_HOME/bin:$PATH"
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw --version
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
```

`DEVECO_SDK_HOME` 由内置插件的 `src/sdk/lib/property-get.js` 支持。Hvigor 的 `--help` 已实际执行；上面的 `assembleHap` 仍需有工程后真实执行确认。无签名材料时保留 unsigned HAP 构建验证，不把它算成安装验证。

已安装 CLI 的 `--help` 确认以下入口（本次未使用它们写工程或签名）：

```sh
devecocli create --project-path <new-directory> --app-name Starward --bundle-name com.sitkin.starward --api-level 26
devecocli build --product default --modules entry --build-mode debug
devecocli signature generate --help
```

`create` 的现有目录覆盖行为须在新临时目录中核验，避免覆盖本项目已有 docs 和配置。签名生成属于独立步骤，可能要求华为开发者账号，不应复制其他应用的签名配置。

## Local Test / Hypium

实际读取了 CLI 自带官方文档：

```sh
devecocli docs read '开发指南/开发自测试/测试框架/代码测试/Local_Test/ide-local-test'
devecocli docs read 'FAQ/应用测试/使用命令行执行单元测试脚本常见问题和解决方案/faqs-app-test-26'
```

[官方 Local Test 指南](https://developer.huawei.com/consumer/cn/doc/doccenter-deveco-studio/ide-local-test)明确支持 Stage 模型 ArkTS，不能测试系统 API 或 C/C++。测试位于模块 `src/test/`，手写测试要在 `List.test.ets` 引用。

```sh
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw test -p module=entry -p coverage=false --no-daemon
```

可用 `-p scope=SuiteName#methodName` 或 `-p scope=SuiteName` 限定用例；多个值用英文逗号隔开。API26 文档还支持绝对路径 `.patch/.diff` 的 `-p patch=<path>`。此入口会使用 SDK `previewer/common/bin/Previewer`，不是 Node 替代执行 ArkTS。

必须读取以下真实结果，并核验用例数和失败数：

- `entry/.test/default/intermediates/test/coverage_data/test_result.txt`。
- 启用覆盖率时：`entry/.test/default/outputs/test/reports/index.html`、`coverageReport.json`。
- Previewer 原始日志：`entry/.test/default/intermediates/test/coverage_data/coverage.log`。

只有构建退出码为 0、没有上述结果或用例数为 0 时，不能标记单测通过。脚本必须使用正确 cwd 和上述环境；官方 FAQ 明确把脚本环境变量和 cwd 缺失列为 Local Test 不执行的原因。

## Instrument Test / UiTest 与设备

本次 `hdc list targets` 的只读查询识别到 1 台设备，未记录标识。设备 API、签名可用性仍由实际验证记录确认。未发现家目录 `.ohos/` 签名目录，这不能排除 IDE 或其他安全位置保存账号材料；不能据此宣称已具备调试签名。

官方 FAQ 要求先安装应用 HAP 与 `ohosTest` HAP，再执行测试 runner，例如：

```sh
hdc install <entry-default-signed.hap>
hdc install <entry-ohosTest-signed.hap>
hdc shell aa test -b com.sitkin.starward -m entry_test -s unittest OpenHarmonyTestRunner -s timeout 15000
```

`entry_test` 与 runner 名称必须与最终测试模块生成结果一致。只有安装、启动、测试报告、日志和截图齐全后，才算打通真机验收；Local Test 不能替代 ArkUI UI 验证。
