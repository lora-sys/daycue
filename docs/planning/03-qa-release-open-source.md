---
doc_type: markdown
id: PLAN-QA-RELEASE
owner: lora-sys
status: active
---

# DayCue V0.1 验收、构建与发布规划

本文对应 PRD 第 2、4、5、6 节与 F01 至 F08，覆盖质量门禁、验证矩阵、打包签名、开源合规、演示视频与发布检查清单。`v0.1.0` 已于 2026-12-14 交付（ad-hoc 签名，未公证）；交付结论与未验证项以 [总体规划](00-master-plan.md) 为准，架构与数据细节见 [架构与数据规划](01-architecture-and-data.md)，界面与动效细节见 [界面与动效规划](02-interface-design-motion.md)。

## 1. 交付基线与环境

### 已验证事实（2026-12-14 本机检查）

- 工作区 `/Users/lora/repos/daycue` 包含 [DayCue_PRD.md](../../DayCue_PRD.md)、[design/](../../design/README.md) 下 6 张设计稿与索引、[README.md](../../README.md)、[AGENTS.md](../../AGENTS.md)、[LICENSE](../../LICENSE)、[NOTICE.md](../../NOTICE.md)、[CONTRIBUTING.md](../../CONTRIBUTING.md)、[CHANGELOG.md](../../CHANGELOG.md)、[docs/planning/](00-master-plan.md)、[docs/demo/README.md](../../docs/demo/README.md)、[verify/check-repo.sh](../../verify/check-repo.sh)、[verify/check-links.py](../../verify/check-links.py) 与 [.github/workflows/repo-check.yml](../../.github/workflows/repo-check.yml)，以及应用源码 `Package.swift`、`Sources/`、`Tests/`、`Resources/`、`scripts/`。
- Git 仓库位于 `main` 分支。公开仓库 `lora-sys/daycue`、tag `v0.1.0` 与 Release `v0.1.0` 于 2026-12-14 首次推送并发布（提交 `a4ab4b3`，Release：`https://github.com/lora-sys/daycue/releases/tag/v0.1.0`）；`v0.1.0-init` 未单独发布，初始化基线包含在 `v0.1.0` 的首次提交中。
- 系统为 macOS 27.0.1（Build 26A434），arm64。Swift 6.4.2 Command Line Tools 可用，活动开发者目录为 `/Library/Developer/CommandLineTools`；`xcodebuild` 不可用，`/Applications` 下没有 Xcode。
- `hdiutil`、`iconutil`、`codesign`、`spctl`、`osascript`、`sips`、`python3`、Node.js 可用。`notarytool` 与 `stapler` 从未执行过提交或装订。
- `security find-identity -v -p codesigning` 返回 0 个有效签名身份；`gh auth status` 已登录 github.com 账号 `lora-sys`。
- 构建结果：`swift test` 通过（Domain 11、Store 23、Scheduler 21、Presentation 7 个用例）；`scripts/build-app.sh 0.1.0` 产出 universal `dist/DayCue.app`（x86_64 + arm64，ad-hoc 签名，`codesign --verify --deep --strict` 通过）；`scripts/build-dmg.sh 0.1.0` 产出 `dist/DayCue-v0.1.0-macOS-universal.dmg`（SHA-256 `21dd05249cfa8b5bae8ed016da7a0334a066d9cb95a979efa209bf34e4790680`，安装背景为「每日计划」「按时提醒」「状态记录」三条卖点，无版本号角标）。
- 实机验证（隔离数据，`DAYCUE_DATA_DIR` 指向临时目录）：从 DMG 挂载、拖拽安装到 `/Applications/DayCue.app`、首次启动、今日计划保存、校验错误、全屏开始提醒（竖屏 800×1280 与横屏 2560×1440，自动约 3 秒退场）、收尾提示、状态确认、历史修正、设置、暂停、退出警告与菜单栏均通过 computer-use 工具或窗口时间线验证。全屏提醒面板位于 layer 999 且不激活，普通截屏与 AX 工具不可见，证据为 `CGWindowList` 窗口几何/透明度时间线、离屏渲染预览与单元测试。2026-12-14 晚些时候又以空数据目录 `/tmp/daycue-demo-flow` 启动安装版，实机截取空状态、添加任务未保存状态画面，用于 10 秒流程演示视频。
- 演示视频见 [docs/demo/README.md](../../docs/demo/README.md)：`daycue-v0.1.0-demo.mp4`（10.0 秒，1280×800）从空状态真实界面开始，按今日计划 → 添加任务 → 保存并调度 → 全屏开始提醒 → 状态与历史的顺序呈现，由安装后的 `v0.1.0` 在隔离数据下的实机窗口截图、同一构建的离屏渲染预览与字幕合成，不是连续屏幕录制（当前环境未向终端授予屏幕录制权限）；README 通过 GitHub user-attachments 链接直接内嵌播放，无封面图。

### 2026-12-15 菜单栏任务卡片增量验证

- 所有者在 2026-12-15 要求把菜单栏入口改为点击后弹出紧凑卡片，直接显示当天计划中离当前时间最近的几项任务（F08 范围内的授权增量）。
- `swift test` 通过（Domain 27、Store 11、Scheduler 23、Presentation 7）；新增 `MenuBarPlanDigestTests` 6 例覆盖最近任务选择、边界分钟、已确认徽章、空计划与并列排序。
- 用隔离数据目录 `/tmp/daycue-menubar-test` 启动构建产物验证（真实数据目录与运行中的旧版本未触碰）：点击状态栏图标弹出 376×330 面板（头部「共 5 项」与日期，4 行任务含名称、时间段与状态徽章，当前任务高亮）；「今日计划」「历史记录」按钮分别激活主窗口并切到对应标签页；「暂停提醒」立即写入 settings（`remindersPaused=true`）、状态栏读作「DayCue 日序，提醒已暂停」，重开卡片后按钮变为「恢复提醒」并成功恢复；「退出」触发既有退出确认弹窗并可确认退出；空数据目录下弹出 196pt 高卡片并显示「今天还没有安排任务」；点击卡片外部可关闭卡片。
- 状态栏入口与主窗口切换由 `agent-desktop` 操作或读取；该工具不枚举 borderless、不抢焦点的 `NSPanel`，卡片内容与按钮按压改用同一窗口的辅助功能（AX）树核对，未把未执行项记为通过。

### 2026-12-16 提醒音效与暖调液态玻璃增量验证

- 所有者于 2026-12-15 晚授权新增本机合成的提醒音效与暖调液态玻璃界面打磨（PRD F03–F05 与第 5 节已同步），不新增网络请求、数据源或 F01–F08 以外的功能。
- `swift test` 通过：Domain 27、Store 11、Scheduler 24、Presentation 11，共 73 个用例。新增覆盖五种提示音 WAV 合成（44.1kHz、16-bit、单声道、RIFF 头字段、时长、峰值、尾部衰减、输出确定且五种互不相同）、播放器回调与 `lastPlayedCue`、`Settings.soundEnabled` 持久化及旧文件缺字段时按 true 解码、调度请求携带 `soundEnabled`。
- 组装产物：`bash scripts/build-app.sh 0.1.0` 生成 universal `dist/DayCue.app`，`codesign --verify --deep --strict` 通过。
- 用隔离数据目录 `/tmp/daycue-verify/data` 启动构建产物副本（独立 bundle id，不改动真实数据目录与已安装应用），以 `agent-desktop` 操作主窗口、设置与退出弹窗，非激活 `NSPanel`（菜单栏卡片、全屏提醒、状态确认轻提示）的内容读取改用同一进程的 AX 树与窗口截图：
  - 设置：关闭「提醒音效」即时写 `settings.json`（`soundEnabled=false`）并记日志 `soundEnabled=false`；此时点击禁用的「试听」无动作、无播放日志。重新开启后点击「试听」，日志依次为 `sound cue=start started=true`、`sound preview cue=start`；再次关闭后禁用「试听」同样无播放。开启「暂停所有提醒」即时写 `remindersPaused=true` 且侧栏出现「提醒已暂停」，关闭后恢复。「完成」关闭设置面板。
  - 菜单栏卡片：点击状态栏图标弹出 376×330 玻璃卡片（头部任务总数与日期、4 行任务、当前任务高亮、页脚四个按钮）；「暂停提醒」写入 `remindersPaused=true`，状态栏读作「DayCue 日序，提醒已暂停」，重开卡片后头部追加「已暂停」且按钮变为「恢复提醒」，点击后恢复；「历史记录」「今日计划」分别激活主窗口并切到对应标签页；「退出」弹出退出确认，点「取消」应用继续运行（日志 `quit response=1001 proceed=false`），再次确认「退出」后正常结束（`quit response=1000 proceed=true`、`finishing termination`、`terminated`）。
  - 真实定时提醒（计划中 00:25–00:50 与 00:50–01:30 为相邻任务，`CGWindowList` 时间线 + 窗口截图 + 日志）：00:50:00.395 出现 layer 999 全屏开始面板 2528×1422，日志 `sound cue=start started=true`，截图显示「现在开始 / 打磨暖调液态玻璃界面 / 00:50–01:30 · 预计 40 分钟」及「点击任意处或按 Esc 关闭 · 3 秒后自动退场」；00:50:03.847 全屏退场后出现 layer 3 状态确认轻提示 348×176，日志 `sound cue=status started=true`，截图为暖调玻璃卡片「上一项任务 / 检查提醒音效与设置项 / 00:25–00:50」与「已完成」「未完成」「跳过」按钮；00:50:12.426 轻提示自动消失（显示约 8.6 秒），未确认任务状态保持 `pending` 且无 `confirmedAt`；事件去重记录中 `end` 与 `start` 于 `16:50:00Z` 记为 fired。
- 本轮增量未验证：音效是否被听到及主观听感只能由人耳确认，自动化只验证到 WAV 数据性质与 `AVAudioPlayer` 启动成功日志；悬停/按压过渡动效与深色桌面下的玻璃观感未逐一录屏核对；设置 sheet 的截图工具输出有缩放/白边伪影，设置面板视觉以 AX 树核对；减少动态效果与 VoiceOver 未在本轮增量上重测。

### 未验证与已知限制

- 签名与公证：没有 Apple Developer Program 会员资格、Developer ID Application 证书与 Team ID，未使用 Developer ID 签名、公证或装订。R03 未通过；按所有者 2026-12-14 决定以 ad-hoc 签名发布 `v0.1.0`，其他 Mac 首次打开需右键打开或移除隔离属性，Gatekeeper 会提示未验证开发者。
- 角色素材：未取得权利人授权，所有者 2026-12-14 决定直接随 `v0.1.0` 分发，见 [NOTICE.md](../../NOTICE.md)。
- 真实工作日验证（R04）未进行；现有证据来自自动化测试与隔离数据下的实机验证。
- 跨机器未验证：仅在当前 macOS 27.0.1 arm64 本机运行，未在 macOS 14、Intel 或其他机器上运行；通知权限请求与拒绝说明、锁屏/屏保兜底、睡眠唤醒、登录项（SMAppService）与系统时钟变更未做完整实机自动化验证，相关逻辑由单元测试覆盖。
- 提醒音效听感：五种提示音只在数据层与播放器启动日志上验证，未做人耳可听性或音色验收；悬停/按压过渡与深色桌面下的液态玻璃观感未逐帧取证。

## 2. 五阶段开发与验收计划

阶段划分沿用 PRD 第 6 节。每阶段完成条件是：相关自动测试通过，`bash verify/check-repo.sh` 通过，退出标准有可复查证据并写入阶段记录。阶段通过只对本阶段范围有效，不代表首版完成。用例编号在第 3 节定义。

### 阶段 1 规划、数据存储、历史记录

交付：按 `docs/planning/01-architecture-and-data.md` 建立 SwiftPM 包（可执行目标 DayCue 与库目标，测试用工具链自带 Swift Testing），任务与每日计划模型、按日 JSON 本地存储、校验规则、历史按日期查询，以及一个最小可运行入口或调试界面用于验证存取。最终界面留到阶段 4，涉及系统能力的验收一律用组装后的 `DayCue.app` 运行。

退出标准：能保存、编辑、删除、查询计划；重启后数据不丢失；校验规则与持久化有自动测试。

验收框：
- [ ] D01 至 D04 通过：空名称、时间顺序、重叠与相接边界、保存全有或全无。
- [ ] D05、D06 通过：状态枚举不含未确认，保存后重启数据不丢失、不重复。
- [ ] B08、B09、B13 通过：历史按日期查询，状态修正立即持久化，次日无需归档仍可查前一日记录。
- [ ] 手工重启一次，计划、时段与状态保持一致。

### 阶段 2 后台调度、基础提醒、状态记录及异常恢复

交付：可注入时钟的调度器，事件 ID 与触发前去重记录；提醒展示层（阶段 2 允许开发级轻量界面，不做最终动画）；开始提醒、结束前 5 分钟收尾、结束三选一状态确认、相邻任务合并、最后一项确认、忽略保持未确认；启动与睡眠唤醒恢复；通知权限拒绝处理；退出警告、登录项、暂停恢复、菜单栏基础入口。

退出标准：真实时间到点触发正确；连续任务不重复提醒；睡眠唤醒后正常恢复；通知权限被拒绝时说明影响且仍可保存。

验收框：
- [ ] B01 至 B07、B11、B12、B14 通过。
- [ ] P01 至 P04 通过并留存录屏：首次授权、拒绝说明、降级行为、登录项未批准提示。
- [ ] I01 至 I06 通过：真实到点、重启、睡眠唤醒、登录启动、跨天边界、删除或改时后旧事件取消。
- [ ] O01、O04 有实机录屏：菜单栏四项与退出警告。
- [ ] E01、E03、E05 通过，时钟变更的实际行为记录为已知限制或修复项。

### 阶段 3 全屏艺术动画及角色接入

交付：按 `docs/planning/02-interface-design-motion.md` 实现全屏提醒窗口（不抢焦点的 nonactivating 面板）、程序化动画与角色预设动作，显示任务名称与时间段；默认约 3 秒自动退场，可点击关闭；减少动态效果时改为静态卡片；锁屏、屏保、显示器休眠期间不显示也不补播，收尾与结束事件在通知授权时走系统本地通知兜底，解锁后最多一张恢复卡；状态确认使用独立的非阻塞轻提示，不要求在 3 秒内选择。

退出标准：动画完整可播放并自动退场；状态确认不阻塞工作；正在输入的内容不丢失；无静态占位内容。

验收框：
- [ ] B10、O02、O03、O06 通过并实机录屏：3 秒退场计时、提前关闭、不抢焦点、减少动态效果。
- [ ] E02、E04、P03 通过并实机录屏：系统限制降级、输入中到达提醒、权限被拒绝时的行为。
- [ ] 角色素材：所有者 2026-12-14 决定直接使用设计稿角色素材并随 `v0.1.0` 分发，未取得权利人授权，记录于 [NOTICE.md](../../NOTICE.md)。

### 阶段 4 UI、品牌及安装界面

交付：最终今日计划页（单列、保存为唯一主操作、键盘可完成、清晰错误提示）、历史页（按日期、无统计图表）、菜单栏低调图标；`scripts/build-app.sh` 组装 `DayCue.app`；`Info.plist`；由 [design/06-app-icon.png](../../design/06-app-icon.png) 生成 `AppIcon.icns`；由 [design/05-installer-dmg.png](../../design/05-installer-dmg.png) 提炼 DMG 背景与窗口布局脚本；README 预览图替换为实机截图或保持明确标注为设计稿。

退出标准：实际界面符合 PRD 第 5 节，无乱码、遮挡和多余功能；本地可构建并启动 `.app`；DMG 可挂载并显示 DayCue 与 Applications 拖拽布局。

验收框：
- [ ] O05、B08、B09 的界面流程通过并录屏。
- [ ] 今日页与历史页不含 PRD 之外元素：侧栏、任务库、专注统计、数据回顾、标签管理、今日重点、快捷操作、当日笔记、周/月视图、搜索均不出现。
- [ ] 中文界面无乱码，图标在 16 至 512 尺寸可辨认。
- [ ] DMG 窗口布局完成；按所有者决定，背景沿用设计稿的角色与品牌元素并去掉「进度复盘」文案与版本号角标，不再有未授权限制。
- [ ] README 与 design/README.md 对设计稿和实机截图的标注一致。

### 阶段 5 实机回归及 DMG 打包

交付：安装版全矩阵回归记录；DMG（本机无签名条件时按所有者 2026-12-14 决定以 ad-hoc 签名发布并明确标注未公证）；实机演示视频；一个真实工作日运行记录；`CHANGELOG.md` 与 v0.1.0 Release Notes。

退出标准：F01 至 F08 在安装版全部通过；无开发工具、断网环境可安装并运行；完成一个真实工作日：早上保存计划后不再打开主窗口，全天提醒与记录完整，晚间历史准确。

实际状态（2026-12-14）：实机回归与演示视频已完成，`v0.1.0` 以 ad-hoc 签名发布；公证与真实工作日验证未完成，R03、R04 未通过。

验收框：
- [ ] R01 通过：断网、无开发工具账户安装并启动。
- [ ] R02 通过：第 3 节 D、B、P、I、O、E 全部用例在安装版复跑并逐项记录结果与日期。
- [ ] R03 通过：签名公证 DMG 离线通过 Gatekeeper；未签名构建不公开发布（未完成，所有者决定 ad-hoc 发布）。
- [ ] R04 通过：真实工作日记录（日期、计划、实际提醒时间、状态、偏差）归档（未进行）。
- [ ] 实机演示视频符合第 6 节要求，标注版本与录制日期。

### F01 至 F08 与用例映射

| 功能 | 主要用例 | 首次可执行阶段 | 必须实机录屏的阶段 |
| --- | --- | --- | --- |
| F01 每日规划 | D01 至 D04，B01，O05 | 1 | 4，5 |
| F02 后台调度 | B01，B14，B12，O01，O04，I05，P04 | 2 | 2，4，5 |
| F03 开始提醒 | B10，O02，O03，O06，I01 | 3 | 3，5 |
| F04 收尾提醒 | B02，B03 | 2 | 2，5 |
| F05 状态记录 | B04 至 B07，B11 | 2 | 2，5 |
| F06 历史记录 | B08，B09，B13，D05，D06 | 1 | 2，4，5 |
| F07 异常恢复 | P01 至 P03，I02 至 I04，E01 至 E04 | 2 | 2，3，5 |
| F08 菜单栏入口 | O01，B12，B14 | 2 | 2，4，5 |

## 3. 验证矩阵

阶段列是该用例首次必须通过的阶段，阶段 5 全部复跑。录屏列列出必须留存实机录屏或截图的阶段，标「无」的以自动测试日志和阶段 5 抽查记录为证据。测试录屏与真实工作日原始记录存本地验收目录（如 `.audit/evidence/`），不提交仓库，发布用演示片单独按第 6 节处理。

| 层级 | ID | 场景与期望结果 | 阶段 | 实机录屏 |
| --- | --- | --- | --- | --- |
| 数据 | D01 | 空任务名或纯空格：拒绝保存，提示定位到该任务 | 1 | 4，5 |
| 数据 | D02 | 结束时间等于或早于开始时间：拒绝保存并提示 | 1 | 4，5 |
| 数据 | D03 | 重叠时间段拒绝保存，如 09:00-10:00 与 09:59-11:00；相接边界 09:00-10:00 与 10:00-11:00 允许保存 | 1 | 4，5 |
| 数据 | D04 | 保存全有或全无：任一条无效则整日计划不写入，原计划保持不变 | 1 | 无 |
| 数据 | D05 | 状态只有已完成、未完成、跳过；未确认不是可选项，不能由时间经过推导 | 1 | 无 |
| 数据 | D06 | 保存后重启：计划、时段、状态、修正记录不丢失、不重复 | 1 | 2，5 |
| 业务 | B01 | 保存计划即启动调度；编辑或删除任务后旧时间不再触发，新时间触发一次 | 2 | 2，5 |
| 业务 | B02 | 结束前 5 分钟发一次轻量收尾提醒，不使用全屏 | 2 | 2，5 |
| 业务 | B03 | 不足 5 分钟任务（如 10:00-10:03）：不发收尾提醒，开始与结束各一次，不重复；5 分钟整边界按 02 规划不发送，实机确认 | 2 | 2，5 |
| 业务 | B04 | 相邻任务合并：A 结束确认与 B 开始提醒合并展示，一次点击记录 A 状态 | 2 | 2，5 |
| 业务 | B05 | 最后一项任务结束仍提供确认入口 | 2 | 2，5 |
| 业务 | B06 | 忽略提示：保持未确认，不自动完成，不催促补填 | 2 | 2，5 |
| 业务 | B07 | 已完成、未完成、跳过点击一次即保存并立即持久化 | 2 | 2，5 |
| 业务 | B08 | 历史按日期查询，区分计划时段、已确认状态与未确认状态 | 1 | 4，5 |
| 业务 | B09 | 历史页自愿修正状态，点击后立即持久化，重启仍为修正值 | 1 | 4，5 |
| 业务 | B10 | 开始提醒默认约 3 秒自动退场，不要求确认 | 3 | 3，5 |
| 业务 | B11 | 状态确认轻提示默认约 8 秒自动关闭，超时等同忽略，时长以实机为准 | 2 | 2，3，5 |
| 业务 | B12 | 暂停期间不弹任何提醒；恢复后只触发未来事件，不补弹暂停期间过期事件 | 2 | 2，5 |
| 业务 | B13 | 无需手动归档：次日打开仍可按日期查询前一日计划与状态，未确认保持未确认 | 1 | 5 |
| 业务 | B14 | 关闭主窗口后继续驻留并按时提醒，菜单栏可重新打开主窗口 | 2 | 2，5 |
| 权限 | P01 | 首次成功保存计划后请求通知权限（只申请 alert，不申请 badge），授权后锁屏期间到期的收尾与结束事件以系统本地通知兜底 | 2 | 2，5 |
| 权限 | P02 | 通知权限被拒绝：今天页与设置页说明影响（仅锁屏兜底通知缺失，其余提醒与保存不受影响），仍允许保存计划 | 2 | 2，5 |
| 权限 | P03 | 权限被拒绝后锁屏兜底事件按抑制处理，解锁后按恢复卡规则处理，不静默失败；在系统设置重新开启后下次激活生效 | 2 | 3，5 |
| 权限 | P04 | 登录项在系统设置中待批准或被拒绝时给出状态说明，不假装已开启 | 2 | 2，5 |
| 集成 | I01 | 真实墙钟到点触发开始提醒，记录实际触发与计划时间偏差 | 2 | 2，5 |
| 集成 | I02 | 应用重启恢复调度：未来事件按原时间触发一次 | 2 | 5 |
| 集成 | I03 | 重启或强退期间错过的提醒：启动时不集中补弹，同一事件不重复 | 2 | 5 |
| 集成 | I04 | 睡眠跨过提醒点后唤醒：不集中补弹、不重复，进行中的任务最多出现一张非全屏恢复卡，下一事件正常触发 | 2 | 2，5 |
| 集成 | I05 | 登录自动启动开启后重新登录自动运行并提醒，关闭后不启动；从应用程序目录运行，ad-hoc 签名下是否可用待实机验证 | 2 | 2，5 |
| 集成 | I06 | 跨天边界：23:59 结束与次日 00:00 开始附近任务的提醒与历史归属日期正确，无重复或缺失 | 2 | 无 |
| 操作 | O01 | 菜单栏模板图标点击后弹出紧凑卡片，显示当天离当前时间最近的至多 4 项任务（含空状态与当前任务高亮），底部提供打开今日计划、历史记录、暂停或恢复提醒、退出四个按钮，无数字徽章与倒计时 | 2 | 2，4，5 |
| 操作 | O02 | 全屏提醒可点击关闭入口提前关闭，不强制确认，不出现开始或稍后按钮 | 3 | 3，5 |
| 操作 | O03 | 开始提醒不抢键盘焦点：在 TextEdit 连续输入时到达并退场，输入与焦点保持 | 3 | 3，5 |
| 操作 | O04 | 当天有已保存计划、未暂停且还有未触发事件时，退出弹出提醒将停止的警告并可取消；否则直接退出 | 2 | 2，5 |
| 操作 | O05 | 今日计划键盘可完成输入与编辑，保存为唯一主操作，错误提示定位到具体任务 | 4 | 4，5 |
| 操作 | O06 | 开启系统减少动态效果时改为屏幕中央 720×420 静态卡片，保留任务名、时间段与静态角色，0.2 秒淡入淡出，仍 3 秒自动关闭且可点击关闭 | 3 | 3，5 |
| 异常 | E01 | 手动调整系统时钟或切换时区：前跳时过期事件抑制，回拨时已触发事件不重复，未记录事件按新时间重排，不崩溃；实际行为记录为已知限制 | 2 | 2，5 |
| 异常 | E02 | 其他应用全屏时开始提醒仍按时展示且不抢焦点；锁屏、屏保或显示器休眠期间到期的开始事件不显示也不补播，收尾与结束事件按授权走系统通知或抑制，解锁后不集中补弹 | 3 | 3，5 |
| 异常 | E03 | 强制退出后重新打开：已保存数据完整，过期提醒不补弹，未来事件继续调度 | 2 | 5 |
| 异常 | E04 | 提醒展示期间正在输入或处于全屏工作：不丢失输入、不阻塞状态确认，退场后现场保持 | 3 | 3，5 |
| 异常 | E05 | 短时间内连续编辑、保存、删除计划：最终调度与最后保存版本一致，无幽灵提醒 | 2 | 无 |
| 回归 | R01 | 从 DMG 安装到无开发工具、断网的全新账户：可启动，不依赖开发环境与网络 | 5 | 5 |
| 回归 | R02 | 上表 D、B、P、I、O、E 全部用例在安装版复跑，逐项记录通过与失败 | 5 | 5 |
| 回归 | R03 | 签名公证 DMG 离线通过 Gatekeeper 评估；未签名构建不发布 | 5 | 5 |
| 回归 | R04 | 真实工作日：早上保存后不打开主窗口，全天提醒与记录完整，晚间历史准确，偏差记录在案 | 5 | 5 |

## 4. 构建与打包方案

### 无 Xcode 路径（当前环境可用的构建方式）

- 工程形态（已实现）：SwiftPM 包，目标为库 `DayCueDomain`、`DayCueStore`、`DayCueScheduler`、`DayCuePresentation`、`DayCueUI`，可执行目标 `DayCue`，测试目标 `DayCueDomainTests`、`DayCueStoreTests`、`DayCueSchedulerTests`、`DayCuePresentationTests`（Swift Testing）；不使用 `.xcodeproj`、`.xcassets` 与 actool。命令为 `swift build` 与 `swift test`。`scripts/build-app.sh` 用 `swift build -c release --arch arm64 --arch x86_64` 构建 universal 二进制，本机已验证成功。
- 组装脚本：`scripts/build-app.sh` 把构建产物组装为 `dist/DayCue.app`：
  - `Contents/MacOS/DayCue`：universal 可执行文件。
  - `Contents/Info.plist`（实际键值）：`CFBundleIdentifier` 为 `com.daycue.app`；`CFBundleName` 与 `CFBundleDisplayName` 为 `DayCue`；`CFBundleExecutable` 为 `DayCue`；`CFBundlePackageType` 为 `APPL`；`CFBundleShortVersionString` 为 `0.1.0`；`CFBundleVersion` 为 `1`；`CFBundleIconFile` 为 `AppIcon`；`LSMinimumSystemVersion` 为 `14.0`；`LSApplicationCategoryType` 为 `public.app-category.productivity`；`CFBundleDevelopmentRegion` 为 `zh_CN`；`NSHighResolutionCapable` 为 `true`；`NSHumanReadableCopyright` 为 `Copyright © 2026 lora-sys. MIT License.`；`NSPrincipalClass` 为 `NSApplication`。
  - `Contents/Resources/AppIcon.icns`：`scripts/prepare-assets.swift` 从 [design/06-app-icon.png](../../design/06-app-icon.png) 派生透明圆角母版，再由 `iconutil` 生成各尺寸的 `icns`。
  - `Contents/Resources/Characters/`：由 `scripts/prepare-assets.swift` 从 [design/04-character-kurisu.png](../../design/04-character-kurisu.png) 派生的 5 张姿态立绘与 12 张表情图。
  - 本地 ad-hoc 签名：`codesign --force --sign - --timestamp=none dist/DayCue.app`；`codesign --verify --deep --strict` 通过。ad-hoc 签名只用于本地开发，每次构建哈希变化，通知权限与登录项注册是否随重建重置未验证。
- 备选：若 Command Line Tools 缺少所需 SDK 框架、资源编译或运行异常，安装完整 Xcode，执行 `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`，改用 `xcodebuild archive` 与 Developer ID 导出。本机未遇到该情况。

### 分发路径（Developer ID、公证、DMG）

以下签名与公证命令未在真实证书与账号下运行，标记为未验证，直到证书与 Team ID 就绪；本机 `v0.1.0` 按所有者决定走 ad-hoc 路径。

- 前置：加入 Apple Developer Program；创建并安装 Developer ID Application 证书；`security find-identity -v -p codesigning` 至少显示 1 个有效身份。用 App Store Connect API Key 或 App 专用密码保存公证凭据：`xcrun notarytool store-credentials daycue-notary --apple-id <apple-id> --team-id <team-id> --password <app-specific-password>`。
- 签名应用：`codesign --force --options runtime --timestamp --sign "Developer ID Application: <姓名或团队> (<TEAMID>)" dist/DayCue.app`。启用 hardened runtime，不使用 `--deep`；除确有需要外不添加 entitlements，非 Mac App Store 分发不强制开启 App Sandbox。
- 校验应用：`codesign --verify --strict --verbose=2 dist/DayCue.app` 与 `spctl -a -vv --type execute dist/DayCue.app`。
- DMG 布局（已实现于 `scripts/build-dmg.sh`）：窗口内容区 768×512pt，背景图 `build/dmg-background.png` 由 `scripts/make-dmg-background.swift` 生成 1536×960 并写入 144 DPI 的 HiDPI 版本，沿用设计稿的角色与品牌元素，不含版本号角标，标签语为「专注当下 · 高效规划 · 状态记录」，底部三条卖点为「每日计划」「按时提醒」「状态记录」；`DayCue.app` 位于 (249, 222)，Applications 符号链接位于 (515, 222)，底部提示条为「拖动 DayCue 到 Applications 完成安装」。背景布局在关闭所有 Finder 窗口后通过 Finder AppleScript 写入 `.DS_Store`，并校验 `.DS_Store` 含 `backgroundImageAlias`；若系统 Finder 设置「偏好以标签页打开文稿」为「始终」且用户先打开了其他 Finder 窗口，Finder 仍可能把 DMG 开成标签页导致背景显示异常，属于系统行为。最终镜像 `dist/DayCue-v0.1.0-macOS-universal.dmg` 由 `hdiutil convert` 转为 UDZO，并生成 `.sha256`。
- 离线验证：安装流程已在隔离数据下用 computer-use 工具走通（挂载 DMG、拖拽安装到 `/Applications/DayCue.app`、启动、验证版本 0.1.0 (1)、universal 与 ad-hoc 签名）。未在关闭 Wi-Fi 的独立机器或全新账户上验证；ad-hoc 签名镜像的 `spctl` 评估不会通过，属于已知限制。

### 版本与发布说明

- `v0.1.0-init` 初始化基线未单独发布 tag 或 Release，包含在 `v0.1.0` 的首次提交中。
- `v0.1.0` 已于 2026-12-14 发布，附件为 `DayCue-v0.1.0-macOS-universal.dmg`、对应 `.sha256` 与演示视频 `daycue-v0.1.0-demo.mp4`。该构建为 ad-hoc 签名，未公证、未装订，未做真实工作日验证；Release Notes 如实标注。语义化版本，破坏性变更才升主版本。
- 变更记录沿用 [CHANGELOG.md](../../CHANGELOG.md) 的 Keep a Changelog 结构，每版含 Added、Changed、Known limitations；Release Notes 单列已验证、未验证或已知限制、签名与公证状态、素材说明，不把计划写成成果。

## 5. GitHub 仓库与开源合规

- 仓库：`lora-sys/daycue`，公开，默认分支 `main`，随 `v0.1.0` 首次推送发布。
- 许可证：[LICENSE](../../LICENSE) 为 MIT，覆盖代码与文档，版权人 `lora-sys`。[NOTICE.md](../../NOTICE.md) 声明 `design/` 及由其派生的角色图、应用图标与安装背景不在 MIT 范围，载明牧濑红莉栖（Steins;Gate 0）权利归属，并记录所有者 2026-12-14 决定直接随 `v0.1.0` 分发的决定；该决定不构成权利人授权，也不得对外声称已获授权。
- 公开前门禁记录：所有者 2026-12-14 明确指示将 `design/` 素材做到应用里并随 `v0.1.0` 分发；README、NOTICE、design/README 与 Release Notes 均如实标注。不得再引入其他未获授权的第三方素材。
- README 保持极简结构：[README.md](../../README.md) 居中展示应用图标、标题与 Simple Icons 徽标（repo-check、Swift 6、macOS 14+、Release v0.1.0、MIT），随后是内嵌可播放的演示视频（GitHub user-attachments，无封面图）、功能点（F01 至 F08 摘要与不做范围）、开源许可证（MIT 与 NOTICE）、如何贡献（PRD、AGENTS、Issue、检查脚本）；不再保留版本与安装提示块、项目介绍、命名说明和预览图集。
- 贡献与流程：沿用 [CONTRIBUTING.md](../../CONTRIBUTING.md)、[AGENTS.md](../../AGENTS.md) 与 [DayCue_PRD.md](../../DayCue_PRD.md)。构建与测试命令为 `swift build`、`swift test`、`bash verify/check-repo.sh`；行为变更须附测试或实机证据；不改变 PRD 范围（超出 F01 至 F08 先开 Issue）；小步提交；不提交密钥、本地数据、`.audit/`、构建产物、`.dmg` 与未授权素材。PR 描述写清改了什么、如何验证、哪些未验证。
- CI：[.github/workflows/repo-check.yml](../../.github/workflows/repo-check.yml) 在 ubuntu-latest 运行 `bash verify/check-repo.sh`，检查必需文件与本地 Markdown 链接；2026-12-14 随首次推送实际运行两次并成功（`main` push 与 `v0.1.0` tag push）。未添加 macOS runner（公开仓库标准 runner 的免费政策以 GitHub 当前条款为准，未核实）；`main` 分支保护未开启。
- `v0.1.0` 发布附件：GitHub 自动源码归档（tar.gz 与 zip）、`DayCue-v0.1.0-macOS-universal.dmg`、`DayCue-v0.1.0-macOS-universal.dmg.sha256` 与 `daycue-v0.1.0-demo.mp4`。

## 6. Demo 视频方案

- 当前版本：`docs/demo/daycue-v0.1.0-demo.mp4`（10.0 秒，1280×800，30fps，480,221 字节，SHA-256 `b6ef1d8e1303f8d174eebbd171aacbaca2d938a89f39db985b29b2f108f3c027`），详见 [docs/demo/README.md](../demo/README.md)。5 张画面卡片从空状态真实界面直接开始、不设标题封面与结尾卡，依次覆盖今日计划空状态、添加任务、保存并调度、全屏开始提醒、状态与历史；视频由安装后的 `v0.1.0` 在隔离数据下通过 computer-use 截图（真实主窗口，含 `flow-empty.png`、`flow-add.png`、`today.png`、`history.png`）、同一构建的离屏渲染预览（`reminder-landscape.png`；全屏提醒面板位于 layer 999 且当前环境未向终端授予屏幕录制权限，无法连续捕获像素）与字幕合成，不是连续屏幕录制；画面内不叠加验证、调试或合成说明文字，合成方式在 README、docs/demo/README.md 与 Release Notes 标注。
- 早期规划中基于设计稿生成的概念视频 `daycue-concept-demo.mp4` 未包含在仓库与 Release 中，相关引用已移除。
- 重录规则（保留）：对象必须是从 DMG 安装的发布构建，画面显示真实菜单栏与系统时间；用真实时间跑短间隔任务；若调整系统时钟或使用测试时钟加速，画面或字幕必须标注；等待段可标注倍速，其余不做后期拼接替换界面，不遮挡失败；录制前清空测试数据、断网、隐藏个人信息。
- 存放与引用：存 `docs/demo/`，README 以 GitHub user-attachments 链接内嵌播放（无封面图，不使用会被 GitHub 剥离的 `<video>` 标签），并链接 [docs/demo/README.md](../demo/README.md) 标注版本号、录制日期与合成方式；同名文件作为 `v0.1.0` Release 附件上传。若文件过大或受分发限制，仓库只保留脚本与 Release 链接。

## 7. 发布检查清单

### 推送前

- [x] `bash verify/check-repo.sh` 通过，必需文件齐全，本地链接与图片均可解析（含 README 指向的 `docs/demo/README.md` 与仓库内演示视频素材）。
- [x] [LICENSE](../../LICENSE)、[NOTICE.md](../../NOTICE.md)、[CONTRIBUTING.md](../../CONTRIBUTING.md)、[CHANGELOG.md](../../CHANGELOG.md)、[README.md](../../README.md) 的版本号、日期、范围与未包含项一致。
- [x] 公开前门禁已由项目所有者确认并留痕：仓库公开；`design/` 素材按所有者 2026-12-14 决定随仓库与 `v0.1.0` 分发，记录于 NOTICE.md。
- [x] 无密钥与本地数据：`git status` 不含 `.audit/`、`.build/`、`build/`、`dist/`、`.dmg`、个人计划数据、录屏草稿、凭据；提交前搜索 token、password、secret、api key 等关键词无命中。
- [x] 只按显式路径暂存预期文件，不用 `git add -A`；每个提交只做一件事。
- [x] tag 名与 CHANGELOG 一致，`v0.1.0` 指向发布提交（`a4ab4b3`），分支为 `main`。

### 推送后

- [x] `https://github.com/lora-sys/daycue` 可访问，默认分支 `main`，可见性为公开（`gh api repos/lora-sys/daycue` 确认 `private: false`）。
- [x] tag `v0.1.0` 存在且指向预期提交；Release `v0.1.0` 附件为源码归档、`DayCue-v0.1.0-macOS-universal.dmg`（5,273,338 字节）、对应 `.sha256` 与 `daycue-v0.1.0-demo.mp4`（2026-12-14 更新为 10.0 秒流程版，480,221 字节，SHA-256 `b6ef1d8e1303f8d174eebbd171aacbaca2d938a89f39db985b29b2f108f3c027`）；`gh release view` 记录的 DMG 摘要与本地 SHA-256 一致。
- [x] README 在 GitHub 页面渲染后目视复核通过（2026-12-14，提交 `22a2e6e`）：图标、标题与 5 个 Simple Icons 徽标（repo-check、Swift 6、macOS 14+、v0.1.0、License MIT）单行居中，新的 GitHub user-attachments 视频以展开的 `<details open>` 与 `<video controls>` 内嵌，浏览器实测可直接播放（10 秒，1280×800，进度显示 0:06 / 0:10，提醒画面内无说明或调试文字）；页面不含版本与安装提示块、项目介绍、封面图、预览图集与验证或调试文字，`gh api /markdown` 预览同样渲染为 `<video>`。
- [x] 全新目录克隆后 `bash verify/check-repo.sh` 通过（提交 `22a2e6e`，20 个必需文件、110 个本地链接目标；克隆内演示视频 SHA-256 `b6ef1d8e1303f8d174eebbd171aacbaca2d938a89f39db985b29b2f108f3c027` 与仓库一致，`docs/assets/` 仅保留当前演示用到的 5 张图片）；断开网络后重跑未单独验证（脚本只使用 bash 与 python3 标准库，无网络调用）。
- [x] Actions 的 repo-check 运行成功：`main` push run 49311580588、`v0.1.0` tag push run 49311660400；README 重写推送 run 49315913019（`3ab1b00`）与 run 49316080552（`599c25f`）成功；演示视频与清理推送 run 49318463730（`6ef0590`）、run 49318778785（`d014774`）与 run 49319575485（`22a2e6e`）成功，后续文档提交由同一工作流检查；tag SHA、Release URL 与未验证项已写入交接记录，不提交进仓库。

### 回滚

- 文档或说明错误且无敏感内容：用后续小提交修正，同步更新 Release Notes 与 CHANGELOG，不改写已推送历史。
- 误公开受限素材或密钥：立即把仓库设为私有，删除相关 Release 附件与文件并提交移除；密钥泄露按轮换处理，不能只删提交；在交接记录说明影响范围。远程写操作须经项目所有者授权。
- Release 或 tag 误发：优先发布更正说明并用新 tag 重发；只有确认无外部引用且经授权时才删除远程 tag 与 Release。
- `v0.1.0` 发布后发现阻塞缺陷（Gatekeeper 拦截、数据丢失、提醒缺失）：撤回 Release 或标为 pre-release，修复后发新补丁版本，不复用已撤回的 tag。

## 8. 风险与开放决策（最终状态）

| 事项 | 现状 | 影响 |
| --- | --- | --- |
| Xcode 与完整 SDK | 仅有 Command Line Tools；`swift build`、`swift test` 与脚本组装均可用 | 无阻塞 |
| Apple Developer 账号与证书 | 0 个签名身份；按所有者决定使用 ad-hoc 签名 | 未公证；其他 Mac 首次打开需右键打开或移除隔离属性；R03 未通过 |
| 公证流程 | `notarytool`、`stapler` 存在但未运行 | 同上；对外正式分发前需补齐 |
| 角色素材 | 所有者 2026-12-14 决定随 `v0.1.0` 分发，未取得权利人授权 | 见 [NOTICE.md](../../NOTICE.md) |
| 目标 macOS 版本 | macOS 14，本机为 27.0.1 | 未在 macOS 14 实机验证 |
| Demo 真实性表述 | 演示视频为 computer-use 截图、离屏预览与字幕合成，非连续录屏 | README、docs 与 Release 均标注 |
| 分支保护与 CI | 仅 ubuntu 链接检查；无 macOS runner | 单人阶段只保留 repo-check |
| PRD 与设计稿范围差异 | 侧栏、今日重点、快捷操作、当日笔记、周/月视图、搜索均未实现 | 以 PRD 为准 |
| 系统全屏与焦点限制 | 全屏提醒面板 L999、不激活，不抢焦点已验证；锁屏、屏保、独占全屏应用场景未完整实测 | 列为已知限制 |
| 常驻形态、数据位置与沙盒 | 按日 JSON、`~/Library/Application Support/DayCue/`、不启用沙盒 | 可用 `DAYCUE_DATA_DIR` 覆盖数据目录 |
| 真实工作日验证 | 未进行 | R04 未通过；现有证据来自自动化测试与隔离数据实机验证 |
