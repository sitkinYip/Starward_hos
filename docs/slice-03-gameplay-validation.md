# 入场与答题主链（2026-11-04）

按用户要求拆小点顺序推进：每点先完成直板机交互和独立一次性真实HTTPS后端验证，再进入下一点。固定人工预览的账号、DB及凭据保留，故障及答题实验使用另一套临时玩家；Web和后端仓库只读。未改动的资料、头像、改密及底栏效果不重复完整验收。折叠等设备专项后置。

| 顺序 | 功能及逐状态 | 当前状态 |
| --- | --- | --- |
| E0 | 重启DevEco/HDC，新API26手机调试签名、安装启动、隔离HTTPS可达 | 已通过：官方IDE重新自动签名，官方CLI在新手机安装启动；A阶段历史包27be…及其runtime-02五项通过，当前B包证据见后文 |
| E1 | 入场pending/单飞、真实成功、同requestId原体重试、准入失败、返回再进与账号迟到隔离 | 已通过本轮直板机与真实隔离HTTPS范围；主路径11、503重试7、丢响应重试7、退出迟到8，报告分别保留包及源码绑定 |
| E2 | 权威快照取题、入场前题目null、未来题不泄露、读取失败/重试、返回恢复 | 已通过本轮范围：主路径及返回恢复，GET503/真实GET恢复5项；没有独立取题endpoint |
| E3 | 文本/选择答题、空输入、pending、错答200、冷却/锁定、同ID/原答案重试、账号边界 | 本轮普通文本/选择范围通过：text-02 12项、manual-05 18项、cooldown 11项含未选零POST、lock 6项、503/drop各9项及退出迟到8项；均有直板机与真实隔离HTTPS证据 |
| E4 | 后端进度、题号导航、手动下一题及autoNext、回访恢复 | 本轮普通主链通过：手动上题只读/下一题、权威进度、完成同步与回访，以及独立autoNext 6项；题目可见性边界见E2 |
| E5 | 最后一题完成、权威玩家经验和历史回源、完成页/返回、不重复提交或重复反馈 | 本轮普通完成范围通过：组合完成与100XP、历史2/2及GET不重复提交/庆祝，单题正常内联完成7项；护照XP UI未额外重验，终章/出口不在本轮范围 |

权威契约：后端 `c28f488d6b682ae213713ccdd2d992595a941ae3`，Web `4b7d1a0a00051ac630e459b0fd6c074f821d7455`，本轮只读核验工作树干净。GET `/assignments/:id`返回完整场次；POST `/start`只传`requestId`；POST `/answers`传`sessionLevelId, answer, requestId`；最后一关成功由服务端直接完成，不增加finish接口。错误响应不当空成功，incorrect不因HTTP200当作正确。

本轮覆盖普通文本/选择、正常完成的业务主链。剧情、线索演出、媒体播放、奖励领取、finale/出口编排各自仍需后续切片；不把普通主链通过扩大为它们已迁移。所有写入、题目可见性、进度、等级与惩罚以后端为准。

## 小游戏星冕通关印记 · 逐状态验收（2026-12-14）

本切片以用户确认的六张 390 × 844 Web 手机图和 `questions-web` 本地 `9aa409c83e194018a2b803dea6eb5bfb453a716f` 工作区的星冕改动为参考。该工作区与线上发布版本分别记录。用 API 26 USB 直板机、独立 PocketBase 和独立 HTTPS CA 验证。

| 状态 | 验收项 |
| --- | --- |
| 深浅完整战绩 | 题名、星冕与已通关胶囊、摘要和两格指标、题干、通关线索按顺序出现，悬浮作答栏保留再次体验和前往下一题。 |
| 深浅长文竖图 | 保持页顶，原始树验证战绩带完整在首屏、位于题干上方，作答栏与战绩带无交叠。 |
| 单指标、空白摘要与极简 | 单指标整行，零用时显示 0 秒，空白摘要提升「已通关」为主标题。无指标时不画分隔线。 |
| 未通关及题卡封印 | 未通关仍在原顺序显示启动提示，普通题保持既有样式。冷却、锁定优先于完成边缘。 |
| 动效与材质 | 深色留存相隔约 1.5 秒的双帧定位公转金点。离屏、宿主停用或系统减少动画时保留完整静态星冕。无模糊时采用实体底面。 |
| 回归及恢复 | 分别记录主仓构建、Lint、Hypium、签名包模块、隔离回执、Hiview 时间窗、临时环境清理及固定账号和数据库的恢复。 |

API 26 Debug 构建和签名通过，改动文件 0 ArkTS 告警。Lint 0 Error、0 Warning。Hypium 串行全量 751/751 通过，0 失败、0 忽略。新增 5 项覆盖数据投影、零值、窄宽度、完成边缘与封印优先级、动效门控。私有副本删除减少动画判断后，目标用例按预期失败。

五个隔离场景共留存七张 1260 × 2720px USB 原图。深浅长题的战绩带尺寸均为 1048 × 486px，100% 位于首屏，底边距作答栏 1038px。双指标各宽 469px，单项得分行宽 964px。深色两帧相隔 1.501 秒，金点在原位轨道上顺时针变化约 33.3°。系统减少动画和材质关闭未做专项真机切换。 [真机原图、节点与 HTTPS 台账](../artifacts/private/minigame-record-aurora-20261214/report.md)

两份私有预览 HAP 均重装依赖后全量非增量编译并签名，ArkTS 字节码相同且各自包含 Lottie 模块。隔离至恢复窗口内 Hiview 记录 0 JS Crash、0 CPP Crash。一次性账号、数据库、HTTPS 服务、USB 临时映射及本轮设备文件已清理。固定 CA 预览包和固定 USB 映射已恢复，手机停在 `starward_preview` 护照页，外观为「跟随系统」。固定数据库完整性检查通过，45 张业务表的内容哈希一致。

## 极光庆祝动效验收（2026-12-14）

| 状态 | 验收项 |
| --- | --- |
| 浅色与深色终章从 IME 提交 | 一层系统栏贯通的极光玻璃，金蓝星环持续移动，确认按钮与留白完整，确认后揭示最终线索。 |
| 浅色普通多题从 IME 提交 | 冰蓝星轨与等宽题数星核，确认后进入组合线索。 |
| 浅色与深色升级 | 隔离后端回执触发升级，星冠与流金级别徽章持续律动，确认后关闭。 |
| 减少动画、退后台与不可见 | 系统减少动画时保留静态构图，离屏或退后台停止装饰动效，保留业务确认与无障碍。 |

定版真机通过浅色终章、深色终章、浅色普通组合、浅色升级及深色升级五种状态。五次均从实际软键盘可见时提交，键盘收起后确认按钮高 156px、下方留白 104px。终章实点进入旅程出口和归档线索，普通组合实点进入组合线索，两次升级均由独立 PocketBase 回执从 Lv.1 结算至 Lv.3，点「继续冒险」回到答题页。单层极光玻璃覆盖状态栏和手势区，1.500–1.505 秒的双帧中均可看到轨道、星核和外围星光变化。[20 张真机原图、节点、几何和后端台账](../artifacts/private/gameplay-celebration-aurora-20261214/report.md)

API 26 Debug 的 `scripts/hm.sh build` 通过，改动文件 0 ArkTS 告警。Lint 0 Error、0 Warning。官方 Hypium 全量重跑 744/744，0 失败、0 忽略。覆盖原生透明参数、安全区、窗口限高、键盘门控、色调切换及减少动画／可见性门控。系统开关、退后台和入场时序的专项真机测量仍待执行。[主机汇总](../artifacts/validation/local-test-summary.json)

预备轮发现私有 HAP 缺少 Lottie 记录，首次启动出现 1 次 JS Crash。两套私有工程均清理缓存、重装依赖、关闭 Hvigor 增量编译并核对签名包中的 Lottie 字节码。定版回归至恢复完毕的 Hiview 时间窗为 15:20:21–15:30:09，0 JS Crash、0 CPP Crash。临时环境和手机采集文件已清理。定版源码使用原固定 CA 构建并恢复了 `com.sitkin.starward.preview`、固定 USB 映射和「跟随系统」外观，手机停在 `starward_preview` 护照页。固定预览 45 张业务表内容哈希一致。

## 完成提示与键盘收起回归（2026-12-14）

| 状态 | 预期 |
| --- | --- |
| 终章或普通多题的最后一题提交成功，软键盘仍可见 | 完成提示保持待展示，键盘收起后继续原有确认顺序。 |
| 键盘避让区已清空，答题滚动视口尚未恢复 | 完成提示按完整窗口和安全区限高，标题、确认按钮及底部留白可见。 |
| 终章已进入无完成提示的阶段，或普通单题已完成 | 按原有流程继续，不增加弹窗尺寸或键盘门控。 |
| Rank 提示、文字和组合线索 | 保留各自的原生弹窗和确认行为，按完整窗口限高。 |

视觉对照沿用冻结 Web `46188fc585026066bd1e92d52ce162c3bb827cde` 的终章和组合完成提示。浅色与深色终章核对 24vp 玻璃表面、荣耀金徽章、完整确认按钮和底部留白，点按后继续揭示线索与旅程出口。普通多题核对冰蓝徽章、完成数量和组合结果入口。三种状态均从软键盘可见时直接提交，留存收起前后原图与节点。

- `scripts/hm.sh build`：API 26 Debug 编译、打包及 `SignHap` 成功（未安装或启动）。
- `scripts/hm.sh lint`：报告 `artifacts/validation/lint.json` 无错误与警告，仅有 1 条既有 `NarrativeLetterSubcomponents.ets` 模糊性能建议。
- `scripts/hm.sh test`：重跑后的官方本地 Hypium 全量测试 738/738 通过，0 失败、0 忽略。覆盖窗口限高、键盘收起门控、`KeyboardAvoidMode.NONE` 和终章／普通组合共同使用的 24vp 圆角。私有副本改回 0vp 后，对应断言按预期失败。[全量报告](../artifacts/validation/local-test-summary.json)
- USB 直板机分别在浅色终章、深色终章和浅色普通组合中打开真实软键盘。三组答题视口均缩减 1021px（314.15vp），在 IME 可见时实点提交。隔离 PocketBase 回执均为 HTTP 200 正确结算，键盘收起后提示完整显示。终章明暗面板均为 1104 × 1112px，普通组合为 1104 × 1029px。三个确认按钮高度均为 150px，距面板底边 106px（32.62vp），首屏无需滚动。确认后打开两组终章的出口与归档线索，以及普通组合线索。[真机原图、节点和 HTTPS 台账](../artifacts/private/gameplay-finale-glass-regression-20261214/report.md)
- 本轮按预览包名和时间窗复核 Hiview，0 JS Crash、0 CPP Crash。临时 HTTPS、USB 临时映射和手机采集文件已清理。定版源码使用原固定 CA 重签并覆盖安装 `com.sitkin.starward.preview`，固定映射已恢复，服务为 `running: true`、`verified_direct_login`。手机确认为 `starward_preview`，外观为「跟随系统」，停在干净的护照页。恢复时一次尝试打开护照的点按关闭了前景首页信，更新一条既有 `dismiss` 回执。另一条待看首页信保留，场次、作答、进度、经验、奖励与通知数据在时间窗内未变。
- 冻结 Web 使用相同提示文案、主题、题数及约 388 的视口宽度复核。完成提示未见裁切或直角阴影截断。后续组合线索仍显示其自有内框和线条。系统减少动画开关和连续动效时序本轮未做真机专项验收。

## 全屏极光庆祝 · 逐状态验收（2026-12-14）

以同宽直板机上的「回答正确」演出为材质和构图基准。冻结 Web 继续作为内容、触发顺序和交互基准。

| 状态 | 预期 |
| --- | --- |
| 浅色、深色终章，键盘内提交 | 正确回执与键盘收起后显示全屏玻璃、荣耀金星芒和悬浮确认。外部点按与返回均保留终章确认要求。确认后按原流程揭示线索和出口。 |
| 普通多题完成 | 键盘收起后显示冰蓝双轨和完成题数。确认后继续组合线索。没有组合结果时保留原生点按外部取消。 |
| 浅色、深色等级突破 | 从真实等级变化进入金蓝星轨与段位展示。确认和系统返回均关闭礼赞并回到当前答题页。 |
| 小视口、窗口高度变化、减少动画 | 内容按完整窗口动态限高并可滚动。减少动画时保留可读静态图形和操作。 |
| 生命周期及失败 | 打开、完成、取消、后台、过期回调和失败均由当前请求管理对应全屏背景。 |

## E0与E1/E2主路径的实际证据

- 工具恢复：HDC与DevEco已启动。首次安装因新手机不在旧profile中失败；通过官方Studio自动生成签名后，`scripts/hm.sh run`调试构建、签名、安装、启动成功。未修改CLI或签名材料，未登记线上应用。
- A阶段主路径当时安装的历史HAP SHA256：`27be3fe9964cb61de7a3884d21838dd6102a6637c97358b17d4911ac14a53773`。`artifacts/validation/gameplay-entry-20261104/runtime-02.json`五项真实窗口/沉浸/透明系统栏/字号/独立TLS检查通过；不继承旧手机的UI证据，也不将此包写为当前B包。
- ArkTS/Hvigor构建通过；新GameplayData 9/9、新GameplayViewModel 10/10（失败0、忽略0）；codelinter issues 0。报告分别在同目录`data-tests/local-test-summary.json`、`viewmodel-tests/local-test-summary.json`及`lint.json`。这些测试不代替设备验收。
- `host-entry.json`：严格校验证书的真实HTTPS 23项通过，包含未入场题目隐藏、成功入场、相同请求幂等重放、不同原体冲突、时间/等级限制及他人场次404。全程一次性玩家与独立DB，没有生产写入。
- `device-entry-main.json`：新直板机11项通过。原始UiTest pending树确认“正在进入…”及`enabled=false`；真实服务端2条progress、1条start receipt、0条answer、0条XP账目；返回重进和同步只有GET；退出清空登录表单及私密题页。
- 两张private原始截图已由Root查看：当前题与返回恢复画面一致；题干、权威0/2进度、字号换行、顶栏和底部系统区域可读，未出现独立实心系统栏占位。该A阶段视觉确认仅涵盖入场后的只读题页，答题表单/键盘/完成态证据见后续B阶段。
- 固定预览DB、CA及登录资料保留。临时环境首次发现创建用例会覆盖磁盘TLS回执，在实际答题或入场前停止并清理该临时实例；修复后重新启动独立环境并重新构建安装。`environment-rebuild-1-cleanup.json`、`environment-02/startup.json`记录实际清理和新环境启动，不算业务验收。

上述是入场包的验收范围；其余状态按小点继续追加实际结果，不能把只读题页或测试断言数解释为完整业务已迁移。

## E3/E4/E5逐状态清单

E1/E2已关闭后开始E3。以下按实际证据更新，仅计对应小点，不以已实现替代直板机验证。

| 小点 | 直板机状态与真实隔离后端证据 | 状态 |
| --- | --- | --- |
| E3文本 | 空白本地提示且零POST；键盘下答案/主要动作可滚动到达；提交pending输入/再次提交禁用；错答HTTP200显示未通过且保留权威进度；正确答案由服务器结算 | text-02独立原生12项通过 |
| E3选择 | 未选提示零POST；单选提交原始key；错答后的wrongCount、cooldownUntil、locked按服务端显示；冷却/锁定不能本地绕过，服务端拒绝仍解释响应 | 本轮通过：manual-05正常选择；cooldown 11项含未选零POST、倒计时/禁用与期满恢复；lock 6项含GET重进保持锁定 |
| E3重试/隔离 | 503及已提交后断响应保留相同requestId、原答案、sessionLevelId与发起账号；不重复submission/XP；退出后旧响应不恢复页面或玩家事实 | 本轮通过：503/drop各9项，四项请求身份哈希一致；退出迟到8项确认同进程收包后丢弃 |
| E4进度/导航 | 服务端completedLevels/currentIndex用于事实；手动阅读题号与currentIndex分开；未解锁题不暴露题目；非autoNext停留已完成题并显示lastAnswer及下一题动作；autoNext依返回关卡配置推进 | 本轮通过：text-02/manual-05手动路径、独立autoNext 6项；未来题可见性见E2 |
| E4读取/返回 | 同步/返回重入只GET；读取失败不显示空模型默认事实；已完成题只读；恢复当前权威进度，不重放写操作 | manual-05验证完成同步/回访只GET与只读；读取失败证据限E2已验范围 |
| E5完成 | 最后一题答对同事务转completed；完整player直接替换，不能累加xpDelta；普通多题完成使用官方反馈，单题正常完成内联；回访不重复庆祝/提交 | 本轮普通完成范围通过：manual-05组合弹窗/100XP及GET回访，single-normal 7项内联完成；already_completed协议证据限Host检查 |
| E5首页 | 返回后历史/详情摘要按权威事实回源；护照玩家经验不累加xpDelta；仍不代表奖励领取、通知或全部历史业务已迁移 | manual-05验证历史2/2与权威完整玩家100XP；护照XP UI本轮未额外重验 |

### E1故障重试补验

新手机使用不同专用玩家完成以下真实HTTPS检查，没有重置前一个玩家的事实：

- `device-entry-503.json` 7项通过：转发前503时服务端零入场事实，错误页显式重试后2条progress、1条start receipt；两个POST的requestId、完整原体和账号身份哈希完全一致，raw Authorization未加Bearer。
- `device-entry-drop.json` 7项通过：真实后端已提交并返回200，代理销毁客户端响应；手机显示错误，重试同一原命令后startedAt不变、progress/receipt不增、answer及XP仍零。
- Root已查看503错误与恢复两张原始截图：真实错误与重试动作可见，错误时没有题目泄露，恢复后显示权威题干及0/2进度。
- `device-entry-read-retry.json` 5项通过：GET503时题干与正文进度消失，显式重试只有GET200，原入场receipt仍为1。Root已查看错误及恢复原图。
- `device-entry-late.json` 8项通过，绑定补探针包`11e7e4a3d49bbde2a4e7cb891c8da407dc9ef24297b93b5fea8b924fc737c062`与`runtime-03.json`五项。12秒响应延迟期间，实际约10.256秒内从头像侧栏退出，未先按返回；同一冷启动进程后续唯一接收日志确认完整200且`sessionCurrent=false`，紧邻账号检查在解码前丢弃。退出后无认证/路由/私密题页恢复、无新玩家请求。Root已查看空登录原图；自有日志进程与故障规则均已收尾。
- 探针改动的相关GameplayData 9/9与边界lint 0 issues分别在`boundary-data-tests`和`boundary-lint`，不重复旧业务UI验收。

本轮发现短内容题页的Scroll默认垂直居中，后续答题表单实施时改为显式顶对齐，并只补本页视觉验证；不重跑未变动的旧业务。

## E3协议层实际结果与原生分段验收

入场验证结束后，停止其确切自有backend并删除一次性DB，保留已核验的TLS gateway/CA与原代理端口，新启完全不同DB、玩家和control token，仅继承TLS receipt。`artifacts/validation/gameplay-answer-20261104/environment-01/startup.json`记录该启动事实，不算业务验收。固定人工预览DB未动。

新runner SHA `3d50d3769b146297435e6df559e2eb0fd169a18d344c8e761f325e18cd87cbdf`开放玩家答题代理；每个manual、auto-next、cooldown、lock、single场次使用自己新发布的session，未修改A旧场次。真实Host答题检查`artifacts/validation/gameplay-answer-20261104/host-answer.json` 60项通过，包括错答200、正确结算、原体重放与不同原体409、顺序/他人场次边界、真实冷却/永久锁定、最终完成及经验回源、取消后的历史收据回放。它只证明严格HTTPS协议与真实后端事实，不提供手机表单、键盘或官方完成弹层通过结论。

### 首次文本手机验收发现的问题（保留失败）

HAP `5cef8cecc94ad0fccdfdc5050f45dd6ef5cd94a9fd5ce86de1b3995250ae2d5e`已实际官方构建、签名、安装启动；`runtime-01.json`五项及最终lint零问题。GameplayAnswerData 10/10、GameplayAnswerViewModel 12/12、GameplayData 9/9、GameplayViewModel 10/10全部失败0/忽略0；随后仅给视觉autoNext timer补句柄身份检查，再跑相关AnswerVM 12/12并重新安装该包，未重新跑旧业务UI。

`device-answer-text.json`为 **incomplete**，只有已执行的6项检查：空/空白零POST、实际IME测得可用区内输入与提交可滚达、错答200且零进度/经验、正确提交pending原始输入及按钮禁用。随后等待正确完成UI超时。独立真实后端诊断确认当前玩家已active 1/2、2条submission/2条answer receipt、唯一50XP，入场仍一次；手机顶栏1/2及正确反馈已更新，但正文仍0/2且保留禁用的提交按钮，没有只读完成标记和下一题。Root已亲看IME与故障原图。这不能记为文本功能验收通过。

根因定位为本页私有`@Builder`按值接收领域快照/关卡，加上稳定ForEach身份捕获旧对象；后续状态虽在V2 ViewModel更新，构建函数里的字段仍是旧值。官方API26指南`arkts-builder`明确默认按值传递不支持参数状态刷新，并建议私有Builder直接通过this访问状态。本页将改为直接读取play的Trace路径，不给领域模型添加ArkUI依赖，不用重建整张输入卡绕开状态问题。修复后以新玩家重新完整跑文本小点，旧玩家已结算事实不重置。

### 文本小点修复后通过

页面修复为零数据参数的私有Builder，所有变化的快照/关卡/进度/lastAnswer从play的Trace路径读取；当前题ForEach仅持有稳定的关卡身份，导航和选项也读取当前状态。新HAP `8cd8d5ceb97018db8fcfc9a7f0bce2cdc7f905e1504986d29cc175f89f8e3ea3`通过官方构建、签名、安装启动及lint零问题，`runtime-02.json`真实五项通过。纯UI依赖修正未改业务结算逻辑，未重复运行既有41个业务用例或旧UI回归。

`device-answer-text-02.json` **passed / 12项**，使用另一名新建普通玩家，旧失败报告与原事实保留。空白/真实IME/错答/pending重新实测后，正确结果实际更新正文与顶栏1/2；题号标记已完成，服务端normalized lastAnswer只读，旧提交按钮消失，并显示手动下一题，仍停在第一题。真实后端唯一正确结算50XP，2次答案请求对应一次错答及一次正确，入场仍一次。退出后的登录输入及私密页面均清空，故障和remote raw收尾全true。

Root已逐SHA查看该次IME和1/2完成的两张原图：实际键盘可用App视口通过官方RESIZE测得456vp（缩减314vp，并未声称这是IME窗口高度），答案与提交可滚达；正确态的正文进度、题号、只读答案和下一题均已刷新，顶对齐修正有效。此时选择题/最终完成仍继续独立验收。

组合后续首次`device-answer-manual-complete.json`仅2项后incomplete，尚未新增选择答案。Root独立原始UiTest树和截图确认上一题按钮完整可见且enabled，rect高度210px恰与横向Scroll一致；通用seek要求在该容器上下各留8px，故误判不可达。仅修复后续测试驱动：题号左右继续按真实横向Scroll裁剪，上下按所属真实纵向玩法Scroll/App裁剪，不放大到全屏；应用包、基础文本驱动及旧报告未修改，同一场次保持原2次答案、1/2及50XP，使用新报告继续。

### 手动组合后续：失败保留与完整通过

manual各次报告独立保留，不覆盖旧报告或累加部分检查数：

| 报告 | 实际结果 | 停止原因 |
| --- | --- | --- |
| `device-answer-manual-complete.json` | incomplete / 2项 | 题号控件的测试驱动几何误判 |
| `device-answer-manual-complete-02.json` | incomplete / 6项 | 官方完成弹窗已出现，但确认文案是Text子节点，旧驱动只查Button.text而未找到 |
| `device-answer-manual-complete-03.json` | incomplete / 5项 | CLI按id提交漏点，未产生最后的正确答案POST，等待完成弹窗超时 |
| `device-answer-manual-complete-04.json` | incomplete / 0项 | setup阶段官方CLI layout超时，未进入本次选择答题 |
| `device-answer-manual-complete-05.json` | passed / 18项 | 完整独立运行，cleanup五项全true |

`manual03-submit-injection-probe.json`只记Root的独立诊断：fresh raw确认B已选且提交可用后，一次HDC测量中心点击使submission从3增至4、完成2/2与100XP，官方完成弹窗出现且测量标签确认有效。状态为`observed_diagnostic_only`，不把这次补充诊断拼接成manual-03通过。之后仅修测试驱动：写动作先核原始可见/启用控件及实际App视口，再单次HDC中心点击，只有真实答案ledger恰增1才继续检查反馈；没有补点或自动重试。

manual-05使用新的专用manual case，其Host文本前置记录在`manual-04-fixture-preparation.json`：一次入场、两次文本答案、1/2、50XP；状态明确为`prepared_not_native_acceptance`，旧case未重置、固定预览未动。这里的Host前置不算新增原生文本验收，原生文本依据仍是独立`device-answer-text-02.json`的12项。

manual-05本stage实际原生提交只有两次选择答案：A错答后保留选项、权威wrongCount变1且仍可作答，B正确后服务端同事务完成并显示官方组合完成弹窗。最终4条submission、4条answer receipt、2条XP账目与100XP包含先前Host文本两次，不能写成本stage原生提交4次。报告显式区分`priorTextAnswerRequests=2`和`nativeChoiceAnswerRequestsInThisStage=2`。

18项还确认上一道文本题的权威lastAnswer只读、手动下一题、完成同步与详情/玩法回访只GET、历史展示2/2、完成选择只读、无额外入场/答题/XP和重复庆祝，最后注销清空登录输入与私密玩法。报告仍绑定8cd…HAP及runtime-02；followup driver SHA为`9a698a1a09a18bccdcd65bf0700a2a1dd1d63baec768f7d258087a627270257e`，未修改产品源码或重跑无关旧UI。

### autoNext独立交互结果

`device-answer-auto-next.json` **passed / 6项**，同一8cd…HAP、runtime-02及9a…驱动，使用另一新case真实入场。唯一一次原生正确文本提交产生1条submission、1条receipt、1条XP账目与50XP；场次仍active 1/2，依服务端`autoNext=true`自动显示下一道选择题，手动下一题点击为0、下一道选择题未答，没有提前出现组合完成弹窗。cleanup五项全true，原图复核记于后述独立sidecar。

### 单题、处罚与答题恢复实际结果

以下报告均绑定同一8cd…B验收HAP和runtime-02，各使用独立专用case。检查数只表示该stage已完成的断言，不换算为整体业务完成度。

| 报告 | 实际结果 | 核实范围 |
| --- | --- | --- |
| `device-answer-single-normal.json` | passed / 7项 | 一次正确文本提交，单题completed、50XP、权威答案只读与内联完成；没有组合弹窗 |
| `device-answer-choice-cooldown.json` | passed / 11项 | 未选提示且零POST/事实不变；错选后服务端冷却、原始树确认倒计时及选项/提交禁用，触碰禁用提交零新增POST；真实期满后正确选择完成，合计两次答案与50XP，Host答案POST为0 |
| `device-answer-choice-lock.json` | passed / 6项 | 一次错选后权威wrongCount=1、永久locked，选项/提交禁用；返回再GET仍锁定，不增加入场/答案，XP为0 |
| `device-answer-503.json` | passed / 9项 | 转发前503无submission/receipt/XP；保留原始空格答案并显式重试，同一请求完成后仅一条submission/receipt及50XP |
| `device-answer-drop.json` | passed / 9项 | 后端已提交200后丢弃客户端响应；显式重试保持requestId、完整原体、账号及sessionLevelId四项哈希一致，完成时间不变且不重复submission/XP |
| `device-answer-late.json` | passed / 8项 | 实际12秒响应延迟，pending时直接从顶栏头像注销；同冷进程收到完整200且sessionCurrent=false，在解码前拒绝迟到账号代次 |

late报告进一步确认：从测量提交点击到注销为10278ms，早于12秒延迟结束；后续唯一同PID日志为`operation=answer received=200 sessionCurrent=false`。退出后没有私密内容、认证或导航恢复，新增player请求为0；该已注销case仍只有1条submission、1条receipt和50XP，没有重试。finally再次观测空登录，而非沿用收包前清理标记。

本轮九份passed报告的cleanup全部true，late另有`ownClientCaptureStopped=true`。这仅证明各用例注销、故障中和、临时raw及自有日志采集已收尾；一次性环境整体清理和固定preview恢复由Root另行记录，本节不将其标为通过。

### 原始视觉证据与驱动版本

Root已逐SHA查看14张本轮原图，`artifacts/validation/gameplay-answer-20261104/original-visual-review.json`状态为`reviewed`，逐项绑定原报告SHA、HAP与图片SHA，且`originalReportsUnmodified=true`。原报告保留采集时的`visualReview`字段，后续复核采用该独立sidecar，不回写旧报告。复核范围为正常字号直板机上的题目/输入与键盘、处罚、恢复、完成态可读性及状态语义；不是新增Web逐像素对照、全部主题或折叠适配验收。

manual-05、auto-next及single-normal报告保留当时followup driver `9a698a1a09a18bccdcd65bf0700a2a1dd1d63baec768f7d258087a627270257e`的绑定。增加选择未选零POST检查后的当前followup driver为`31d8aa7ab35450502c8a160ecfaea7b7c75292954a36dc6b9494afa43902ec13`，cooldown与lock报告绑定此版本；当前recovery driver及503/drop/late报告均绑定`cf4ac07e38960ca4a77acbc8a3be9a6f64422d1b7633743411dcd36b2d2826e5`。这些驱动变更没有改动产品源码。

## 可复现命令与构建证据

以下命令从项目根目录执行，使用固定Studio `26.0.0.851`、SDK `26.0.0.105 / API26`、Hvigor `6.26.8`及Studio内置Node `24.14.1`。`scripts/hm.sh`设置配套运行时；本轮第3次官方run已完成构建、签名、安装和启动，B验收HAP为`8cd8d5ceb97018db8fcfc9a7f0bce2cdc7f905e1504986d29cc175f89f8e3ea3`，玩法页源码SHA为`b79fddd9df14aa6480a353ba50ea0044da4fda46a02e673632c8a53bed0e5c75`。第3次官方lint成功，`ui-refresh-lint/lint.json`记录issues/errors/warnings均0，filesChecked为0；不把lint计数当作业务覆盖。

```sh
scripts/hm.sh run
STARWARD_VALIDATION_DIR=artifacts/validation/gameplay-answer-20261104/gameplayanswerdata scripts/hm.sh test GameplayAnswerData
STARWARD_VALIDATION_DIR=artifacts/validation/gameplay-answer-20261104/gameplayanswerviewmodel scripts/hm.sh test GameplayAnswerViewModel
STARWARD_VALIDATION_DIR=artifacts/validation/gameplay-answer-20261104/gameplaydata scripts/hm.sh test GameplayData
STARWARD_VALIDATION_DIR=artifacts/validation/gameplay-answer-20261104/gameplayviewmodel scripts/hm.sh test GameplayViewModel
STARWARD_VALIDATION_DIR=artifacts/validation/gameplay-answer-20261104/answervm-timer scripts/hm.sh test GameplayAnswerViewModel
STARWARD_VALIDATION_DIR=artifacts/validation/gameplay-answer-20261104/ui-refresh-lint scripts/hm.sh lint
```

上列业务测试的实际summary分别为10/10、12/12、9/9、10/10，timer句柄修正后相关AnswerVM再次12/12；全部失败0、忽略0。报告位于相应目录的`local-test-summary.json`。后续纯UI依赖修正未改业务逻辑，未据此声称重新执行了这些用例。

真实Host检查与新包runtime的命令如下；Host helper会创建专用一次性case并执行真实答题，须由Root在同一授权隔离环境运行。再次执行须选择新的输出路径，不覆盖本轮报告；runtime也须在安装新包后重新捕获并冻结，不继承旧包窗口/TLS证据。

```sh
python3 -B scripts/gameplay-host-answer-check.py run \
  --expected-runner 3d50d3769b146297435e6df559e2eb0fd169a18d344c8e761f325e18cd87cbdf \
  --output artifacts/validation/gameplay-answer-20261104/host-answer.json
python3 -B scripts/capture-window-evidence.py \
  --output artifacts/validation/gameplay-answer-20261104/runtime-02.json \
  --font-scale 1 --require-tls
```

`host-answer.json`实际60项通过；`runtime-02.json`实际五项passed并绑定上述8cd…HAP，包括真实窗口、沉浸布局、透明系统栏、字号1及三项独立TLS情形。这些结论与UI验收分别记录。

下列保留独立原生text-02与早期manual-02的历史参数；后者是incomplete / 6项，不能作为当前manual通过命令。这里只列ref路径，不包含账号、密码或会话；这些case已有结算，不能照抄重跑文本。复验须使用新的专用ref及新报告名，手动后续须匹配其前置事实，不能重置已结算事实或覆盖旧报告。

```sh
STARWARD_TEXT_CASE_REF=artifacts/private/gameplay-20261104/phone-answer-manual-02-case-ref.json
python3 -B scripts/device-gameplay-answer.py run --stage text \
  --runtime artifacts/validation/gameplay-answer-20261104/runtime-02.json \
  --case-ref "$STARWARD_TEXT_CASE_REF" \
  --output artifacts/validation/gameplay-answer-20261104/device-answer-text-02.json \
  --expected-hap 8cd8d5ceb97018db8fcfc9a7f0bce2cdc7f905e1504986d29cc175f89f8e3ea3
# 历史manual-02尝试：incomplete / 6项，保留原报告。
python3 -B scripts/device-gameplay-answer-followups.py run --stage manual-complete \
  --runtime artifacts/validation/gameplay-answer-20261104/runtime-02.json \
  --case-ref "$STARWARD_TEXT_CASE_REF" \
  --output artifacts/validation/gameplay-answer-20261104/device-answer-manual-complete-02.json \
  --expected-hap 8cd8d5ceb97018db8fcfc9a7f0bce2cdc7f905e1504986d29cc175f89f8e3ea3
```

以下为manual-05实际通过的参数，使用Host已准备文本前置的另一新case；不复用text-02的case，不将Host准备冒充新原生文本验收。该报告及ref现也已有结算，后续完整复验仍须另建case并换新报告路径。

```sh
python3 -B scripts/device-gameplay-answer-followups.py run --stage manual-complete \
  --runtime artifacts/validation/gameplay-answer-20261104/runtime-02.json \
  --case-ref artifacts/private/gameplay-20261104/phone-answer-manual-04-case-ref.json \
  --output artifacts/validation/gameplay-answer-20261104/device-answer-manual-complete-05.json \
  --expected-hap 8cd8d5ceb97018db8fcfc9a7f0bce2cdc7f905e1504986d29cc175f89f8e3ea3
```

已核实的原生证据分别为text-02 12项、manual-05 18项、auto-next 6项、single-normal 7项、choice-cooldown 11项、choice-lock 6项、503/drop各9项及late 8项。manual-01至04的incomplete和Root诊断继续独立保留；不将这些计数合并成整体业务完成度。

其余stage的本轮已结算ref如下，仅记录路径来源，目录均为`artifacts/private/gameplay-20261104/`：

| stage | 本轮历史ref文件 |
| --- | --- |
| auto-next | `phone-answer-auto-case-ref.json` |
| single-normal | `phone-answer-single-case-ref.json` |
| choice-cooldown | `phone-answer-cooldown-case-ref.json` |
| choice-lock | `phone-answer-lock-case-ref.json` |

以下为fresh复验命令。followups的`--case-ref`为必填，fixture名称由脚本校验；Root须分别提供全新的对应fixture ref文件路径。变量仅存路径，不能放账号或口令。下列使用新的报告后缀；已结算的本轮ref不能再跑，重新验证应另建case，不重置旧事实，也不覆盖旧报告。新安装包须重新捕获匹配runtime并替换HAP参数。

```sh
STARWARD_B_REPORTS=artifacts/validation/gameplay-answer-20261104
STARWARD_B_RUNTIME="$STARWARD_B_REPORTS/runtime-02.json"
STARWARD_B_HAP=8cd8d5ceb97018db8fcfc9a7f0bce2cdc7f905e1504986d29cc175f89f8e3ea3
python3 -B scripts/device-gameplay-answer-followups.py run --stage auto-next \
  --case-ref "${STARWARD_AUTO_NEXT_CASE_REF:?Root须提供全新auto-next ref路径}" \
  --runtime "$STARWARD_B_RUNTIME" --output "$STARWARD_B_REPORTS/device-answer-auto-next-recheck.json" --expected-hap "$STARWARD_B_HAP"
python3 -B scripts/device-gameplay-answer-followups.py run --stage single-normal \
  --case-ref "${STARWARD_SINGLE_NORMAL_CASE_REF:?Root须提供全新single-normal ref路径}" \
  --runtime "$STARWARD_B_RUNTIME" --output "$STARWARD_B_REPORTS/device-answer-single-normal-recheck.json" --expected-hap "$STARWARD_B_HAP"
python3 -B scripts/device-gameplay-answer-followups.py run --stage choice-cooldown \
  --case-ref "${STARWARD_COOLDOWN_CASE_REF:?Root须提供全新choice-cooldown ref路径}" \
  --runtime "$STARWARD_B_RUNTIME" --output "$STARWARD_B_REPORTS/device-answer-choice-cooldown-recheck.json" --expected-hap "$STARWARD_B_HAP"
python3 -B scripts/device-gameplay-answer-followups.py run --stage choice-lock \
  --case-ref "${STARWARD_LOCK_CASE_REF:?Root须提供全新choice-lock ref路径}" \
  --runtime "$STARWARD_B_RUNTIME" --output "$STARWARD_B_REPORTS/device-answer-choice-lock-recheck.json" --expected-hap "$STARWARD_B_HAP"
python3 -B scripts/device-gameplay-answer-recovery.py run --stage 503 \
  --case-ref "${STARWARD_FAULT_CASE_REF:?Root须提供全新manual ref路径}" \
  --runtime "$STARWARD_B_RUNTIME" --output "$STARWARD_B_REPORTS/device-answer-503-recheck.json" --expected-hap "$STARWARD_B_HAP"
python3 -B scripts/device-gameplay-answer-recovery.py run --stage drop \
  --case-ref "${STARWARD_DROP_CASE_REF:?Root须提供另一全新manual ref路径}" \
  --runtime "$STARWARD_B_RUNTIME" --output "$STARWARD_B_REPORTS/device-answer-drop-recheck.json" --expected-hap "$STARWARD_B_HAP"
python3 -B scripts/device-gameplay-answer-recovery.py run --stage late \
  --case-ref "${STARWARD_LATE_CASE_REF:?Root须提供另一全新manual ref路径}" \
  --runtime "$STARWARD_B_RUNTIME" --output "$STARWARD_B_REPORTS/device-answer-late-recheck.json" --expected-hap "$STARWARD_B_HAP"
```

recovery脚本的本轮默认ref名分别为`phone-answer-fault-case-ref.json`、`phone-answer-drop-case-ref.json`及`phone-answer-late-case-ref.json`，均位于`artifacts/private/gameplay-20261104/`；它们已经结算，仅保留作本轮来源，不能用于上述fresh复验。整个本轮通过范围限普通文本/选择、惩罚、重试及正常完成主链；护照XP UI未额外重验，终章、媒体、出口、奖励及跨设备专项仍按原计划另行推进。

## 环境收尾与固定预览交付

本轮一次性B环境已关闭，持久预览另行恢复，未重置固定账号、口令或原数据库。各UI报告中的用例cleanup与下面的服务整体清理分别记录。

- `disposable-environment-cleanup.json`保留incomplete / 2项：已核精确UID、argv、cwd、birth、独占监听、证书、全部Docker挂载/镜像/端口，调用标准TLS stop后，HDC返回`[Empty]`；驱动把该空映射标识当成一条残留而暂停，尚未停止backend。
- 独立`disposable-environment-cleanup-complete.json` passed / 6项重新核验无自有TLS进程、证书、打包CA和USB映射；重新核当前backend进程及全部容器归属后调用标准stop，确认进程、proxy/control监听、确切容器、一次性DB和运行凭据state均移除。Docker成功枚举后确认exact ID缺席，未把daemon错误当成删除成功。原preview DB树、manifest、CA和login字节在此前后保持一致，没有宽泛kill或目录删除。
- 旧公开preview Host报告已逐字节归档到`preview-restore/previous-host-readiness.json`，SHA `87b37b96a5f15571577b21c6d4edcd33cd26acd9f3161a205233c6bf6d7b517c`。`profile/preview-environment.json`现为本次启动的新Host回执；历史验证按原SHA及归档识别，不借新文件反证旧版本。
- 持久preview仅增加精确玩家POST `/assignments/[a-z0-9]{15}/start|answers`代理白名单；44项纯离线路径断言和独立静态审查通过。未开放finish/admin/fault/reset，未改prepare、种子、数据或口令。既有四个预览场次中“星辰探险”为一道普通文本题，隔离示例答案为“星辰大海”；没有选择或组合预览场次，不能声称这些预览数据已具备。
- 已验B包8cd…在换环境前保存在ignored private目录，`preview-restore/accepted-b-package.json`记录原HAP及ABC来源。当前实际交付的preview HAP为`b4d5f7081bb5e26e5a44bcc15feec1319078a09d7819be13d6e6b65d8033a730`，通过官方`hm.sh run`构建、签名、安装启动；`preview-restore/package.json`确认其`modules.abc`与已验B包完全一致（SHA `51da5773fdfe26e36bb64d524d0db3933a30ea2a755addf59d15bc5aacb407fe`），只切换了环境配置和CA。
- `artifacts/validation/profile/gameplay-restore-20261104/runtime.json`真实五项passed，绑定新b4d5…包。`preview-login-list-smoke.json`独立6项passed：冷启动空登录、同一固定玩家严格HTTPS身份/列表、无强改密直接进入、四个真实预览场次可达，最终留在已登录首页。只认证/读取/滚动，不提交预览答案、不复跑旧资料链、不宣称观测了业务写台账；同源码的玩法交互验收仍归属于前述B包和一次性玩家。
- Root已查看这张固定preview首页原图，独立绑定见`preview-restore/original-visual-review.json`；原生自动操作已停止。`temporary-screen-timeout-restored.json`记录官方`hdc shell power-shell timeout -r`实际成功，移除本轮300000ms临时覆盖，原准备报告的restoreRequired由该后续回执关闭。

恢复步骤实际使用以下命令，前提是本轮一次性环境已经精确清理且18443无外来映射。`start`复用原DB及私有登录文件，不执行`prepare`或`reset-login`；凭据仍只在App内存，未新增重启恢复登录能力。

```sh
node scripts/preview-environment.mjs start
node scripts/preview-environment.mjs status
node scripts/preview-environment.mjs configure
scripts/hm.sh run
python3 scripts/capture-window-evidence.py \
  --output artifacts/validation/profile/gameplay-restore-20261104/runtime.json --font-scale 1 --require-tls
python3 scripts/device-gameplay-preview-smoke.py run \
  --runtime-report artifacts/validation/profile/gameplay-restore-20261104/runtime.json \
  --output artifacts/validation/gameplay-answer-20261104/preview-login-list-smoke.json \
  --expected-hap b4d5f7081bb5e26e5a44bcc15feec1319078a09d7819be13d6e6b65d8033a730
hdc shell power-shell timeout -r
```

上述runtime和smoke路径现已冻结；以后重新安装须选择新路径和匹配的新HAP。公开文件检查分别见`public-scan-before-cleanup.json`及`public-scan-final.json`，不输出设备标识、口令或token。Web/后端工作树始终作为只读输入，未执行生产写操作。

## 非末题答对后的自动视频（2026-11-12）

逐状态结果见 [C01i](feature-acceptance-matrix.md#c01i-答对后自动播放视频线索)。复验用专用隔离账号、真实 PocketBase、带时间戳的合成 MP4 及专用 CA。为新一轮运行指定新报告目录及一次性账号，复用已结算账号会跳过首答演出。

```sh
starward_private=artifacts/private/gameplay-auto-video-20261112
starward_reports=artifacts/validation/ui-gameplay-auto-video-20261112
scripts/hm.sh build
STARWARD_VALIDATION_DIR="$starward_reports/GameplayClues" scripts/hm.sh test GameplayClues
STARWARD_VALIDATION_DIR="$starward_reports/GameplayAnswerViewModel" scripts/hm.sh test GameplayAnswerViewModel
STARWARD_VALIDATION_DIR="$starward_reports/lint-01" scripts/hm.sh lint
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-01.json"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
python3 "$starward_private/device-auto-video.py" --runtime "$starward_reports/runtime-01.json" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --usage natural --theme light --output "$starward_reports/native-natural-01.json"
```

`early` 使用日间模式，`failure` 使用夜间模式，分别指定独立报告。三组依次使用同一部手机，每组使用独立账号并核对答题台账、只读 SQLite 与媒体 GET。主机及冻结 Web 报告、应用签名、实际视口和真机报告分别记录。

## 非末题自动文字与图集演出（2026-11-12）

验收表见 [C01j](feature-acceptance-matrix.md#c01j-答对后的文字与图片线索演出)。私有目录 `artifacts/private/gameplay-auto-clues-20261112/` 提供真实隔离 PocketBase、固定 PNG/MP4、专用 CA 及三个真机账号。使用新的一次性账号和报告名复验。

```sh
starward_private=artifacts/private/gameplay-auto-clues-20261112
starward_reports=artifacts/validation/ui-gameplay-auto-clues-20261112
scripts/hm.sh build
STARWARD_VALIDATION_DIR="$starward_reports/GameplayClues" scripts/hm.sh test GameplayClues
STARWARD_VALIDATION_DIR="$starward_reports/GameplayAnswerViewModel" scripts/hm.sh test GameplayAnswerViewModel
STARWARD_VALIDATION_DIR="$starward_reports/QuestionImageLoaderTests" scripts/hm.sh test QuestionImageLoaderTests
STARWARD_VALIDATION_DIR="$starward_reports/lint-01" scripts/hm.sh lint
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-01.json"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
python3 "$starward_private/device-auto-clues-02.py" --runtime "$starward_reports/runtime-01.json" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --usage natural --theme light --output "$starward_reports/native-natural-02.json"
```

`early` 及 `interrupt` 分别指定独立真机报告。媒体请求台账与 SQLite 结算各自复核。冻结 Web 回放取独立账号的同场次响应与同一组媒体原文件，保持业务接口由测试拦截。

## 普通多题末题演出

逐状态结果见 [C01k](feature-acceptance-matrix.md#c01k-末题普通线索完成提示与组合线索)。本轮真机账号在真实隔离 HTTPS 后端各完成首题，再从当前第二题提交唯一的末题答题请求。复验使用新的预结算账号及报告名。

```sh
starward_private=artifacts/private/gameplay-final-clues-20261112
starward_reports=artifacts/validation/ui-gameplay-final-clues-20261112
scripts/hm.sh build
STARWARD_VALIDATION_DIR="$starward_reports/GameplayClues" scripts/hm.sh test GameplayClues
STARWARD_VALIDATION_DIR="$starward_reports/GameplayAnswerViewModel" scripts/hm.sh test GameplayAnswerViewModel
STARWARD_VALIDATION_DIR="$starward_reports/lint-01" scripts/hm.sh lint
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-01.json"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
python3 "$starward_private/device-final-clues.py" --runtime "$starward_reports/runtime-01.json" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --usage normal --theme light --output "$starward_reports/native-normal-01.json"
```

提前关闭分支使用 `--usage early --theme dark` 与独立报告。驱动逐步核对浮层关闭、请求台账、SQLite 和已完成场次回访。冻结 Web 使用同场次结算响应和相同媒体原文件，浏览器请求由回放接管。

## 题卡、浮标和完成提示的动态验收

见 [C01l](feature-acceptance-matrix.md#c01l-题卡组合线索浮标与完成弹窗动效)。连续采样使用系统截屏、实测控件边界和原始 PNG。界面保持相同状态，采样期间没有触摸或布局轮询。

```sh
starward_private=artifacts/private/gameplay-motion-20261112
starward_reports=artifacts/validation/ui-gameplay-motion-20261112
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-02.json"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
python3 "$starward_private/device-motion.py" --runtime "$starward_reports/runtime-02.json" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --usage normal --theme light --output "$starward_reports/native-motion-01.json"
```

扫光补拍从已完成场次读取同题，核对入场、答题、经验和授权台账。以下命令使用修正后的签名包与原隔离环境，保留首轮报告。

```sh
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-03.json"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
python3 "$starward_private/device-motion-card-readonly.py" --runtime "$starward_reports/runtime-03.json" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --prior-report "$starward_reports/native-motion-01.json" --output "$starward_reports/native-card-motion-02.json"
```

## 答题与线索动效逐项复核（2026-11-13）

见 [C01m](feature-acceptance-matrix.md#c01m-已迁移答题与线索动效复查2026-11-13)。两类隔离场次分开准备。普通多题场次验证答题、重连和选题，末题线索场次通过严格 HTTPS 验证文字、视频、图集、完成提示和组合线索的实际顺序。归档间距修正用该已结算场次只读补拍。原图及输入快照保存在私有目录，公开报告只记录哈希、控件坐标、状态和非私密对账结果。

```sh
starward_private=artifacts/private/gameplay-motion-audit-20261113
starward_reports=artifacts/validation/ui-gameplay-motion-audit-20261113
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-06.json"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
python3 "$starward_private/device-archive-motion-readonly.py" --runtime "$starward_reports/runtime-06.json" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --prior-report "$starward_reports/native-clue-motion-01.json" --output "$starward_reports/native-archive-motion-02.json"
python3 "$starward_private/device-answer-navigation-readonly.py" --runtime "$starward_reports/runtime-06.json" \
  --device-ref "$starward_private/device-ref.json" --case-ref "$starward_private/answer-actor-created.json" \
  --expected-hap "$starward_hap_sha" --output "$starward_reports/native-navigation-motion-01.json"
python3 "$starward_private/device-recovery-motion.py" --runtime "$starward_reports/runtime-06.json" \
  --device-ref "$starward_private/device-ref.json" --case-ref "$starward_private/recovery-actor-created.json" \
  --expected-hap "$starward_hap_sha" --output "$starward_reports/native-recovery-motion-01.json"
STARWARD_VALIDATION_DIR="$starward_reports/GameplayClues-final" scripts/hm.sh test GameplayClues
STARWARD_VALIDATION_DIR="$starward_reports/GameplayAnswerViewModel-final" scripts/hm.sh test GameplayAnswerViewModel
STARWARD_VALIDATION_DIR="$starward_reports/lint-final" scripts/hm.sh lint
```

## 首次多题答题引导（2026-11-13）

见 [Q01a](feature-acceptance-matrix.md#q01a-首次多题答题引导)。验收使用独立玩家、长填空及选择题场次、可回放的真实隔离 HTTPS 快照。Web 使用冻结提交 `4b7d1a0`、相同题面和约 388 的内容视口宽度。原图、带鉴权的快照与设备工具日志存于私有目录。公开报告只记录脱敏控件位置、原图哈希和台账差值。

```sh
starward_private=artifacts/private/gameplay-answer-guide-20261113
starward_reports=artifacts/validation/ui-gameplay-answer-guide-20261113
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-02.json"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
python3 "$starward_private/device-answer-guide-final.py" --stage final --dark-choice \
  --runtime "$starward_reports/runtime-02.json" --device-ref "$starward_private/device-ref.json" \
  --expected-hap "$starward_hap_sha" --output "$starward_reports/native-answer-guide-final-01.json"
STARWARD_VALIDATION_DIR="$starward_reports/GameplayAnswerViewModel" scripts/hm.sh test GameplayAnswerViewModel
STARWARD_VALIDATION_DIR="$starward_reports/GameplayRefreshViewModel" scripts/hm.sh test GameplayRefreshViewModel
STARWARD_VALIDATION_DIR="$starward_reports/GameplayBgm" scripts/hm.sh test GameplayBgm
STARWARD_VALIDATION_DIR="$starward_reports/lint-final" scripts/hm.sh lint
```

复现需要重新准备未消费引导的隔离玩家和对应的严格 HTTPS、设备及 HAP 绑定，并使用新的报告路径。

定位使用 ArkUI `Scroller.scrollTo` 和窗口坐标。表单高亮使用不占布局的原生外描边。已对照固定 API 26 声明。[ArkUI Scroll](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-container-scroll/) · [ArkUI 外描边设置](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-universal-attributes-outline/)

## 答题场次与逐题背景图

见 [T03a](feature-acceptance-matrix.md#t03a-答题场次与逐题背景图)。取冻结 Web `4b7d1a0` 的关卡覆盖规则和 388 × 771 CSS px 手机视口。隔离真实后端提供专用六题场次，前三种展示状态及故障、慢图均用同一份 DTO。合成 PNG 在独立测试 HTTPS 路径回放，原图、输入 DTO 和设备日志留在私有目录。

```sh
starward_private=artifacts/private/gameplay-background-20261113
starward_reports=artifacts/validation/ui-gameplay-background-20261113
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-02.json"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
python3 "$starward_private/device-background-final.py" --runtime "$starward_reports/runtime-02.json" \
  --case-ref "$starward_private/fixture-background-01.json" --device-ref "$starward_private/device-ref.json" \
  --expected-hap "$starward_hap_sha" --output "$starward_reports/native-background-final-01.json"
python3 "$starward_private/device-background-supplement.py" --runtime "$starward_reports/runtime-02.json" \
  --case-ref "$starward_private/fixture-background-01.json" --device-ref "$starward_private/device-ref.json" \
  --expected-hap "$starward_hap_sha" --output "$starward_reports/native-background-supplement-01.json"
for suite in GameplayBackground QuestionImageLoaderTests QuestionImageCacheTests GameplayRefreshViewModel; do
  STARWARD_VALIDATION_DIR="$starward_reports/$suite" scripts/hm.sh test "$suite"
done
STARWARD_VALIDATION_DIR="$starward_reports/lint" scripts/hm.sh lint
```

背景用 ArkUI `ImageFit.Cover`、原生颜色渐变和单独的渲染组。测试前先核对固定 API 26 声明。[ArkUI Image](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-basic-components-image) · [ArkUI 颜色渐变](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-universal-attributes-gradient-color)

复现需重新创建隔离场次、媒体网关、HTTPS 与设备绑定，并使用新的报告路径。主轮未能把回页顶触发的额外媒体请求与静默轮询分开，补验先等待一次真实无操作轮询，再单独执行下拉动作。

## 答题页默认氛围

见 [T03b](feature-acceptance-matrix.md#t03b-答题页默认氛围)。视觉基线使用冻结 Web `4b7d1a0`、388 × 771 CSS px 和同一隔离六题场次。原生装饰层通过 ArkUI 形状、径向及扫掠渐变、透明度混合和属性动画绘制。独立离屏合成范围只包含装饰层。逐题背景图和答题前景仍由各自原有组件持有。[ArkUI 属性动画](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-animatorproperty) · [关键帧动画](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-keyframeanimateto) · [ArkUI 图像效果](https://developer.huawei.com/consumer/en/doc/harmonyos-references/ts-universal-attributes-image-effect/)

```sh
starward_private=artifacts/private/gameplay-atmosphere-20261113
starward_reports=artifacts/validation/ui-gameplay-atmosphere-20261113
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-02.json"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
python3 "$starward_private/device-atmosphere-visual.py" --runtime "$starward_reports/runtime-02.json" \
  --case-ref "$starward_private/fixture-atmosphere-01.json" --device-ref "$starward_private/device-ref.json" \
  --expected-hap "$starward_hap_sha" --output "$starward_reports/native-atmosphere-final-01.json"
for suite in GameplayRefreshViewModel GameplayBackground GameplayAnswerViewModel; do
  STARWARD_VALIDATION_DIR="$starward_reports/$suite" scripts/hm.sh test "$suite"
done
STARWARD_VALIDATION_DIR="$starward_reports/lint" scripts/hm.sh lint
```

手机使用官方工具分时截取原图，并以固定控件几何及避开文字的装饰区域量测像素差异。时间戳只说明样本间隔，不用于推断帧率或动画精确时长。复现需重新创建隔离场次和 HTTPS、媒体网关与设备绑定，使用新的报告路径。

最终正常版 SHA256 为 `ec6240b711baff5fbfd5f5af2517892da571fb917bd7d3270f58e32f502077fe`。官方签名安装、窗口和 TLS 5 项通过，31 项相关单测通过。直板机测试使用隔离账户，核对四组日夜有图／无图分时原图、切题、滚动、键盘草稿、前后台与退出，6 项通过。测试期间捕获 74 次已授权 API GET 和 3 次无凭据媒体读取，SQLite 核对无新增入场、答题、经验写入。[直板报告](../artifacts/validation/ui-gameplay-atmosphere-20261113/native-atmosphere-final-01.json) · [同数据日夜原图对照](../artifacts/validation/ui-gameplay-atmosphere-20261113/visual-review-final-01.json)

独立诊断包临时强制氛围组件的 `reducedMotion` 输入为 `true`。编译后即还原正式系统偏好绑定，复核源码与正常包摘要。其他组件仍读取真实系统设置，诊断只覆盖氛围。复现时用隔离签名包和单独报告路径，先核对签名包 SHA256，再运行诊断脚本。

```sh
python3 "$starward_private/device-atmosphere-static.py" \
  --runtime "$starward_reports/runtime-static-01.json" --normal-runtime "$starward_reports/runtime-02.json" \
  --diagnostic-diff "$starward_private/static-atmosphere-only.patch" \
  --case-ref "$starward_private/fixture-atmosphere-01.json" --device-ref "$starward_private/device-ref.json" \
  --expected-hap "$(shasum -a 256 "$starward_private/static-signed.hap" | awk '{print $1}')" \
  --output "$starward_reports/native-atmosphere-static-01.json"
```

[诊断包窗口与 TLS](../artifacts/validation/ui-gameplay-atmosphere-20261113/runtime-static-01.json) 5 项通过。[静态分支真机报告](../artifacts/validation/ui-gameplay-atmosphere-20261113/native-atmosphere-static-01.json) 通过，场景报告 0 个微粒并在退出时停止，三个取样区域两帧间最大单通道变化为 1。[夜间静态原图对照](../artifacts/validation/ui-gameplay-atmosphere-20261113/visual-review-static-01.json) 核对三组原图。本轮未取得手机系统「减少动画」开启的证据。

正常隔离 HAP 经官方 DevEco CLI `run --skip-build` 装回，前后校验 SHA256。[直板下拉刷新](../artifacts/validation/ui-gameplay-atmosphere-20261113/native-atmosphere-refresh-01.json) 用 `device-atmosphere-refresh.py` 和正常 `runtime-02.json` 验证一次下拉。收到授权 200 时距手势开始 1.752 秒，距上次自然轮询读取 1.810 秒，早于 5 秒自然间隔。当前题和场景实例都保持，隔离库无新增玩法写入。

恢复固定预览后，真机停在原账号首页。[预览包运行时](../artifacts/validation/ui-gameplay-atmosphere-20261113/preview-restored-runtime-01.json) 5 项通过，[预览登录与只读回归](../artifacts/validation/ui-gameplay-atmosphere-20261113/fixed-preview-restored-01.json) 7 项通过，预览包和正常验收包的 [ArkTS 字节码一致](../artifacts/validation/ui-gameplay-atmosphere-20261113/preview-package-equivalence-01.json)。[专用环境清理回执](../artifacts/validation/ui-gameplay-atmosphere-20261113/disposable-cleanup-01.json) 确认固定预览身份保留、专用环境关闭及验收期间零新增入场与答题。

## 首次入场后的普通线索演出

见 [C01o](feature-acceptance-matrix.md#c01o-首次入场后的普通线索演出)。冻结 Web `4b7d1a0` 通过入场回执开启普通线索队列。正常版复用 ArkUI 的文字阅读、图片查看和视频播放。首次题卡出现时，队列等布局就绪再开窗。首答引导在队列清空后显示，避免与开场浮层重叠。已完成题卡的线索档案仍按原规则显示。

```sh
starward_private=artifacts/private/gameplay-entry-clues-20261113
starward_reports=artifacts/validation/ui-gameplay-entry-clues-20261113
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-02.json"
for suite in GameplayClues GameplayData GameplayViewModel GameplayAnswerViewModel GameplayRefreshViewModel Contract; do
  STARWARD_VALIDATION_DIR="$starward_reports/$suite" scripts/hm.sh test "$suite"
done
STARWARD_VALIDATION_DIR="$starward_reports/lint" scripts/hm.sh lint
```

六个 Hypium 套件各通过 14、10、12、20、8、13 项，共 77 项，失败和忽略均为 0。初版官方签名包仅完成窗口与 TLS。定版进一步确认原生提交按钮和输入状态跟随队列变化，由 [定版运行时](../artifacts/validation/ui-gameplay-entry-clues-20261113/runtime-02.json) 绑定签名 SHA256 `22e5e5a9e975fa0ea63f047d71b04e9d8275acdb4ed91e7c94bfdee21fd20a16`。

准备新的隔离后端、两组尚未开始的验收账号、专用媒体及设备绑定后，使用官方工具驱动。丢响应由隔离 TLS 网关在确认后端成功提交后丢弃本次响应，客户端收到传输失败。测试比较请求体和请求 ID 摘要，服务端 SQLite 只读对账。回访验证只看真实授权 GET 与现有题卡，无提交动作。

```sh
export PATH="/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains:$PATH"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
python3 "$starward_private/device-entry-clues.py" --runtime "$starward_reports/runtime-02.json" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --usage normal --theme light --output "$starward_reports/native-normal-02.json"
python3 "$starward_private/device-entry-clues.py" --runtime "$starward_reports/runtime-02.json" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --usage lost --theme dark --output "$starward_reports/native-lost-01.json"
```

[首轮采集](../artifacts/validation/ui-gameplay-entry-clues-20261113/native-normal-01.json) 保留 incomplete。采集器在登录前读取了旧夹具的账本字段，修正后使用同一未入场账号复验。

[正常入场](../artifacts/validation/ui-gameplay-entry-clues-20261113/native-normal-02.json) 7 项通过。实播第 5 秒画面后提前关闭 28 秒视频，尾声文字继续出现。手势刷新在开始后 1.761 秒收到授权 GET 200，距上次自然轮询 1.873 秒。退出回访及冷启动回访都无新增媒体读取。首次答题引导在最后一条线索关闭后出现，首题真实提交控件恢复为 enabled，验收未触发提交。

[夜间丢响应](../artifacts/validation/ui-gameplay-entry-clues-20261113/native-lost-01.json) 6 项业务及交互检查完成。重试前后同账号、同 requestId、同请求体，两次传输仅产生一条 SQLite 入场回执。自然播完视频仍继续尾声文字，回访静默。原报告保留 incomplete，原因是采集器以只读控制入口复位故障失败。[同账号收尾](../artifacts/validation/ui-gameplay-entry-clues-20261113/native-lost-cleanup-01.json) 独立完成全部清理，无再次入场或答题。日夜原图分别比较 [7 组日间状态](../artifacts/validation/ui-gameplay-entry-clues-20261113/visual-review-normal-01.json) 与 [7 组夜间状态](../artifacts/validation/ui-gameplay-entry-clues-20261113/visual-review-lost-01.json)。

恢复预览后，[真机运行时](../artifacts/validation/ui-gameplay-entry-clues-20261113/preview-restored-runtime-01.json) 5 项和 [固定预览登录与读取](../artifacts/validation/ui-gameplay-entry-clues-20261113/fixed-preview-restored-01.json) 7 项通过。[交付包字节码](../artifacts/validation/ui-gameplay-entry-clues-20261113/preview-package-equivalence-01.json) 与隔离验收包一致，[隔离清理回执](../artifacts/validation/ui-gameplay-entry-clues-20261113/disposable-cleanup-01.json) 核对全部专用资源与台账。原固定预览账号留在已登录首页，预览过程无答题与入场操作。

## 题面与选项视频

见 [C01p](feature-acceptance-matrix.md#c01p-题面视频) 和 [C01q](feature-acceptance-matrix.md#c01q-选项视频)。冻结 Web `4b7d1a0` 的题面视频优先于同内容块图集，正文和提示仍可读。选项播放入口与 Radio 分开并随答题可编辑状态变化。用户确认无封面文案移至播放标志下方。题面与选项使用共享图片缓存及 [ArkUI Video](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-media-components-video)。可用封面通过 SDK 支持的 PixelMap `previewUri` 提交，启用该封面时关闭首帧送显。定版使用 [ArkUI SymbolGlyph](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/ts-basic-components-symbolglyph) 的 `play_fill`，避免将播放标志渲染成彩色表情。

```sh
starward_private=artifacts/private/gameplay-question-video-20261113
starward_reports=artifacts/validation/ui-gameplay-question-video-20261113
scripts/hm.sh run
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output "$starward_reports/runtime-final-01.json"
for suite in GameplayData GameplayRefreshViewModel GameplayAnswerViewModel GameplayBgm QuestionImageLoaderTests QuestionImageCacheTests; do
  STARWARD_VALIDATION_DIR="$starward_reports/$suite" scripts/hm.sh test "$suite"
done
STARWARD_VALIDATION_DIR="$starward_reports/lint" scripts/hm.sh lint
```

六个 Hypium 套件各通过 10、8、20、3、4、4 项，共 49 项。失败和忽略均为 0。题面初包及定版签名 SHA256 分别为 `1688dadc3e0e0cb9ca27a01108466b0b0cbebf40e7dd3ae5bca49cd311b6dbc5` 和 `283a13d8b50d2a20cc185347c869ff20d1e1afba31b39841b5c19b2644d9d884`。原生采集器使用已授权、已开始的隔离账号，播放期间只读校验实际接口与 SQLite。受控故障只覆盖测试视频专用路径。

[题面初包验收](../artifacts/validation/ui-gameplay-question-video-20261113/native-body-normal-02.json) 验证两条视频的真实画面、单次 503 与显式重试、Close 与系统返回及各自的 BGM 暂停恢复。首个采集器记录因初始化调用错误保持 incomplete。[首包原图](../artifacts/validation/ui-gameplay-question-video-20261113/visual-review-body-initial-01.json) 记录播放图标与 Web 的差异，定版重新核对。

定版分三组真实账号执行。普通组只重采题面入口原图，然后验证两个选项视频。已完成组回到首题验证题面仍可播及选项禁用。锁定组验证两个选项入口真实禁用。复验先准备新的隔离后端、媒体、账号和该次设备绑定，报告写入新路径。

```sh
export PATH="/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains:$PATH"
starward_hap_sha=$(shasum -a 256 entry/build/default/outputs/default/entry-default-signed.hap | awk '{print $1}')
starward_runtime="$starward_reports/runtime-final-01.json"
python3 "$starward_private/device-question-video.py" --runtime "$starward_runtime" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --usage normal --scope options --theme light --output "$starward_reports/native-final-normal-01.json"
python3 "$starward_private/device-question-video.py" --runtime "$starward_runtime" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --usage completed --scope both --theme dark --output "$starward_reports/native-final-completed-01.json"
python3 "$starward_private/device-question-video.py" --runtime "$starward_runtime" \
  --device-ref "$starward_private/device-ref.json" --expected-hap "$starward_hap_sha" \
  --usage locked --scope options --theme dark --output "$starward_reports/native-final-locked-01.json"
```

[正常场次定版](../artifacts/validation/ui-gameplay-question-video-20261113/native-final-normal-01.json) 3 项通过，两个选项实际显示第 5 秒画面，无封面选项验证从 503 到单次 200 的显式媒体重试。真机原始控件树核对返回位置与选项 C 保留，BGM 日志核对同一 AVPlayer 暂停与恢复。[日间同数据对照](../artifacts/validation/ui-gameplay-question-video-20261113/visual-review-final-normal-01.json) 核对正常场次 8 对原图及独立错误原图。[Web 第 5 秒原图](../artifacts/validation/ui-gameplay-question-video-20261113/web-question-video-04.json) 由浏览器自然播放取得。

[已完成题](../artifacts/validation/ui-gameplay-question-video-20261113/native-final-completed-01.json) 3 项通过，题面视频仍可播放并返回原处，两处选项均保持禁用。[锁定题](../artifacts/validation/ui-gameplay-question-video-20261113/native-final-locked-01.json) 2 项通过，分别实点两个选项仍无视频请求。[夜间同数据对照](../artifacts/validation/ui-gameplay-question-video-20261113/visual-review-final-dark-01.json) 核对 6 对原图。提交中、冷却及播放时授权撤销没有在本切片独立注入真机。

[恢复预览后的实际窗口及 TLS](../artifacts/validation/ui-gameplay-question-video-20261113/preview-restored-runtime-01.json) 5 项通过，[固定预览只读登录](../artifacts/validation/ui-gameplay-question-video-20261113/fixed-preview-restored-01.json) 7 项通过。[预览包字节码](../artifacts/validation/ui-gameplay-question-video-20261113/preview-package-equivalence-01.json) 与定版隔离包一致。[隔离环境清理](../artifacts/validation/ui-gameplay-question-video-20261113/disposable-cleanup-01.json) 验证全部四个隔离账号零新增入场、答题和经验写入，专用资源已关闭。

## 三种信纸的版式与媒体（2026-11-16）

验收边界见 [N01b](feature-acceptance-matrix.md#n01b-三种信纸的版式与媒体)。同数据 Web 页面来自冻结 `4b7d1a0`。登录、分配、入场和末题结算使用真实隔离 PocketBase。手工预览和故障注入账户独立。真机用 API 26、普通字号、内容窗口约 388 × 771 vp。测试包以真实窗口和严格 TLS 正反例绑定。[定版运行时](../artifacts/validation/ui-gameplay-letter-media-20261116/runtime-02.json)

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/ui-gameplay-letter-media-20261116
scripts/hm.sh run
scripts/hm.sh test
scripts/hm.sh lint
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls \
  --output "$STARWARD_VALIDATION_DIR/runtime-02.json"
```

定版调试构建、签名、安装、启动各有官方 CLI 输出。Hypium 共 177 项通过，包含 4 项信件音频会话测试。codelinter 有 1 项场景图模糊实现的性能建议，错误和警告均为 0。私有 `artifacts/private/gameplay-letter-media-20261116/` 保留 `install-04.log`、`test-03.log`、签名 HAP 和真机驱动。该目录的 `letter-media-fixture.py`、`device-letter-media.py` 与 `compare-letter-visual.py` 分别用于独立夹具、直板机验收及原图几何复核。[Hypium](../artifacts/validation/ui-gameplay-letter-media-20261116/local-test-summary.json) · [codelinter](../artifacts/validation/ui-gameplay-letter-media-20261116/lint.json)

## 星海信笺的信纸回访（2026-11-16）

验收目标见 [M02a](feature-acceptance-matrix.md#m02a-星海信笺的信纸回访)。独立真实后端通过 `scripts/isolated-tls.mjs` 接直板机，定版用 `scripts/hm.sh run` 调试构建、签名、安装并启动。窗口实测约 388 × 771 vp、密度 3.25、字号 1 倍，严格 TLS 的信任链和主机名正反例通过。[定版运行时](../artifacts/validation/ui-gameplay-star-letters-20261116/runtime-02.json)

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/ui-gameplay-star-letters-20261116
scripts/hm.sh test
scripts/hm.sh lint
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls \
  --output "$STARWARD_VALIDATION_DIR/runtime-02.json"
```

Hypium 共 182 项通过，其中五项覆盖信笺筛选和去重、局部重试、授权撤销、换账号后迟到读取及空列表。codelinter 错误、警告为零，保留现有阅读器模糊的性能建议。真机驱动在私有 `artifacts/private/gameplay-star-letters-20261116/device-star-letters.py`，定版使用 `--run 02 --exercise-refresh --density 3.25 --hap-sha <定版签名包 SHA256>`。[Hypium](../artifacts/validation/ui-gameplay-star-letters-20261116/local-test-summary.json) · [codelinter](../artifacts/validation/ui-gameplay-star-letters-20261116/lint.json)

## 原生祝福演出与星海信笺（2026-11-16）

[N02](feature-acceptance-matrix.md#n02-原生祝福演出与星海信笺回访) 使用已授权快照的现成祝福。冻结 Web 使用相同 DTO 与 15 个原始音频文件重放，保留 388 × 771 原图及浏览器连续画面。真机宽 387.69 vp，内容高 771.08 vp，密度 3.25，字号 1 倍。系统栏与手势区仍由原生安全区承接。真机动效以官方截图序列与隔离版时序日志核对。[末题入口运行时](../artifacts/validation/ui-gameplay-bless-20261116/runtime-03.json) · [最终回访运行时](../artifacts/validation/ui-gameplay-bless-20261116/runtime-04.json)

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/ui-gameplay-bless-20261116/acceptance-tools
scripts/hm.sh run
scripts/hm.sh test
scripts/hm.sh lint
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls --output <新报告>
```

官方 CLI 分别完成调试构建、签名、安装及启动，最终包对应 `run-04.log`。Hypium 186 项通过，失败和忽略均为零。codelinter 无错误或警告，有一条现有阅读器的模糊性能建议。签名包、原图、冻结 Web 对照及采集器保留在本机 `artifacts/private/gameplay-bless-20261116/`。[Hypium](../artifacts/validation/ui-gameplay-bless-20261116/acceptance-tools/local-test-summary.json) · [codelinter](../artifacts/validation/ui-gameplay-bless-20261116/acceptance-tools/lint.json)

末题隔离轮从第二题提交成功后进入演出。台账仅新增一次答题收据、一次提交、一次完成进度与该题经验记录。回访定版修正了片尾对粒子字的遮盖和末行无障碍定位，使用同一已结算的隔离玩家。定版完整播放及再次打开后提前退出均有真机与 AVPlayer 证据，播放前后入场、答题、进度和经验台账一致。[隔离末题准备](../artifacts/validation/ui-gameplay-bless-20261116/host-native-r2-01.json)

真机驱动 `device-bless.py` 的 `--run 03` 用新隔离玩家验证末题进入。`--run 04 --from-completed-archive` 用定版包验证两次回访。第一次收集到的定版台账有三次授权 GET 200，驱动原先只预期两次。保留原始采集结果，以同一轮请求时间戳与原图重核为一次归档分类读取、首次打开和再次打开各一次。隔离 HTTP 台账无玩法写入，SQLite 回访前后逐项相同。[同轮定版复核](../artifacts/validation/ui-gameplay-bless-20261116/native-04-verified.json)

验收后关闭一次性服务，恢复原固定预览 CA、账户与数据库。固定预览包装有定版相同 ArkTS 字节码，独立 CA 的严格 HTTPS 验证及真机直登均通过，设备留在固定预览首页。[真机预览恢复](../artifacts/validation/ui-gameplay-bless-20261116/fixed-preview-home-01.json) · [包字节码核对](../artifacts/validation/ui-gameplay-bless-20261116/preview-package-equivalence-01.json)

## 题内信纸、祝福与跨题提醒（2026-11-16）

见 [C01r](feature-acceptance-matrix.md#c01r-题内信纸与祝福线索及待开启提醒)。使用已授权的现代信纸与祝福内容，在真实隔离 PocketBase 配置两题场次。直板机与冻结 Web 重放使用独立账号，重新采集时使用新隔离账号。首题完成放行两份剧情，第二题可保留未交草稿。宿主侧复用后端正式路由，两份剧情在解锁前返回 404，授予后返回 200。[隔离后端对照](../artifacts/validation/ui-gameplay-narrative-clues-20261116/host-01.json)

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/ui-gameplay-narrative-clues-20261116/tools
scripts/hm.sh run
scripts/hm.sh test
scripts/hm.sh lint
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls \
  --output artifacts/validation/ui-gameplay-narrative-clues-20261116/runtime-03.json
```

官方 CLI 完成调试构建、签名、安装和 Ability 启动。真机宽 387.69 vp，内容区高 771.08 vp，普通字号，隔离 CA、未知 CA 和错误主机名分别核验。Hypium 189 项通过，含三项新回归，覆盖题卡与跨题排序、剧情不自动播放、当前账号与授权及草稿。codelinter 错误和警告均为零，保留阅读器现有的模糊性能建议。原始日志、签名包和验收脚本保留在本机私有目录 `artifacts/private/gameplay-narrative-clues-20261116/`。[定版真机运行时](../artifacts/validation/ui-gameplay-narrative-clues-20261116/runtime-03.json) · [Hypium](../artifacts/validation/ui-gameplay-narrative-clues-20261116/tools/local-test-summary.json) · [codelinter](../artifacts/validation/ui-gameplay-narrative-clues-20261116/tools/lint.json)

私有 `device-final.py` 对应夜间真机定版。首题从未答状态实际提交一次，出现两张可手动打开的线索卡。对信纸用测试代理单次注入 503，点重试后获得 200。返回首题后卡片上缘保持原坐标。切到第二题，从提醒打开祝福，返回后输入框坐标和草稿一致。原题可以再次打开祝福，退出再进入后待开启状态保持已读。收集器初版漏计了宿主为这一账号预先执行的入场请求，保留原报告，并用同轮网关时间与 requestId 哈希对上 SQLite 的一条入场、一条答题回执，以及唯一的进度与经验变更。[同轮定版验收](../artifacts/validation/ui-gameplay-narrative-clues-20261116/native-final-04-verified.json)

切换到另一隔离账号后，首题的两张卡仍是待开启状态，次题仍首先提醒信纸。该账号的 SQLite 台账前后一致。冻结 Web `4b7d1a0` 用同一 DTO 离线呈现，日夜模式分别核对卡片、已打开样式及当时的信纸或祝福提醒。原生序号、预览、主题色实心图标和短状态沿用对应顺序，已打开的手机卡收起状态小字。原生保留项目图标、ArkUI 材质和答题自动定位。跨题提醒优先于答题引导，避免冻结 Web 两者重叠时遮住提醒。[独立账号日间验收](../artifacts/validation/ui-gameplay-narrative-clues-20261116/native-root-05.json) · [日夜视觉对照](../artifacts/validation/ui-gameplay-narrative-clues-20261116/visual-review-01.json)

动效复验将装饰移到已测内容尺寸的零尺寸容器内，保持点击和布局。定版直板机运行 `artifacts/private/gameplay-narrative-motion-20261116/device-motion-final.py`，题卡和提醒按各六张连续原图观察呼吸、扫光及提醒环的轮廓变化。真机采得卡宽 326.15 vp、高 88.62 vp，提醒宽 355.69 vp、高 72 vp，上下边框均完整。动效开启时两类入口各触发一次真实授权 GET，SQLite 台账一致。[动效定版运行时](../artifacts/validation/ui-gameplay-narrative-clues-20261116/runtime-motion-02.json) · [动效和点击复验](../artifacts/validation/ui-gameplay-narrative-clues-20261116/native-root-motion-final.json) · [连续帧取样](../artifacts/validation/ui-gameplay-narrative-clues-20261116/motion-observation-01.json)

动效定版的 Hypium 仍为 189 项通过，codelinter 零错误和警告。组件已接原生系统减少动画状态，本轮直板机采集使用系统普通动效设置。Web 已用减少动画媒体查询核对停止，真机开启系统减少动画的交互仍待单测。[动效定版 Hypium](../artifacts/validation/ui-gameplay-narrative-clues-20261116/motion/local-test-summary.json) · [动效定版 codelinter](../artifacts/validation/ui-gameplay-narrative-clues-20261116/motion/lint.json)

验收后清理一次性后端与 USB 映射，恢复固定预览数据库、账号与 CA。预览包与动效定版的 ArkTS 字节码和展示字体一致，严格 HTTPS 与直接登录通过，真机留在固定预览首页。核验前后预览进度与经验一致。[清理与恢复](../artifacts/validation/ui-gameplay-narrative-clues-20261116/restore-config-02.json) · [预览直登](../artifacts/validation/ui-gameplay-narrative-clues-20261116/fixed-preview-home-02.json) · [包等价](../artifacts/validation/ui-gameplay-narrative-clues-20261116/preview-package-equivalence-02.json)

## 场次公告与关卡提示（2026-11-16）

见 [Q01b](feature-acceptance-matrix.md#q01b-场次公告与关卡提示)。独立 PocketBase 真实发布两题场次，通过正式管理端配置场次公告和两种关卡提示。未入场、第二题锁定、首题结算后解锁、更新第二题文案和撤销全部文案五种数据均由真实详情接口核对。冻结 Web `4b7d1a0` 使用同数据离线重放，宽 388 CSS px，日夜各五种业务状态。独立直板机窗口宽 387.69 vp、内容高 771.08 vp，字号 1 倍。[后端与夹具](../artifacts/validation/ui-gameplay-extra-display-20261116/host-fixture-01.json) · [冻结 Web](../artifacts/validation/ui-gameplay-extra-display-20261116/web-reference-01.json)

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/ui-gameplay-extra-display-20261116/final-tools
scripts/hm.sh run
scripts/hm.sh test
scripts/hm.sh lint
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls \
  --output artifacts/validation/ui-gameplay-extra-display-20261116/runtime-02.json
```

官方 CLI 完成调试构建、签名、安装与启动，真机严格验证 CA、未知 CA 与错误主机名。Hypium 192 项通过，含三项新增验证，覆盖可选字段清洗和锁题保护以及答题回执，并扩展现有刷新测试，验证更新通知和草稿保留。codelinter 错误及警告均为零，保留阅读器既有的模糊性能建议。[定版运行时](../artifacts/validation/ui-gameplay-extra-display-20261116/runtime-02.json) · [Hypium](../artifacts/validation/ui-gameplay-extra-display-20261116/final-tools/local-test-summary.json) · [codelinter](../artifacts/validation/ui-gameplay-extra-display-20261116/final-tools/lint.json)

日间首轮 `device-extra.py` 实际入场并正确提交一次首题。真机逐项观察未入场公告、未解锁题控件、首题原有换行、第二题长串折行、点题号、横滑回前一题和「前往下一题」。两次下拉前各使旧的自然读取延迟，此后约 1.98 秒和 1.69 秒收到新的 200。相同 key 的第二题文案正确替换，撤掉全部公告与提示后，题号至题卡的间距回到 16 vp，输入框内原草稿一致。网关及 SQLite 仅有验证实际触发的一次入场、一次正确答题、一次关卡进度和一笔 10 XP。[直板日间首轮](../artifacts/validation/ui-gameplay-extra-display-20261116/native-01.json)

定版补齐 Web 公告外部留白。夜间用独立账号实测未入场详情、回访直接定位到第二题提示、页顶顺序、点首题后横滑回第二题、从长提示滚到输入框、下拉更新与撤销、退出场次及退出账号。两次下拉约 1.91 秒及 1.84 秒收到新的 HTTP 200，草稿仍在。该轮首题由隔离宿主预先完成，真机阶段未改动 SQLite 进度或经验。[定版直板夜间](../artifacts/validation/ui-gameplay-extra-display-20261116/native-dark-final.json)

日夜分别对照冻结 Web 原图。定版场次公告实测约 363.69 × 104 vp，Web 为 364 × 104.125 CSS px。夜间边线和底色像素值一致。长英文串在 ArkUI 系统字体折成三行，Web 折成四行，两端保留完整文案与明确换行。验收覆盖直板机普通字号。[同数据视觉复核](../artifacts/validation/ui-gameplay-extra-display-20261116/visual-review-01.json)

隔离后端与临时 USB 映射已清理。固定预览沿用原账号、数据库及 CA，重新安装并完成真实 HTTPS 直登。预览包和定版隔离包的 ArkTS 字节码一致，手机留在已登录首页。[清理与恢复](../artifacts/validation/ui-gameplay-extra-display-20261116/restore-config-01.json) · [真机预览](../artifacts/validation/ui-gameplay-extra-display-20261116/fixed-preview-home-01.json) · [包等价](../artifacts/validation/ui-gameplay-extra-display-20261116/preview-package-equivalence-01.json)

## 旅途来信收件箱、答题浮标与沉浸弹窗（2026-11-16）

Web 收件箱对照 `7f7c789` 的已确认分卡样式，答题队列与归档按冻结 `4b7d1a0` 重放。选用隔离后台实际返回的同一六封邮件。浏览器在 388 × 771 CSS px 下保存 20 张稳定的日夜原图，自动回执在独立 Web 账号上取得后本地重放。原生浮标按用户要求重新设计，以题卡同色的信封和双圈为主体。正式通知接口对未授权账号的已读写入返回 404，匿名返回 401，重复收下保留同一 `readAt`。[Web 对照](../artifacts/validation/ui-gameplay-journey-mail-20261116/web-reference-02.json) · [隔离后端](../artifacts/validation/ui-gameplay-journey-mail-20261116/host-fixture-01.json)

通过 `scripts/hm.sh run` 完成官方构建、签名、USB 安装与启动。`scripts/hm.sh test` 通过 198 项，覆盖旧正文解析、回执解码、读取与写入竞态和迟到账号回执。`scripts/hm.sh lint` 的错误及告警均为零，既有信纸组件仍有一条模糊性能建议。[Hypium](../artifacts/validation/ui-gameplay-journey-mail-20261116/final-tools/local-test-summary.json) · [codelinter](../artifacts/validation/ui-gameplay-journey-mail-20261116/final-tools/lint.json)

直板机验证收件箱 GET 503 及重试、正文系统返回保留未读、已读写入失败保留原信、成功关闭并更新计数。早期包在收下成功的弹窗退场时读到空信件，定版让内容按信件 ID 持有至退场结束并重新验证。早期全屏弹层关闭了答题轮询并抢到导航返回，定版处理 `CONTENT_COVER` 可见性原因和弹层返回优先级。已实测按最早未读排队、系统返回和确认、已读失败重试、最近五封回访保留答案、手指连续移动贴边及回访记忆。后台停止轮询。自动线索打开后从隔离后台发送新信，在读请求成功后，直到关闭线索才弹来信。台账仅有本轮有意发起的一次答题和 10 XP，来信操作无新增玩法写入。[直板机记录](../artifacts/validation/ui-gameplay-journey-mail-20261116/native-mail-core.json)

日夜真机原图复查显示，通知背景延伸至状态栏与手势条边缘，面板及确认按钮在安全区内。日间原白带边界的每通道平均色差由约 19–27 降至约 1。原生收件箱首卡宽约 336 vp，与同数据 Web 的 336 CSS px 相近。原生弹窗遮罩略浅，轨道纹更明显。夜间信封入口和归档采用答题页同款金色描边，并恢复了原有主题设置。[日间视觉测量](../artifacts/validation/ui-gameplay-journey-mail-20261116/native-mail-core.json) · [夜间复查](../artifacts/validation/ui-gameplay-journey-mail-20261116/native-mail-night.json)

专用媒体账号用同一封隔离长信检查滚动后的按钮完整性、图片查看器和视频实际播放。关闭图片或视频回到原信，在用户确认前保持未读。通过后端台账对照来信、媒体和试读未产生额外玩法写入。独立空账号在收件箱显示空态，答题页拉到空列表后也保持无来信浮标和弹窗。可点击外链的渲染已核对，系统浏览器交接、来信视频与答题 BGM 的音轨互斥和折叠设备属于未单独验收项。[媒体及空账号](../artifacts/validation/ui-gameplay-journey-mail-20261116/native-mail-media-and-empty.json)

结束后释放临时后端和 USB 映射，恢复原固定预览账号、数据库和 CA。隔离定版与固定预览包的 ArkTS 字节码一致。直板机重新安装后以严格 HTTPS 直登固定预览，进度与经验一致，手机保持已登录首页。[预览恢复](../artifacts/validation/ui-gameplay-journey-mail-20261116/fixed-preview-home-01.json) · [包等价](../artifacts/validation/ui-gameplay-journey-mail-20261116/preview-package-equivalence-01.json)

### 来信浮标长按拖动补验（2026-11-16）

真机旧包从信封中心用官方 UiTest `uiInput drag` 送出停留后再移动的手势，浮标位置不变。ArkUI `Image` 默认开启系统拖出。将浮标信封和数字角标设为 `draggable(false)`，由按钮原有的 `PanGesture` 处理浮标位置和贴边。[华为 ArkUI 图片拖拽排障](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/arkui-kit-troubleshooting-0002/)

通过 `scripts/hm.sh run` 安装签名包，使用固定隔离账号已收下的来信验证官方 UiTest `drag` 和 `swipe`。两种手势都能移动并贴边，题目稳定，归档只在单击时打开，重新进入场次后位置一致。对账确认试拖与回看没有新增已读回执和玩法写入。`scripts/hm.sh test` 通过 198 项，`scripts/hm.sh lint` 的错误与警告均为零。[直板手势补验](../artifacts/validation/ui-gameplay-journey-mail-20261116/floating-drag-fix.json)

## 旧富文本、玩家同步与入场前来信（2026-11-16）

冻结 Web `4b7d1a0` 在 388 × 771 CSS px 重放同一隔离 PocketBase DTO 和图片、视频字节，记录日夜题面、提示、两类线索、同步与入场前队列。直板使用独立验收账号，使用同一内容和 HTTPS 媒体。隔离后端采用正式路由，合成内容用于复现长正文及失败重试。[隔离后端](../artifacts/validation/ui-gameplay-parity-completion-20261116/host-fixture-01.json) · [冻结 Web 对照](../artifacts/validation/ui-gameplay-parity-completion-20261116/web-reference.json)

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/ui-gameplay-parity-completion-20261116/final-tools
scripts/hm.sh run
scripts/hm.sh test
scripts/hm.sh lint
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls \
  --output artifacts/validation/ui-gameplay-parity-completion-20261116/runtime-isolated-03.json
```

定版官方 CLI 完成编译、调试签名、直板 USB 安装与启动。运行时验证沉浸窗口、透明系统栏、一倍字号及可信 CA、未知 CA、错误主机名三种 HTTPS 结果。Hypium 202 项通过。codelinter 检查 1 个文件，零错误、零警告，保留信纸模糊性能建议。原图、回放脚本及脱敏前的本机验收日志保留在 `artifacts/private/gameplay-parity-completion-20261116/`。[定版运行时](../artifacts/validation/ui-gameplay-parity-completion-20261116/runtime-isolated-03.json) · [Hypium](../artifacts/validation/ui-gameplay-parity-completion-20261116/final-tools/local-test-summary.json) · [codelinter](../artifacts/validation/ui-gameplay-parity-completion-20261116/final-tools/lint.json)

`device-parity.py briefing brief 02` 使用首个集成包验证入场前的两封来信。已读一次 503 后同一封重试成功，系统返回处理第二封。小列表能回访，浮标长按拖动贴边且未误打开列表。最终只执行一次入场，已收下的信在答题页保持静默。定版的来信与入场实现沿用该版本。[直板入场说明](../artifacts/validation/ui-gameplay-parity-completion-20261116/native-briefing-01.json)

`device-parity.py game sync 03` 对现有原生场次同步及新增资料同步分别注入 503。两路故障共用一个可关闭的提示，恢复后下一次故障可以再次显示。隔离后端更新昵称后，在原答题页打开侧栏可见新昵称。退后台暂停定时读取，回前台草稿保留。同一隔离账号在此阶段的答题、入场、经验与进度台账一致。[直板玩家资料](../artifacts/validation/ui-gameplay-parity-completion-20261116/native-profile-01.json)

`device-parity.py game media 06` 和继续当前弹层的 `device-parity.py game combo 07 live` 使用同一定版包。真机打开题面高亮与链接、题面和提示的图片，以及四处视频的正文播控和独立展开。题面媒体的严格 HTTPS 读取一次 503 后，在原位重试成功。返回前后四个展开按钮的纵向位移为 0 px。题面视频恢复并停在 00:12，提示视频停在 00:19，两处都在间隔取样的两张原图上保持同一帧时间。普通和组合线索回到同一正文与封面。设备的 BGM 状态日志记录了开始题面视频后暂停、切离后恢复及开始提示视频后再次暂停。网关与 SQLite 对账保留一次准备入场、两次实际正确提交、两条进度和两笔共 20 XP。组合线索续测只改用弹层自己的 Scroll 触发滚动，答题请求无重复。[直板富文本与媒体](../artifacts/validation/ui-gameplay-parity-completion-20261116/native-rich-media-01.json)

日间同数据原图核对来信、同步提示、题面、提示、普通和组合线索。原生来信框在安全内容区居中，宽约 340 vp，与 Web 的 340 CSS px 对齐，状态栏和手势条背景连续。题面插图约 326 × 184 vp，与同数据 Web 幅面一致。原生沿用项目高亮和链接色、ArkUI 播控、已有来信视觉和音频互斥策略。关闭组合视频后，底部说明和确认按钮完整可达。[六组原图测量](../artifacts/validation/ui-gameplay-parity-completion-20261116/visual-review-01.json)

夜间定版改用另一隔离账号。入场前收下两封信后，入场自动文字线索先出现。线索播放期间通过正式管理入口仅向该账号发一封信，答题页收到后先保持原线索，关闭后才弹新来信。三封信均收下，SQLite 只有一次入场、零次答题。说明页同数据 Web 与原生夜间原图保留相同标题断行和金色确认按钮，原生遮罩延伸至系统栏。测试结束恢复原主题。[直板夜间验收](../artifacts/validation/ui-gameplay-parity-completion-20261116/native-briefing-night-01.json) · [日夜视觉记录](../artifacts/validation/ui-gameplay-parity-completion-20261116/visual-review-01.json)

临时后端及其 USB 映射已释放，固定预览沿用原数据库、账号和 CA。固定预览包与定版隔离包的 ArkTS 字节码一致。重新安装后直板机通过严格 HTTPS 直接登录，进度与经验一致，手机保持在已登录首页。[环境恢复](../artifacts/validation/ui-gameplay-parity-completion-20261116/restore-config-01.json) · [预览直登](../artifacts/validation/ui-gameplay-parity-completion-20261116/fixed-preview-home-01.json) · [包字节码核对](../artifacts/validation/ui-gameplay-parity-completion-20261116/preview-package-equivalence-01.json)

## 入场说明页状态同步与撤回（2026-11-16）

参照冻结 Web `4b7d1a0`。隔离 PocketBase 使用正式玩家及管理路由，分别准备等级变更、撤回、另一端入场三组直板账号和三组同内容的 Web 账号。只在明确的隔离读取路由注入失败，正常状态和写入由真实后端产生。浏览器在 388 × 771 CSS px 重放同数据，日夜原图复核涵盖初始和更新后的说明、同步提示、撤回及另一端入场。撤回面板为 364 × 280 CSS px，标题、正文及返回按钮居中。[主机隔离夹具](../artifacts/validation/ui-gameplay-briefing-sync-20261116/host-fixtures-01.json) · [冻结 Web 对照](../artifacts/validation/ui-gameplay-briefing-sync-20261116/web-briefing-reference-01.json)

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/ui-gameplay-briefing-sync-20261116/final-tools
scripts/hm.sh run
scripts/hm.sh test
scripts/hm.sh lint
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls \
  --output artifacts/validation/ui-gameplay-briefing-sync-20261116/runtime-isolated-02.json
```

定版 SDK 26 的 Hypium 通过 205 项，新增用例覆盖静默恢复另一端入场、离开后丢弃迟到恢复和未确认本机入场的读取门控。codelinter 零错误和警告，保留原信纸的模糊性能建议。原始日志、直板原图和驱动位于本机私有目录 `artifacts/private/gameplay-briefing-sync-20261116/`。[Hypium](../artifacts/validation/ui-gameplay-briefing-sync-20261116/final-tools/local-test-summary.json) · [codelinter](../artifacts/validation/ui-gameplay-briefing-sync-20261116/final-tools/lint.json)

直板首包 `device-briefing-sync.py rank 01` 实测读取中、首次 503 后触发显式重试、系统控件树中的禁用状态和正常返回。场次与 `/me` 的 503 可在同一轮出现，暂时保留原说明。关闭提示后两路尚未完全恢复期间不重弹。两路恢复后，原页显示隔离后台更改的说明，开始按钮从禁用变为启用。退后台暂停两路。该账号台账仅有隔离管理入口显式加的经验，入场及答题回执均为零。[等级变化与失败首包](../artifacts/validation/ui-gameplay-briefing-sync-20261116/native-rank-01.json)

`device-briefing-sync.py cancel 01` 在已打开未读来信时从隔离后台撤回，原说明和入场操作退出，撤回页按钮返回首页。来信无新增回执，台账无入场与作答，离开后说明页的详情轮询停止。[撤回首包](../artifacts/validation/ui-gameplay-briefing-sync-20261116/native-cancel-01.json)

定版 `device-briefing-sync.py remote 02` 停留在未入场说明页，隔离主机从另一客户端执行一次入场。手机取得最新快照，直接显示首题并持续至少一个后续轮询周期，未出现开场自动线索。SQLite 与网关的入场请求身份匹配，只有主机的一次入场、一条自动线索授权，答题及经验写入为零。定版编译、签名、USB 安装、启动与三种 HTTPS 信任检查各有记录。[静默恢复定版](../artifacts/validation/ui-gameplay-briefing-sync-20261116/native-remote-02.json) · [定版运行时](../artifacts/validation/ui-gameplay-briefing-sync-20261116/runtime-isolated-02.json)

定版 `device-briefing-switch.py 02` 在等候前一场次的真实 GET 200 时，从来信链接进入后一场次。代理保留旧响应 12 秒，后一场次正常加载并开始轮询。旧响应释放后仍显示后一场次，原场次不再轮询。两场和来信的隔离账本一致。[相邻路由与迟到响应](../artifacts/validation/ui-gameplay-briefing-sync-20261116/native-switch-02.json)

定版同步提示使用另一个独立的同内容账号持续返回 503。首次单次故障截图只取得控件树，未拍到提示。持续故障复验直接采得两张显示完整提示的原图。提示在顶部安全区下方 16 vp，标题与说明保持可读。关闭后观察区域恢复至近似原背景，第二次同轮故障仍保持已关闭。隔离台账与请求记录无玩法、资料或经验写入。撤回面板实测约 363.69 × 280 vp，Web 为 364 × 280 CSS px，原生面板受导航顶栏影响约低 9 vp。另一端入场沿用已确认的题卡自动定位。[定版提示与关闭](../artifacts/validation/ui-gameplay-briefing-sync-notice-final-20261116/native-notice-01.json) · [同数据视觉复核](../artifacts/validation/ui-gameplay-briefing-sync-20261116/visual-review-01.json)

两轮隔离的临时 PocketBase 与各自 USB 映射均已释放。重新装回固定预览，原账号、数据库及 CA 一致，直板严格 HTTPS 直接登录成功，保持原进度与经验并停在首页。定版场次包、持续故障复验包和预览包的 ArkTS 字节码一致。[恢复回执](../artifacts/validation/ui-gameplay-briefing-sync-notice-final-20261116/restore-config-01.json) · [固定预览直登](../artifacts/validation/ui-gameplay-briefing-sync-notice-final-20261116/fixed-preview-home-01.json) · [包字节码核对](../artifacts/validation/ui-gameplay-briefing-sync-notice-final-20261116/preview-package-equivalence-01.json)

## 入场说明页的氛围与配乐（2026-11-17）

冻结 Web `4b7d1a0` 以 388 × 771 CSS px 重放同一隔离 PocketBase 的正式 DTO 与合成媒体字节。场次覆盖同曲和继承图、首题换曲换图、静音无图。浏览器只重放已保存的响应。冻结 Web 在入场说明已采纳首题媒体覆盖，原生在首题可读后才应用该配置，说明阶段显示场次自己的图和配乐。[隔离数据](../artifacts/validation/ui-briefing-atmosphere-20261117/host-fixtures-01.json) · [媒体路由](../artifacts/validation/ui-briefing-atmosphere-20261117/host-media-01.json) · [冻结 Web 对照](../artifacts/validation/ui-briefing-atmosphere-20261117/web-briefing-atmosphere-01.json)

```sh
export STARWARD_VALIDATION_DIR=artifacts/validation/ui-briefing-atmosphere-20261117/final-tools
scripts/hm.sh run
scripts/hm.sh test
scripts/hm.sh lint
python3 scripts/capture-window-evidence.py --font-scale 1 --require-tls \
  --output artifacts/validation/ui-briefing-atmosphere-20261117/runtime-isolated-01.json
```

SDK 26 官方 CLI 完成调试构建、签名、直板 USB 安装与启动。运行时独立核对一倍字号、387.69 × 771.08 vp 安全内容区、透明系统栏及三种 HTTPS 信任状态。Hypium 207 项通过。codelinter 报告零错误和零警告，保留原信纸的模糊性能建议。原图、签名产物和采集器保留在本机私有验收目录 `artifacts/private/briefing-atmosphere-20261117/`。[运行时](../artifacts/validation/ui-briefing-atmosphere-20261117/runtime-isolated-01.json) · [Hypium](../artifacts/validation/ui-briefing-atmosphere-20261117/final-tools/local-test-summary.json) · [codelinter](../artifacts/validation/ui-briefing-atmosphere-20261117/final-tools/lint.json)

直板日间同曲场次在说明页自动播放，十轮只读回源后仍只有一个播放尝试。打开来信视频后 BGM 停止报出播放进度，两张原图确认视频继续前进。关掉视频回到同一封信，原播放器继续播放。一次确认收下只记一条已读回执。入场后首题沿用同一播放器、解码背景和氛围实例，各媒体只取一次。系统返回结束配乐和持续动画。[日间同曲与来信](../artifacts/validation/ui-briefing-atmosphere-20261117/native-same-01.json) · [只读轮询](../artifacts/validation/ui-briefing-atmosphere-20261117/native-readonly-poll-01.json)

夜间换曲场次在入场后先释放原曲，再启动一次首题曲，并换成首题背景。静音无图场次从说明到首题均显示默认氛围，无 BGM 浮标或媒体请求。三个账号的 HTTPS 请求与 SQLite 回执逐条对账，每个场次只记一次主动入场，两条初始化题目进度，零次答题和经验写入。第一个驱动因 CLI 归一化树缺无障碍文案而误判播放，随后以按钮波形和播放器进度复核。夜间第一轮采样未覆盖清晰移动的底部粒子，重跑取样覆盖该区域，重新用同一包完整验证。[夜间首题覆盖](../artifacts/validation/ui-briefing-atmosphere-20261117/native-override-01.json) · [静音无图](../artifacts/validation/ui-briefing-atmosphere-20261117/native-silent-01.json)

八组同宽度原图复核了说明与首题、来信正文和视频。日间原生卡宽 363.69 vp，Web 为 364 CSS px。原生卡片相对顶部安全区低约 8.9 vp，保留官方顶栏与分隔线。两端浮标均为 56 × 56，离右缘与底部各 12。视频画幅分别约 359.69 × 202.46 vp、359.87 × 202.43 CSS px。日夜均用两帧复核背景粒子，原生系统区域、卡片动作和媒体控件保持可读。冻结 Web 减少动画重放通过，真机本轮未触发系统减弱动效的开启分支。夜间静音组合的 Web 原图已采集，本轮真机静音样本是日间。[原图与测量](../artifacts/validation/ui-briefing-atmosphere-20261117/visual-review-01.json)

独立故障场次让背景图和配乐同时返回 503。原图仍显示默认氛围、说明及完整入场按钮，音乐浮标显示重试。恢复网关后点同一浮标成功播放，之后两轮授权读取保持原有播放器、装饰与回退。手动暂停后打开来信视频，关闭并收下仍保持静音，重新点播放恢复同一播放器。退后台释放播放器、停止背景动效和读取，回前台同一说明页恢复。明确配置静音、无图的首题释放已播放配乐，保留默认氛围且未另取曲。隔离台账只有一次显式入场与一次主动已读，零次答题和经验写入。[故障夹具](../artifacts/validation/ui-briefing-atmosphere-20261117/host-fault-fixture-01.json) · [失败与重试](../artifacts/validation/ui-briefing-atmosphere-20261117/native-faults-01.json) · [暂停与后台](../artifacts/validation/ui-briefing-atmosphere-20261117/native-faults-02.json) · [回前台及静音首题](../artifacts/validation/ui-briefing-atmosphere-20261117/native-faults-03.json)

故障采集在同一已暂停场次继续两次。第一次发送的隔离来信已落库，采集器未取得发送回执，续测核验原播放器轨迹及已存在的唯一未读来信后继续。第二次应用回前台后设备日志窗口淘汰了较老的记录，续测通过同一签名包、夹具、来信回执、释放与新播放尝试及 HTTPS 响应序列确认现场，再执行唯一一次入场。两份中断报告保留各自状态，续测绑定前一份报告摘要。

临时后端与本轮 USB 映射已释放。固定预览沿用原数据库、账号和 CA。安装后通过严格 HTTPS 直登，核对进度和经验保持原值，手机停在已登录首页。固定预览与定版隔离包的 ArkTS 字节码一致。[恢复回执](../artifacts/validation/ui-briefing-atmosphere-20261117/restore-config-01.json) · [固定预览直登](../artifacts/validation/ui-briefing-atmosphere-20261117/fixed-preview-home-01.json) · [包字节码核对](../artifacts/validation/ui-briefing-atmosphere-20261117/preview-package-equivalence-01.json)

## 答题旅程的加载与恢复（2026-11-20）

- 设计对照：冻结 Web `4b7d1a0` 的 388 × 799 CSS px 日夜原图和约等宽的 387.69 × 798.77 vp 直板真机原图，使用相同玩家显示名、等级、加载状态和 503 文案。Web 参考为本地冻结回放，不是线上重测。原生沿用冷启动星图和七秒轨迹，星图主体缩为 112 vp，反馈区距原顶栏下沿 16 vp，加载区约高 177 vp。两帧可见轨迹位移；失败态保留真实原因，重试与回首页触点分别约高 46、44 vp，日夜原图均可读。原生将重试排为主操作，不复制 Web 的整页等待布局。
- 业务和网络：一次性 PocketBase 经严格 HTTPS 与官方 USB 转发，给首次读取、完成后重温和重试的真实 200 响应加 12 秒延迟；真机从星图直接进入说明或完成题面。首次打开及重温注入 503，题内手动刷新注入终态 404，两处重试均返回同一场次。真机验证系统返回和失败卡副操作；单独一轮在 20 秒延迟期间回首页并明确退出，收到迟到 200 后仍停在登录页。设备场景未发出入场或答题写入；仅一次性已完成夹具由主机通过正式路由准备。
- 构建与测试：固定 DevEco Studio `26.0.0.851`、SDK `26.0.0.105`（API 26）、Node `24.14.1`、CLI `1.3.0-stable`。`scripts/hm.sh build` 成功；`scripts/hm.sh lint` 返回 0 错误、0 警告、1 条既有建议（报告 `filesChecked=1`）；`scripts/hm.sh test` 实报 299 通过、0 失败、0 忽略；`scripts/hm.sh run` 分别用于签名包的隔离安装及固定预览安装。
- 环境恢复：关闭一次性服务与转发，重新接回原固定预览数据库和 CA。隔离包与预览签名包的 ArkTS 字节码一致；真机已回到固定预览的已登录首页。
- 证据：本机 `artifacts/private/assignment-request-20261120/` 下的 `device-assignment-states.json`、`web-reference.json`、`screens/`、`host-reports/` 及构建、检查和测试日志。减少动画沿用现有系统读取及可见性开关；本轮未在真机切换该设置或逐项确认覆盖及前后台停复，也未做跨设备适配或生产联调。
