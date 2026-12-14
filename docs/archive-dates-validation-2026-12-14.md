# 归档日期展示与补录验证

## 如何补录一次过往的冒险

以 2026 年 3 月 17 日为例。按原流程下发场次、完成答题和发奖即可。日期展示设置可以在这些操作前后修改，玩家在下次读取记录时看到修改。单独修改日期不会完成答题、解锁线索、发奖或核销。

| 想影响的范围 | 运营台路径 | 效果 |
| --- | --- | --- |
| 仅一位玩家的一次冒险 | 用户进度 → 现场进度 → 找到玩家和对应场次 → 日期展示 | 选「指定纪念日期」并填 `2026-03-17`，同一玩家的其他下发记录不变 |
| 场次内所有玩家 | 场次配置 → 编辑已发布配置 → 场次展示 → 日期展示 | 影响该场次下所有未单独覆盖的历史和未来记录，草稿也支持设置 |
| 一份已有奖品 | 奖品核销 → 找到本次发放 → 日期展示 | 对这一份奖品单独生效，其他玩家拿到的同款奖品不变 |
| 独立赠送的奖品 | 奖品核销 → 人工发奖 → 日期展示 | 独立奖品没有关联场次，默认实际时间，可在发放时指定日期或隐藏 |

「跟随上级」恢复继承。「使用实际时间」可让某一次记录继续显示真实时分，即使场次隐藏了时间。玩家任务覆盖场次默认值，单次发奖覆盖任务设置。复制成新场次从实际时间开始，便于下一年复用内容。

星海信笺中的信纸、祝福和终章，以及场次线索，按对应任务显示。指定日期只显示年月日，不受时区影响。隐藏后保留标题、来源和摘要。奖品仅在已核销且有核销时间时显示「领取于」。旅途来信照常展示发送时间。

## 数据和发布边界

实现依据 [ADR-052](architecture-decisions.md#adr-052归档纪念日期与业务时间分离)。设置写入独立私有集合 `game_archive_dates`，只在已获授权且已完成分页的结果上批量解析。日期不参与排序、游标、访问权限、通关、经验或核销。隐藏只控制界面，原始时间仍在业务响应中。

部署时先迁移并更新后端，然后更新运营台、Web 和鸿蒙。旧客户端仍按原时间显示。针对已包含 `1796600000_home_letters.js` 的基线，后端仓库提供独立的 `backend/deploy/1panel/allowed-delta.archive-dates.json` 和 `1797206400_archive_dates.js`。本次没有改线上发布计划、执行线上迁移、发布客户端或补录真实玩家数据。

## 本地验证记录

工作区基线为鸿蒙 `f542004`、Web `b2e6180`、后端与运营台 `a0a23bc`，均叠加本次未提交修改。以下证据相对于本机私有目录 `artifacts/private/anniversary-20261214/`，不提交调试包、设备信息、私人配置或验收截图。

| 验证项 | 结果与证据 |
| --- | --- |
| 后端迁移 | 在有既有玩家和奖品的隔离库副本上升级，通过发布校验器检查，新增 1 个迁移、1 张私有空表、5 个 SQLite 对象。既有发奖数据保持一致，修改日期、重启及恢复继承成功。见 `migration.log` |
| 后端业务 | 隔离 PocketBase 0.40.1 全量 213 项通过，0 失败、0 跳过。覆盖闰日和无效日期、复制草稿、发布后修改、重复请求、过期版本、同场多玩家和重复下发、奖品覆盖、未授权、审计、原始字段、分页和撤回。见 `backend-verified.log` |
| 运营台 | `pnpm check:contracts`、`pnpm build` 通过，`pnpm test:admin` 219 项通过。隔离浏览器实测发布后隐藏及指定日期、任务和奖品覆盖再继承、人工发奖。只改日期的请求不含关卡及线索。见 `admin-final.log` 和 `admin-ui-saved.log` |
| Web 交互 | `e2e/archive-dates.spec.ts` 在 Chromium 的 390 和 1366 两种宽度、深浅色、减少动画和洛杉矶时区下 4 项通过。模拟响应验证新旧记录混排、日期不偏移、隐藏后移除空行和领取前缀。见 `web-visual.log` 和 `visual/` |
| Web 发布检查 | `pnpm verify:release` 通过。Vitest 482 项、Chromium 178 项（含上述 4 项）、移动 WebKit 28 项通过。预览和正式构建及产物检查、格式检查和未认证后端路由探测通过。`e2e/network-preview.tsx` 保留 1 条已有 Fast Refresh 警告。见 `web-gate.log`。未触发远端 CI 或发布 |
| 鸿蒙业务测试 | `scripts/hm.sh test` 读取 Hypium 真实报告，746 项通过，0 失败、0 忽略。见 `reports2/local-test-summary.json` |
| 鸿蒙构建与静态检查 | `scripts/hm.sh doctor`、`scripts/hm.sh build`、`scripts/hm.sh lint` 完成。Lint 为 0 错误、0 警告，另有 1 条既有建议。预览构建有 29 条既有 ArkTS 警告，本次修改文件没有命中。见 `hm-check2.log`、`reports2/lint.json` 和 `evidence/trial-build.json` |
| 签名及安装 | 隔离验收包、固定预览包分别构建并校验调试签名、包名、配置和 CA。在 API 26 直板 USB 真机用 `scripts/hm.sh run --skip-build` 安装启动 `com.sitkin.starward.preview`。见 `evidence/{trial,restore}-{package,run}.json` |
| 网络及账号 | 一次性账号通过 USB 反向映射和 TLS 访问真实隔离后端。验收结束后删除临时库、账号凭据和临时私钥，恢复原有固定映射与 `starward_preview`，保留待确认首页信，外观跟随系统，停留在护照页。固定配置和 CA 未变化，45 张表比对无变化，验收时段预览包故障记录为 0。见 `evidence/` 下的 `network.ndjson`、`cleanup-verification.json`、`fixed-integrity.json` 和 `final-faults.json` |
| 真机交互 | 浅色和深色分别打开星海信笺、场次线索、3 份已领奖品并关闭详情。保持奖品详情打开时，后台改为隐藏，再恢复继承，回源后不关闭弹层即可看到日期消失与恢复，原始核销时间不变。见 `phone-light.log`、`phone-dark.log`、`phone-refresh.log` |

## 同数据视觉核对

Web 本地 production 构建与鸿蒙预览包读取同一隔离玩家的三组记录。Web 来信卡片宽 334 CSS px，真机相同位置内容宽 1086 像素，约 334 vp。奖励详情均按约 388 的逻辑宽度对照。原图为 `[web-]{light,dark}-{stars,clues,gift,hidden,normal}.png`。真机回源后另有 `refresh-hidden.png`、`refresh-restored.png`。

- 两端均显示「2026年3月17日」，无具体时分。隐藏时终章来源仍在，标题和来源相同时不留空白元数据行。隐藏领奖日期后保留奖品说明，未见内容截断、重叠或残留前缀。
- 实际时间沿用各端此前格式。相同的 08:30 在鸿蒙领奖详情显示「上午08:30」，Web 显示「08:30」。原生状态栏、浮栏和半屏弹层继续采用现有平台组件。日期切换没有新增动效。
- 系统减少动画开关未在真机单独切换。折叠、分栏、正式签名包、生产写入及生产端到端联调未验收。

## 复核命令

回归期间，空库启动用例曾在首次启动后读不到 PocketBase 的临时安装账号。在未包含日期迁移的同版本对照库上复现，关闭持续打开的宿主机 SQLite 连接再读，记录数由 0 变为 1。将该用例调整为每次轮询重新打开并关闭只读连接，保留 400 次、每次 50 毫秒的轮询规则和原断言。修复后单独运行三次均通过。见 `installer-observe.log` 和 `installer-verified.log`。

分别进入对应仓库。后端使用已有隔离镜像和支持 SQLite 校验的 Python，`TMPDIR` 指向本机私有可写目录。鸿蒙验证报告可用 `STARWARD_VALIDATION_DIR` 指定位置。

```sh
# sitkin-pb-backend-management
pnpm check:contracts && pnpm build && pnpm test:admin
PATH="/opt/homebrew/bin:$PATH" PB_DOCKER_IMAGE=questions-pocketbase:0.40.1-minigame-library-arm64 \
  PB_PUSH_VALIDATE_OPENSSL=1 STARWARD_PROGRESS_NATIVE_CHECKOUT="$PWD/../starward_hm" \
  node --test --test-concurrency=2 backend/tests/*.test.mjs

# questions-web
pnpm exec playwright test e2e/archive-dates.spec.ts --project=chromium
E2E_PORT=5398 pnpm verify:release

# starward_hm
scripts/hm.sh doctor
scripts/hm.sh test && scripts/hm.sh build && scripts/hm.sh lint
```
