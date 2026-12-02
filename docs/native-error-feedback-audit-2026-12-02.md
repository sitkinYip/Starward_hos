# 鸿蒙故障反馈审查

审查日期为 2026-12-02。按页面能否继续使用、原内容是否仍有授权、用户能否安全重试检查。组件与表现规则纳入[原生设计规范](design-system-aurora-glass-v2.md#故障反馈)。

| 范围 | 发现与处理 |
| --- | --- |
| 三个来信分段 | 旅途原来有私有错误卡，另两个首读用行内反馈。统一为 `ReadFailureCard`。首次失败保留重试，有效列表下拉失败保留内容并用 `StarwardErrorToast`。续页、场次线索打开、已读回执失败使用共享行内提示。 |
| 启程与收藏 | 首读失败改用同一张卡。已有内容的后台同步提示沿用现有组件。收藏的 TLS 故障与其他暂时读取失败同样保留已确认内容。 |
| 答题、说明与剧情 | 安全连接失败按暂时读取故障处理，保留有效内容。答题同步失败由同一个同步区域展示。剧情主读失败使用共享卡片，返回文案与来路一致。 |
| 进度订阅 | 先确认当前详情或成功空态，短暂下拉失败继续显示并提示。授权撤回清理当前详情，首读失败使用共享卡片。 |
| 登录、护照与表单 | 登录连接故障继续用轻提示。字段校验与编辑失败留在表单，保留草稿。护照未确认的统计继续显示占位。 |
| 答案回执、权限确认与媒体 | 作答结果未知、系统通知授权等保留业务恢复动作。行内图片重试与封面降级继续用于媒体局部失败，已能播放的视频不受封面错误阻断。 |

以下缺口记录为后续改动，应连同各自的业务流程验收。

| 优先级 | 剩余缺口 | 关联入口 |
| --- | --- | --- |
| 高 | 首次改密在提交结果未知时仍可重复提交。与护照改密共用结果判定，并让表单提供退出后重新登录的恢复动作。 | `SliceViewModel.changePassword` 与登录门禁 |
| 高 | 设置无法区分从未授权和权限检查失败。旅途 Push 读取被拒后仍可能显示上次的订阅状态。应区分未知、暂时中断和授权撤回，撤回后清理受保护状态。 | `ProgressWatchViewModel.checkAccess`、`PushSubscriptionsViewModel` |
| 中 | 启程聚合读取的部分资源 403、404、410 会触发账号门禁。应保留玩家身份的严格复核，资源拒绝优先由对应列表处理。 | `SliceViewModel.fatalPlayer` 与聚合读取 |
| 中 | 入场回执丢失时有两个重试入口。收敛时需要覆盖请求跨过截止时间的原标识重放。Push 已成功保存后回源失败也应仅提供重新读取。 | `AssignmentBrief`、`SliceViewModel`、`PushSubscriptionsViewModel` |
| 中 | 进度订阅与旅途通知的手动确认弹窗挂载失败时缺少提示。媒体全屏图片与视频各有一份近似的重试界面，可共用媒体层反馈组件。 | `ProgressWatchPage`、`StarwardPushSubscriptions`、`StarwardImageViewer`、`StarwardVideoViewer` |
| 中 | 收藏按后台同步的故障周期提示。用户关闭提示后，在连接恢复前主动下拉失败缺少本次反馈。 | `RewardsViewModel` 与 `RewardsPage` |
| 低 | 极端兜底下缺少可读题面会显示「尚未解锁」。应该按题面不可用处理，并提供同步或返回。正常非空答题 DTO 会校验当前题。 | `GameplayPage` 与 `GameplayDecoder` |

## 构建验证

Hypium 363 项通过。覆盖首读失败、确认空列表后的短暂失败、已授权详情和草稿保留、授权变化后清理旧详情、答题同一故障关闭后保持关闭。codelinter 无错误或警告，有一项既有的信纸模糊建议。故障注入包和固定预览包都通过 SDK 应用及调试 Profile 签名验证，包名为 `com.sitkin.starward.preview`，编译后的 ArkTS 一致，两包使用各自的 HTTPS 信任配置。

[单测回执](../artifacts/validation/mailbox-failure-ui-20261202/local-test-summary.json) · [静态检查](../artifacts/validation/mailbox-failure-ui-20261202/lint.json) · [包校验](../artifacts/validation/mailbox-failure-ui-20261202/package-equivalence.json)

## USB 真机验证

用独立账号和 HTTPS 网关分别向三个分段注入读取 503。每个分段首读都显示一张故障卡，卡片尺寸均为 1092 × 369 px。旅途列表起点有 1 px 取整差。点击重试分别恢复 1、1、2 条隔离服务的真实记录。已有内容后再次下拉，三个分段各显示一条可关闭提示，原有记录全部保留。

验毕恢复固定 HTTPS 转发并安装同代码的固定预览包，手机停在固定预览账号的「来信 → 场次线索」，可见两条记录。其他功能页本轮以代码审查和业务回归测试覆盖。[脱敏真机回执](../artifacts/validation/mailbox-failure-ui-20261202/device-result.json)
