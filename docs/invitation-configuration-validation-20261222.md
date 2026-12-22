# 邀请链接二次配置验收 · 2026-12-22

## 范围和结论

本次联调使用本机临时 PocketBase 0.40.1、一次性管理员与玩家、受控 HTTPS 网关和 USB 直板机。只安装签名预览包 `com.sitkin.starward.preview`。管理端以本地 Vite 访问隔离服务，邀请页使用本地生产构建。浏览器将公开短码请求转发至同一个临时库，截取按钮实际发出的 scheme 再交给真机。直达使用生成的 HTTPS URI 启动指定预览包。没有向生产库写入或向真实玩家发卡。

| 场景 | 实际观察 |
| --- | --- |
| 网页短链冷启动 | 打开「冬日来信」网页后，在管理端直达模式改成「跨年邀请」。原码和网页文案保留。旧页按钮只转交短码。App 匿名回源后预填账号，手动登录看到新信。回执成功后进入原任务 |
| 直达短链热启动 | 后台关掉预填、清空任务、改成「早安星河」。原 URL 不变，已登录玩家只看到新信，关闭后没有跳回原任务 |
| 停用与恢复 | 同码停用后网页显示失效、无唤起按钮。真机匿名请求返回 404，未登录、取信或导航。恢复继续使用原码 |
| 混合来源 | 任务和网页标题固定，信件云端配置，账号关闭。缺少固定任务的旧卡被拒绝。新网页交给 App 的内容仅有版本、短码和任务 ID。真机读「冬日来信」后进入对应任务 |
| 纯参数网页与直达 | 两种方式分别读到「夏日晴空」和「星空灯塔」。均无短码请求，生成时短链记录数不变 |
| 管理端 | 公共空白卡、按完整 URL 查码、复制两个入口、另存独立新码、纯参数导入均有真实服务验证。并发改动触发 409，旧窗口显示差异并保留输入。在 320 像素宽度下，列表页面和九个来源控件所在抽屉无页面横溢 |

五次信件操作均收到成功回执，匿名解析没有携带登录凭据。已恢复固定 HTTPS 映射、最新签名预览包，并在设备上核对 `starward_preview` 的首页。已停止临时后端。脱敏检查结果保存在本机忽略目录 `artifacts/private/invite-config-20261222/chain.json`。

## 分项结果与复现

| 项目 | 命令与结果 |
| --- | --- |
| 鸿蒙 | `scripts/hm.sh test` 839 项通过，0 忽略。检查了生成报告。`scripts/hm.sh lint` 无错误、无警告，两个建议来自本次未改的叙事信件和媒体组件。`scripts/hm.sh build` 成功，构建仍有 SDK 弃用提示 |
| 签名与安装 | 在隔离目录分别构建验收和固定预览包。核对签名、Profile、包名、CA、回环端点及源文件后，在对应预览工程用 `scripts/hm.sh run --skip-build` 安装并启动 |
| 后端 | 下方命令 233 项通过，0 跳过。覆盖空库 31 条迁移账本、R2 副本回填和重启、停用、并发、幂等、账号变动、权限与跨端向量。存量码和关系的验证仅使用测试数据 |
| 管理端 | `pnpm check:contracts`、`pnpm exec tsc --noEmit`、`pnpm build` 通过，Vite 对大于 500 kB 的包有提醒。`pnpm test:admin` 235 项通过。运行 `tests/nfc-entry-browser.py` 覆盖 320、390、768、1024、1440 五种宽度各两套主题。二维码从渲染结果独立读回，含 451 字节直达、1895 字节网页和短码 |
| 运营邀请页 | `pnpm typecheck`、`pnpm test` 41 项、`pnpm build`、`pnpm check:dist` 通过。`tests/capture-deeplinks.py` 22 个浏览器场景通过，包括微信引导、唤起超时和凭据检查 |
| 玩家 Web | 只同步生成契约。`pnpm verify:release` 完成，单测 558 项，Chromium 199 项，移动 WebKit 41 项。匿名只读探针通过 |

在管理端与后端仓库执行以下命令。运行镜像仅提供 PocketBase 可执行文件和 OpenSSL，测试脚本会装载当前源码并创建隔离库。

```sh
export PB_DOCKER_IMAGE=questions-pocketbase:star-letters-local
export DOCKER_DEFAULT_PLATFORM=linux/amd64
export PB_PUSH_VALIDATE_OPENSSL=1
export STARWARD_PROGRESS_NATIVE_CHECKOUT="$(cd ../starward_hm && pwd)"
export STARWARD_OPERATIONS_CHECKOUT="$(cd ../starward_operations && pwd)"
node --test --test-concurrency=4 backend/tests/*.test.mjs
```

本轮回归发现新退役码表需要遵循业务表的 id 列约定，调整后完整后端测试通过。管理端补上了保存前对两个入口的长度校验。签名预览期间使用的短码读取和账号、取信、任务协议保持一致。

## 未验范围

未对实体 NFC 芯片写入或碰卡，未用手机相机扫码，未验证系统对正式包的域名分发和应用市场安装回跳。手动登录、冷热启动和页面切换有真机证据。强制改密、延迟链接、弱网取消、迟到响应和旧密码的边界以自动化测试为主。此次没有更改鸿蒙页面布局，未做新一轮全页面视觉对照。没有发布生产服务或正式包。部署须单独盘点存量、备份、演练并应用新增迁移，旧含密短码可能需要手动输入密码。
