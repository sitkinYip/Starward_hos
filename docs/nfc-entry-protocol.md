# 赴星之约 NFC 邀请卡 v1

一张卡写入一条 NDEF URI 记录。主域名为 `https://starward.sitkin.top`，兼容域名为 `https://starward.sitkin.cn`。URI 的路径严格匹配 `/nfc/invite`。单元测试可向纯函数传入一个或多个规范的小写 HTTPS origin。正式入口使用内置白名单。

## 字段与编码

| 查询参数 | 规则 |
| --- | --- |
| `v` | 值为字符串 `1`。 |
| `account` | 对解码结果执行 `trim().toLowerCase()`，匹配 `^[a-z0-9][a-z0-9._-]{2,31}$`。 |
| `initialPassword` | 保留原始大小写、首尾空格、标点及 Unicode 序列。长度为 10～71 个 UTF-16 代码单元，UTF-8 最多 72 字节。拒绝控制字符和孤立代理项。 |
| `assignmentId` | 取已派发的 assignment ID，区分大小写，匹配 `^[A-Za-z0-9_-]{1,100}$`。 |

原始 URI 最长 2048 个 UTF-16 代码单元。主机名不区分大小写，可显式写标准端口 `:443`。拒绝 userinfo、其他端口、fragment（含空 `#`）、原始空格、控制字符和反斜杠。先检查原始路径，带有点路径、编码斜杠、额外斜杠的地址无法匹配。

四个 ASCII 参数名可换序，必须各出现一次。按 `&` 分段后，只在每段首个 `=` 处分隔键值。字段名使用上表原样拼写，值各使用一次 `encodeURIComponent`。解析端严格解码一次，遇到空值、重复、缺失、额外字段、未知版本、坏百分号或非法 UTF-8 时丢弃整条邀请。原始 `+` 按字面加号读取。以下片段仅用于虚拟测试。

| 解码后的虚拟密码 | 生成器写入的值 |
| --- | --- |
| `Nfc+&=%#2026_Test` | `Nfc%2B%26%3D%25%232026_Test` |
| `Literal%26Pass2026` | `Literal%2526Pass2026` |
| 两端各有两个空格的 `Keep Case?2026` | `%20%20Keep%20Case%3F2026%20%20` |

两端均统一拒绝 C0（U+0000～U+001F）、DEL（U+007F）和 C1（U+0080～U+009F）控制字符及无效代理项。虚拟共享向量另有 10 个正例和 59 个反例，Hypium 直接导入 JSON。可在两个仓库所在的父目录核对副本。[共享向量](../entry/src/test/fixtures/nfc-entry-v1.fixtures.json)

```sh
cmp starward_hm/entry/src/test/fixtures/nfc-entry-v1.fixtures.json \
  sitkin-pb-backend-management/backend/contracts/nfc-entry-v1.fixtures.json
```

## 原生入口

冷启动和热启动的 Want 共用解析入口。合法邀请清除未消费的普通场次、Push 和桌面卡片路由。邀请进行中，重复碰卡保留草稿，其他卡提示先完成或取消当前流程。完成或取消后，普通路由按原有规则消费。

| 门禁 | 原生行为 |
| --- | --- |
| 首次隐私流程 | 邀请留在进程内存。原有账号清理照常执行，系统对话框返回后复查授权。已同意但暂时查不到状态时继续等待。明确拒绝、撤回或取消会清除邀请，首次清理失败可在隐私页重试。 |
| 恢复会话 | 等现有恢复结束，按服务端确认的 Player 判断账号。恢复失败可重试，也可主动转到登录。 |
| 未登录或已登录其他账号 | 异号先退出。凭据及桌面卡片摘要全部清理成功后，前台登录表单只预填一次。清理失败停在错误页，用户可重试或取消邀请。点击原登录按钮才提交。 |
| 同账号仍须改密 | 已经成功登录时，以实际提交的密码回填掩码当前密码。恢复的旧会话可使用卡中值作一次候选。允许手改，两个新密码字段由用户填写。 |
| 改密响应丢失 | 停止改密提交。用户选择「重新登录」时销毁密码，保留账号和场次。清理完成后只填账号，用用户输入的新密码重新认证。服务端已改密但新凭据保存失败时也只恢复账号和目标。 |
| 同账号已进入 home | 隐私、前台和安全检查通过后打开场次简介，已在栈中的同一目标直接复用。目标读取、归属和业务错误由原有仓库处理。 |

明确取消、主动退出、改填其他账号和页面销毁会结束邀请。卡中密码跳过系统密码保险箱保存。邀请数据只在内存中传递，日志与错误均不携带密码、完整 URI 或 Want。系统 Asset 仍由认证仓库管理已确认的会话。API 端点与 CA 取自打包配置。

## App Linking 与写卡

两个域名在 `entry/src/main/module.json5` 共用一个独立的 HTTPS skill，包含 `viewData`、`browsable` 和 `domainVerify`。两项 `uris.path` 均写成 `nfc/invite`。域名关联文件位于各域名的 `/.well-known/applinking.json`，其 `appIdentifier` 使用开发者平台的 HarmonyOS APP ID。落地页和市场入口归域名运维项目维护。[华为 App Linking 接入](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/app-linking-startupapp/) · [路径斜杠规则](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/share-kit-troubleshooting-0002/)

API 26 的 `@kit.AppLinkingKit` 导出 `deferredLink.popDeferredLink(): Promise<string>`，声明自 API 15 起支持 Stage，SysCap 为 `SystemCapability.BundleManager.AppLinking.DeferredLink`。托管隐私由 `@kit.AppGalleryKit` 提供。前台确认隐私允许后，每个进程最多尝试读取一次。系统缓存最长 10 分钟，取出即删除。直接入口优先。应用启动可与取链并行，空结果、异常或本地等待超过 5 秒时，在登录页提示「安装完成后，请再次碰一下邀请卡」。[华为延迟链接指南](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/applinking-deferredlink/)

1. 管理员准备好玩家和已派发场次，用既有流程设置最终临时密码。
2. 在该玩家行的「生成 NFC 内容」中选择派发记录并输入已设置好的密码。
3. 用写卡工具选择 **URL / URI** 记录类型，写入一条完整的 HTTPS 链接。读回并与生成内容逐字符比较，二维码解码后也应得到同一字符串。
4. 收件人碰卡后按现有隐私、登录和强制改密流程继续。安装后未恢复邀请时再次碰卡。旧卡的密码值固定，退出或换机后可手动输入当前有效密码。
