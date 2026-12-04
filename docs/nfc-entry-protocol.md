# 赴星之约 NFC 邀请卡 v1

一张卡写入一条 NDEF URI 记录。主域名为 `https://starward.sitkin.top`，兼容域名为 `https://starward.sitkin.cn`。URI 的路径严格匹配 `/nfc/invite`。单元测试可向纯函数传入一个或多个规范的小写 HTTPS origin。正式入口使用内置白名单。

## 字段与编码

| 查询参数 | 规则 |
| --- | --- |
| `v` | 必填且恰好一次，值为字符串 `1`。 |
| `account` | 可选。对解码结果执行 `trim().toLowerCase()`，匹配 `^[a-z0-9][a-z0-9._-]{2,31}$`。 |
| `initialPassword` | 可选，须同时携带 `account`。保留原始大小写、首尾空格、标点及 Unicode 序列。长度为 10～71 个 UTF-16 代码单元，UTF-8 最多 72 字节。 |
| `assignmentId` | 可选。取已派发的 assignment ID，区分大小写，匹配 `^[A-Za-z0-9_-]{1,100}$`。 |

两种入口的原始 URI 最长均为 2048 个 UTF-16 代码单元，均拒绝 userinfo、fragment（含空 `#`）、原始空格、控制字符和反斜杠。HTTPS 主机名不区分大小写，可显式写标准端口 `:443`，其余端口拒绝。HTTPS 路径在解码前精确匹配，带有点路径、编码斜杠或额外斜杠的地址无法匹配。

查询含 1～4 个键值对。可选字段最多各出现一次，省略时原生端返回空字符串。显式空值（如 `account=`）、缺少版本，以及任何带密码却缺少账号的组合，均整卡拒绝。

参数可换序。按 `&` 分段后，只在每段首个 `=` 处分隔键值。字段名使用上表的 ASCII 原样拼写，值各使用一次 `encodeURIComponent`。解析端严格解码一次，遇到重复或未知字段、未知版本、坏百分号、非法 UTF-8、C0/DEL/C1 控制字符或孤立代理项时丢弃整条邀请。账号也在 `trim()` 前检查控制字符。原始 `+` 按字面加号读取。以下片段仅用于虚拟测试。

| 解码后的虚拟密码 | 生成器写入的值 |
| --- | --- |
| `Nfc+&=%#2026_Test` | `Nfc%2B%26%3D%25%232026_Test` |
| `Literal%26Pass2026` | `Literal%2526Pass2026` |
| 两端各有两个空格的 `Keep Case?2026` | `%20%20Keep%20Case%3F2026%20%20` |

原生 Hypium 直接导入共享 JSON 的 16 个正例和 65 个反例。其中保留了原有 10 个全字段正例。生成端可用同一份向量核对编码和字段组合。[共享向量](../entry/src/test/fixtures/nfc-entry-v1.fixtures.json)

## 原生入口

HTTPS 邀请与浏览器 Deep Link 的 Want 在冷启动和热启动时共用解析入口，六种组合都优先于延迟链接。纯拉起保留当前会话、表单和待处理路由。携带账号或场次的邀请清除未消费的普通场次、Push 和桌面卡片路由。邀请进行中，重复打开同一邀请保留草稿，另一份有账号或场次的邀请提示先完成或取消当前流程。

| 随 `v=1` 携带的字段 | 登录表单 | 隐私、登录及必要改密通过后 |
| --- | --- | --- |
| 无 | 保留当前表单，邀请保持未激活 | 留在当前页面 |
| `assignmentId` | 保留表单，可用任意账号登录 | 用已验证玩家的权限打开指定场次 |
| `account` | 预填账号，清空旧登录密码，用户手填密码 | 结束邀请，留在当前页面 |
| `account`、`assignmentId` | 预填账号，用户手填密码 | 打开指定场次 |
| `account`、`initialPassword` | 预填账号和密码，用户点击登录 | 结束邀请，留在当前页面 |
| `account`、`initialPassword`、`assignmentId` | 沿用全字段卡的预填与手动提交 | 打开指定场次 |

| 门禁 | 原生行为 |
| --- | --- |
| 首次隐私流程 | 邀请留在进程内存。原有账号清理照常执行，系统对话框返回后复查授权。已同意但暂时查不到状态时继续等待。明确拒绝、撤回或取消会清除邀请，首次清理失败可在隐私页重试。 |
| 恢复会话 | 等现有恢复结束，按服务端确认的 Player 判断账号。恢复失败可重试，也可主动转到登录。 |
| 未登录或已登录其他账号 | 只有卡上指定了其他账号才受控退出。凭据及桌面卡片摘要全部清理成功后，前台登录页按卡上账号和密码填一次。清理失败停在错误页，可重试或取消。后续手输保留，点击原登录按钮才提交。 |
| 仍须改密 | 卡上带密码时，以成功登录实际提交的密码回填当前密码一次。恢复的同账号会话可使用卡中密码作候选。卡上省略密码时，当前密码由用户手填，已有改密草稿保留。两个新密码字段始终由用户填写。 |
| 改密响应丢失 | 停止改密提交。用户选择「重新登录」时销毁密码，保留邀请中指定的账号、场次。仅场次卡仍允许任意账号重新认证。服务端已改密但新凭据保存失败时也按此规则恢复。 |
| 已进入 home | 当前玩家须已通过改密门禁，并满足卡上指定的账号。立即丢弃旧密码。带场次时等安全检查通过，消费一次并复用栈内同一场次。省略场次时直接结束。场次读取、归属和业务错误由原有仓库处理。 |

明确取消、主动退出和页面销毁会结束邀请。指定了账号时，改填其他账号也会解除邀请。仅场次卡允许自由编辑账号，点击「取消邀请」只丢弃目标，保留手填表单。卡中密码跳过系统密码保险箱保存，手输密码沿用普通登录的保存条件。邀请数据只在内存中传递，日志与错误均不携带密码、完整 URI 或 Want。系统 Asset 仍由认证仓库管理已确认的会话。API 端点与 CA 取自打包配置。

## 浏览器 Deep Linking

系统浏览器、相机扫码打开的网页和定制邀请函页均通过网页内的点击触发拉起。纯拉起可使用 `<a href="starward://invite?v=1">打开赴星之约</a>`。追加字段时沿用上文的 v1 编码与六种组合，例如 `starward://invite?v=1&account=demo_guest&assignmentId=Goal-A`。在 HTML 属性中将参数间的 `&` 写成 `&amp;`。[华为浏览器与应用跳转指南](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/navigating-between-web-and-apps/)

原生端只接受 `starward://invite?` 和 `starward://invite/?` 两种前缀，scheme 与 host 不区分大小写。发布链接使用小写，查询字段区分大小写。任何端口、额外路径、点路径和编码斜杠均拒绝。

`EntryAbility` 通过独立的 `viewData` / `browsable` skill 接收系统分发，已安装的客户端可处理该链接。网页需要覆盖未安装情形时，可提供下文的 HTTPS App Linking 入口。[华为 Deep Linking 接入](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/deep-linking-startup/)

## App Linking 与写卡

两个域名在 `entry/src/main/module.json5` 共用一个独立的 HTTPS skill，包含 `viewData`、`browsable` 和 `domainVerify`。两项 `uris.path` 均写成 `nfc/invite`。域名关联文件位于各域名的 `/.well-known/applinking.json`，其 `appIdentifier` 使用开发者平台的 HarmonyOS APP ID。落地页和市场入口归域名运维项目维护。[华为 App Linking 接入](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/app-linking-startupapp/) · [路径斜杠规则](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/share-kit-troubleshooting-0002/)

API 26 的 `@kit.AppLinkingKit` 导出 `deferredLink.popDeferredLink(): Promise<string>`，声明自 API 15 起支持 Stage，SysCap 为 `SystemCapability.BundleManager.AppLinking.DeferredLink`。托管隐私由 `@kit.AppGalleryKit` 提供。前台确认隐私允许后，每个进程最多尝试读取一次。系统缓存最长 10 分钟，取出即删除。直接入口优先。应用启动可与取链并行，空结果、异常或本地等待超过 5 秒时，在登录页提示「安装完成后，请再次碰一下邀请卡」。[华为延迟链接指南](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/applinking-deferredlink/)

1. 根据用途从上表选择字段。包含场次时取已派发的记录，包含初始密码时为同一玩家设置临时密码。
2. 纯拉起只写 `?v=1`，其他卡按编码规则追加所选参数。全字段卡可沿用玩家行的「生成 NFC 内容」，选择派发记录并输入已设置好的密码。
3. 用写卡工具选择 **URL / URI** 记录类型，写入一条完整的 HTTPS 链接。读回并与生成内容逐字符比较，二维码解码后也应得到同一字符串。
4. 收件人碰卡后按现有隐私、登录和强制改密流程继续。安装后未恢复邀请时再次碰卡。旧卡的密码值固定，退出或换机后可手动输入当前有效密码。
