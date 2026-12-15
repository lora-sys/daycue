---
doc_type: markdown
id: PLAN-ARCHITECTURE-DATA
owner: lora-sys
status: active
---

# DayCue V0.1 架构与数据规划

状态：已按本文实现并交付 `v0.1.0`（2026-12-14），交付结论与未验证项见 [总体规划](00-master-plan.md)。需求依据 [DayCue_PRD.md](../../DayCue_PRD.md)（版本 2.0）第 3 至 6 节与 F01 至 F08。界面取舍参考 [01-today-plan.png](../../design/01-today-plan.png) 与 [02-history.png](../../design/02-history.png)，冲突时以 PRD 为准。

## 1. 技术栈建议与取舍

应用形态：Swift 6 语言模式，SwiftUI 负责主窗口，AppKit 负责提醒面板、菜单栏和应用生命周期。目录按 SwiftPM 多 target 组织，无第三方依赖。

为什么不用 Xcode 工程：本机只有 Command Line Tools，`xcodebuild` 不可用，工具链为 Swift 6.4.2、目标 arm64-apple-macosx27.0.0，系统为 macOS 27.0.1。构建走 `swift build`，再由脚本把可执行文件、Info.plist、图标和角色资源组装成 `DayCue.app`，签名用 `codesign`，DMG 用 `hdiutil`（阶段 5）。不能用 `.xcodeproj`、`.xcassets` 和 actool。Swift Testing 随工具链提供（plugins 目录有 `libTestingMacros.dylib`），测试不依赖 XCTest 工程。

必须以 .app 形式运行：`UNUserNotificationCenter` 和 `SMAppService` 需要有效 bundle identifier 与 Info.plist。裸二进制 `swift run` 只用于早期逻辑调试，通知与登录项在 `Bundle.main.bundleIdentifier == nil` 时整体跳过，不做断言。

范围取舍：设计稿侧栏里的任务库、专注统计、数据回顾、标签管理、当日笔记，今日页的重点清单、快捷操作和日期切换，以及历史页的搜索、周/月视图和备注，都不在 PRD F01 至 F08 内，V0.1 不做。主导航只有今日计划与历史记录。设置只保留：登录时自动启动、提醒暂停状态、提醒音效开关与试听、系统通知权限状态与数据目录入口。历史页只提供按日期查看和状态修正，不提供历史计划的时间编辑。所有者 2026-12-15 额外授权两项增量：提醒音效与暖调液态玻璃界面打磨，均不引入网络或新数据源。

持久化对比与推荐：

| 方案 | 优点 | 代价 | 结论 |
| --- | --- | --- | --- |
| SwiftData | 与 SwiftUI 集成紧，模型即代码 | 依赖 `@Model` 宏插件，本机 CLT 工具链只有 Observation、Swift 和 Testing 宏插件，没有 SwiftData 宏插件，当前环境编不过；迁移与损坏排查不透明 | 不推荐 |
| SQLite（系统 libsqlite3 或 GRDB） | 事务强，适合跨日查询 | GRDB 要拉外部依赖；裸 C API 要自写映射；V0.1 没有跨日查询和统计 | 所有者坚持数据库时选系统 SQLite，不引 GRDB |
| 按日 JSON 文件 | 零依赖，查询一天就是读一个文件，原子写简单，格式可读可手工修复 | 没有跨日查询，每次保存重写整日文件；单日几十条任务时开销可忽略 | 推荐 |

所有者最终选定按日 JSON，已实现于 `DayCueStore`（总体规划 Q2）；若日后改选数据库，Domain 与 Scheduler 不受影响，只替换 Store。

macOS 目标版本：`macOS 14`（Sonoma），已由所有者确认（总体规划 Q1）。用到的 API 下限：SMAppService 为 13，`@Observable` 为 14，UNUserNotificationCenter 与 non-activating NSPanel 更低。本机 27.0.1 可实测，部署目标只限制可用 API，不限制构建 SDK。

## 2. 数据模型与不变量

数据根目录：`~/Library/Application Support/DayCue/`，不启用 App Sandbox（V0.1 走 DMG 直发）。目录内容：

- `plans/YYYY-MM-DD.json`：某一天的计划与状态。
- `events/YYYY-MM-DD.json`：某一天已触发或已抑制的调度事件记录，用于去重。
- `settings.json`：全局设置。
- `.lock`：单实例锁，防止两个进程同时调度导致重复提醒。

实体字段：

- `DailyPlan`：`schemaVersion`（Int，当前 1）、`date`（本地日历日 `YYYY-MM-DD`）、`tasks`（[Task]）、`savedAt`（ISO8601 UTC）。
- `Task`：`id`（UUID，编辑期间保持稳定）、`title`（String）、`startMinute`（Int，0 至 1439）、`endMinute`（Int，1 至 1440）、`status`（pending / completed / incomplete / skipped）、`confirmedAt`（Date?，未确认时为 nil）、`createdAt`、`updatedAt`。
- `EventRecord`：`key`（见第 4 节）、`kind`（start / prewrap / end / resume）、`taskID`、`date`、`anchorMinute`、`scheduledAt`、`state`（fired / suppressed）、`recordedAt`、`reason`（stale / paused / locked / 空）。
- `Settings`：`schemaVersion`、`remindersPaused`（Bool）、`notificationPermissionAsked`（Bool）、`soundEnabled`（Bool，默认 true；旧文件或旧测试数据缺少该字段时按 true 解码，不视为损坏）。登录项状态不落盘，每次向 SMAppService 实时查询。

时间表示：任务时间存本地日历日的分钟数，不存 epoch 或 UTC 时刻。用户约定的是墙上时间，夏令时、时区变化后按本地日历重新解析为绝对时刻。提醒精度到分钟，秒固定为 0，不保存秒。任务不能跨午夜，`endMinute` 允许 1440 表示 24:00。是否允许秒级精度由所有者决定，默认不需要。

校验规则（F01，整日校验，全有或全无）：

- 标题去除首尾空白后非空，长度不超过 120。
- 满足 `0 <= startMinute < endMinute <= 1440`。
- 区间按半开区间 `[start, end)` 判断重叠：`a.start < b.end && b.start < a.end` 才算重叠；`a.end == b.start` 相邻合法，这是相邻任务合并提醒的前提。
- 单日任务上限 64 条，仅作防御。
- 任一条不通过则不写文件，编辑区保留草稿并在对应行内标出错误；全部通过才原子写入整日文件，随后通知调度器重载。

状态语义与不变量：

- 落盘状态只有四个值。界面上的 未开始、进行中、待确认、已完成、未完成、跳过 是 `status` 加当前时间推导的显示态，不落盘。
- 时间经过、关闭全屏、关闭或忽略状态提示、应用退出、睡眠唤醒都不得写入 `completed` 或其他状态；只有点击状态按钮或历史页修正才会写 `status` 与 `confirmedAt`。
- 过了结束时间仍是 `pending` 即未确认，界面显示待确认，保持原样，不催促补填。
- 相邻任务：前一任务的结束事件与后一任务的开始事件在同一分钟边界合并展示，各自事件只记录一次。
- 历史修正：任意日期（含今天和过去）可把状态改为三个选项之一，允许覆盖已有状态，立即写盘，不修改事件记录，不重新触发提醒。
- 编辑今日计划时按 `id` 保留已有任务的状态；被删除的任务随计划文件一起消失，其已触发事件记录保留但无害。

落盘位置、原子写与版本：所有写操作先写同目录临时文件，`FileHandle.synchronize()` 后 `rename(2)` 覆盖目标，覆盖前把旧文件保留为 `.bak`。读取时主文件缺失则视为空，主文件损坏则回退 `.bak` 并在界面提示，`schemaVersion` 高于支持版本时进入只读并提示，不覆盖文件。迁移按版本号在内存中逐级执行。

写失败的影响：计划保存失败时编辑区保留草稿、提示错误、调度器不变更；事件记录写入失败时不展示该提醒并在下一次校对重试，保证至多一次；提示中点击状态后写盘失败时提示保持打开并提示错误；历史修正写盘失败时回滚界面显示。

## 3. 模块边界与所有权

SwiftPM 结构：5 个库 target 加 1 个可执行 target，测试 3 个。

| Target | 单一职责 | 公开契约 | 依赖 |
| --- | --- | --- | --- |
| DayCueDomain | 纯值类型与规则：Task、DailyPlan、状态语义、草稿校验、事件 key 推导、Timing 常量、菜单栏任务摘要选择 | 模型与纯函数，无 I/O、无 AppKit | 无 |
| DayCueStore | 唯一做文件读写的模块：原子写、`.bak` 回退、schema 迁移、单实例锁 | `PlanRepository`（load / savePlan / updateStatus / listDates）、`EventLogStore`（contains / append）、`SettingsStore`（load / save） | Domain |
| DayCueScheduler | 唯一决定何时提醒：校对算法、去重、宽限窗口、暂停、合并分组、唤醒补卡、单次定时器 | `reconcile(now:reason:)`、`nextFireDate`、`SchedulerService` actor；通过 `PromptPresenting` 协议输出展示请求 | Domain、Store |
| DayCuePresentation | 唯一拥有提醒窗口、系统通知与提醒音效：全屏面板、HUD 面板、恢复卡、玻璃面板底板、UN 通知兜底及回调；不判断时间 | 实现 `PromptPresenting`；回调 `onStatusPicked(taskID, status)`、`onClosed`；`ReminderSoundPlaying`、`ReminderSoundSynth`、`GlassBackdropView` | Domain、AVFoundation |
| DayCueUI | SwiftUI 主窗口：今日编辑、历史浏览、设置；只显示和提交，不读写文件、不持有定时器 | 视图与视图模型，经 App 注入的仓库接口取数提交 | Domain |
| DayCueApp | 组合根与生命周期：NSApplicationDelegate、主窗口、菜单栏、登录项、退出确认、系统观察者转发、单实例 | 连接 Store、Scheduler、Presentation、UI；持有 `ReminderSoundPlayer`，向 Presentation 注入 `soundPlayer` 与 `soundsEnabledProvider` | 全部 |

依赖方向：`Domain <- Store <- Scheduler <- App`，Presentation 与 UI 只依赖 Domain，由 App 注入。Scheduler 不 import AppKit 或 UI，窗口关闭不影响调度；Presentation 不 import Store；UI 不直接读写文件。提醒所有权拆成三层：Scheduler 决定何时与是否，Presentation 决定如何显示，Store 决定如何落盘，App 决定何时触发校对（保存、启动、唤醒、解锁、时钟变化、跨日、暂停切换、定时器到期）。

测试目标：`DayCueDomainTests` 覆盖校验、重叠、事件 key 与菜单栏任务摘要选择；`DayCueStoreTests` 覆盖原子写、损坏回退、版本拒绝、状态即时落盘与音效设置旧文件兼容；`DayCueSchedulerTests` 用注入的时钟、计划和事件日志驱动纯校对函数，覆盖相邻合并、短任务、宽限、睡眠唤醒、时钟回拨、暂停、重启，不等待真实时间、不弹窗；`DayCuePresentationTests` 覆盖自适应布局、离屏预览、五种提示音的 WAV 合成（采样率、位深、声道、时长、峰值、尾部衰减、不同音高）与播放器回调。

## 4. 调度与提醒状态机

事件推导（对日期 D 的任务 T，`id` 为任务 UUID）：

- start：时刻为 `startMinute`，key 为 `D|id|start|startMinute`。
- prewrap：仅当 `endMinute - startMinute > 5` 时生成，时刻为 `endMinute - 5`，key 为 `D|id|prewrap|endMinute`。时长不足 5 分钟的任务没有收尾提醒；恰好 5 分钟时收尾与开始同一分钟，也按不重复发送处理，不生成。
- end：时刻为 `endMinute`，key 为 `D|id|end|endMinute`。
- resume：启动或唤醒补卡专用，key 为 `D|id|resume|startMinute`，只由校对产生，不预先排程。

key 带上锚点分钟，保证用户把任务改到新时段后新事件能正常触发，只改标题不影响 key。

边界合并：同一分钟边界上同时到期的 `A|end` 与 `B|start` 合并为一个转换提示：B 的全屏开始面板与 A 的状态 HUD 同时出现，各自生命周期独立。两个 key 在展示前一并写入事件日志。若 A 在边界前已经由历史页确认过状态，仍记录 `A|end` 为 fired，但不展示 A 的状态 HUD。最后一项任务没有后继，`end` 单独触发，只显示状态 HUD，不显示全屏，这就是最后一项任务的确认入口。

提示槽位与时长（常量集中在 `Timing`，阶段 3 按实机调整）：

- 全屏槽位：`fullscreenDuration` 默认 3 秒，自动关闭；点击任意位置或关闭按钮可提前关闭；不要求确认。多屏时显示在鼠标所在屏幕。
- HUD 槽位：承载收尾提示（默认 5 秒）、状态确认（默认 8 秒，与动画时长分开）和恢复卡（默认 6 秒）。同一时刻只有一个 HUD，新提示替换旧提示，被替换任务保持未确认，不重排重试。HUD 自动关闭或手动关闭都不写状态。
- 全屏槽位与 HUD 槽位互相独立，可在合并边界同时可见。

不抢焦点：面板用 `NSPanel`，`styleMask` 为 `[.borderless, .nonactivatingPanel]`，`isFloatingPanel = true`，`becomesKeyOnlyIfNeeded = true`，全屏面板 `canBecomeKey = false`，`level = .screenSaver`，`collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]`，`hidesOnDeactivate = false`，用 `orderFrontRegardless()` 展示，全程不调用 `NSApp.activate`。HUD 按钮为纯 AppKit 控件并覆写 `acceptsFirstMouse` 返回 true，第一次点击直接生效且不激活应用。面板不承载 SwiftUI 文本输入，避免隐式成为 key window。开启系统减少动态效果时跳过粒子和过渡，只显示静态构图，时长不变。

暂停与恢复：菜单栏切换 `remindersPaused` 并立即写 settings，暂停时关闭当前提示（不写状态）；暂停期间到期的事件记为 suppressed，reason 为 paused，不展示；恢复后只按当前时间继续排程，不补发。

通知权限与降级：首次成功保存计划后请求 UN 通知权限（只申请 alert，不要 badge）。主通道始终是应用自己的面板，不依赖该权限。授权时只在一种场景使用系统通知：屏幕锁定期间到期的收尾或结束事件，以即时本地通知发到锁屏，结束通知带 已完成 / 未完成 / 跳过 动作，动作回调写状态；全屏开始事件在锁定时不转系统通知，记为 suppressed，reason 为 locked。权限被拒绝时：今天页显示一行说明，设置页显示权限状态和“打开系统通知设置”按钮，计划保存、历史记录、锁屏外的全屏与 HUD 提醒都不受影响，唯一损失是锁屏期间的兜底通知不出现，这些事件改为抑制并在解锁时按恢复卡规则处理。权限状态每次应用激活时重新查询，用户之后在系统设置打开也生效。裸二进制运行（无 bundle id）时跳过整个通知层。

## 5. 异常恢复

校对触发源：定时器到期、计划保存、应用启动、系统唤醒（`NSWorkspace.didWakeNotification`、`screensDidWakeNotification`）、会话重新激活或解锁（`sessionDidBecomeActiveNotification`）、时钟变化（`NSSystemClockDidChange`）、时区或日历变化、跨日（`NSCalendarDayChanged` 与午夜定时器）、暂停切换、系统通知动作回调后。每次都以 `Date()` 重新计算，不依赖上次的定时器状态。

去重键与落盘时机：去重键就是第 4 节的字符串 `date|taskID|kind|anchorMinute`，作用域为当天事件文件。校对时先算出到期且未记录的事件，在调用任何展示之前，把该边界的事件以 `state=fired` 批量原子写入事件文件，写完才展示。合并边界两个 key 一次写入。崩溃发生在写入之后、展示之前时，提示丢失但不重复，这是有意的至多一次选择。被抑制的事件同样先写 `state=suppressed` 再跳过。内存中的已记录集合在启动和跨日时从文件加载，不单独落盘。

校对算法：

1. 计算本地日期与当前分钟，若已跨日则切换当天计划与事件日志，旧日剩余事件不再处理。
2. 无当天计划则只排下一个午夜定时器，结束。
3. 推导当天未记录事件，按 `scheduledAt <= now` 分成到期与未来。
4. 到期事件按 `now - scheduledAt` 是否不超过 `graceWindow`（默认 120 秒）分成宽限内与过期。`remindersPaused` 为真时全部记为 suppressed(paused)，不展示。
5. 过期事件记为 suppressed(stale)，不弹窗。若本次 reason 为启动、唤醒或解锁，且当前存在进行中的任务（`startMinute <= 当前分钟 < endMinute`）、该任务的 start 本次被判为 stale 或 locked、且其 resume key 尚未记录，则写一条 resume 记录并在 HUD 槽位展示一次恢复卡，不使用全屏。若没有进行中的任务则不展示任何卡片，未确认状态留待历史页修正。
6. 宽限内事件按边界分钟分组：普通边界生成单个提示；共享边界生成转换提示。先落盘全部 fired 记录，落盘失败则跳过展示并在 5 秒后重试校对。
7. 为最早的未来事件排一个单次定时器（容差 0.25 秒），为下一个本地午夜排一个单次定时器。只要当天还有已保存计划，再持有一个 30 秒心跳定时器兜底，并调用 `ProcessInfo.beginActivity(.userInitiatedAllowingIdleSystemSleep)` 降低 App Nap 对定时器的节流，但不阻止系统睡眠。窗口是否打开不影响上述任何一步。

各场景结果：

- 应用重启：重新加载计划、事件日志和设置，按 reason=launch 校对。已 fired 的 key 不再触发，未来事件重新排程，不依赖系统通知队列，所以没有残留待发通知。
- 睡眠唤醒：睡眠期间定时器不运行，唤醒后校对。超过宽限的错过事件一律抑制，不集中补弹；最多出现一张恢复卡，每个任务最多一次。宽限内的边界按正常规则触发一次。若唤醒时屏幕仍锁定，解锁后的会话激活再次校对。
- 时钟前跳：与过期相同，过去的事件抑制，之后的按新时间排程。时钟回拨：已 fired 或 suppressed 的记录保持不变，绝不二次触发；未记录事件按新墙上时间重新判断，落到未来就重新排程。
- 夏令时：按本地日历解析，春季跳过的时刻用 `Calendar.nextDate` 落到之后第一个有效时刻；秋季重复的小时按当天分钟数去重，只触发一次。
- 断网或离线：应用没有任何网络路径，行为不变。
- 跨日：旧日最后一项任务的结束事件在午夜前正常触发；午夜后切到新一天，没有计划就静默等待。

单实例：启动时对 `.lock` 加 `flock` 独占锁，拿不到锁说明已有实例在调度，提示后退出，避免两个进程重复提醒或同时写文件。

## 6. 生命周期与菜单栏

- 激活策略为 `.regular`，保留 Dock 图标，不常驻纯菜单栏模式。主窗口是一个 SwiftUI Window，内含今日计划与历史记录两个视图切换，外加设置面板。关闭主窗口只是隐藏，`applicationShouldTerminateAfterLastWindowClosed` 返回 false，调度器和菜单栏继续运行；点击 Dock 图标通过 `applicationShouldHandleReopen` 重新显示窗口并恢复上次视图。
- 菜单栏用 `NSStatusItem`，模板图标（沙漏 SF Symbol，`isTemplate = true`），不设标题文字、数字徽章、倒计时或进度。点击图标不展开 `NSMenu`，而是显示一个不抢焦点的 borderless `NSPanel`（`.popUpMenu` 层级、`.nonactivatingPanel`），锚定在状态栏按钮下方并按所在屏幕可见区域收边。卡片内容由 `DayCueDomain` 的 `MenuBarPlanDigest` 纯函数从当天已保存计划选出：进行中的任务距离为 0，否则取距开始或结束时间最近的至多 4 项，再按时间顺序展示；每行显示任务名、时间段与阶段（进行中/待开始/未确认）或已确认状态（已完成/未完成/跳过）徽章，当前任务高亮；今天无任务时显示空状态。阶段标签只由时钟推算用于展示，不写回任务状态。卡片底部提供今日计划、历史记录、暂停提醒或恢复提醒（按当前状态二选一）、退出四个按钮：打开窗口时激活应用并切到对应视图，暂停切换立即写 settings，退出仍经 `applicationShouldTerminate` 确认。卡片在点击外部、应用失活、屏幕参数变化或打开主窗口时关闭。
- 不显示 Dock 角标，不使用 `NSApp.dockTile.badgeLabel`，不申请系统通知角标权限。
- 退出：Cmd+Q 与菜单栏退出都经 `applicationShouldTerminate`。若今天存在已保存计划、提醒未暂停且仍有未触发的后续事件，弹出 `NSAlert` 说明退出后这些提醒不会触发、未确认状态可在历史记录修正，按钮为退出与取消；否则直接退出。退出前不补写任何状态。
- 登录项：设置页开关直接调用 `SMAppService.mainApp.register()` 与 `unregister()`，状态每次从 `SMAppService.mainApp.status` 读取，包括需要用户批准的情况，错误在设置页内联显示。该功能要求以签名后的 `.app` 运行，建议从“应用程序”目录测试；本机 ad-hoc 签名下的登录项注册未做跨重启验证，列为未验证项。
- 跨日时若今日编辑区有未保存草稿，保留草稿并提示保存到原日期或丢弃；提醒调度始终只依据已保存的计划。今日页与历史页在应用激活、跨日、提示写入状态后刷新数据，不轮询文件。

## 7. 失败模式与开放问题

失败模式与缓解：

- 裸二进制运行没有 bundle id，UN 通知与 SMAppService 不可用。所有验收必须用组装后的 `DayCue.app`。
- 锁屏检测依赖 `CGSessionCopyCurrentDictionary` 的 `CGSSessionScreenIsLocked`，该键不是公开文档 API，macOS 版本升级可能变化。失效时只丢失锁屏兜底通知，退化为抑制加解锁恢复卡，不影响保存与其余提醒；本机真实锁屏与解锁路径未做自动化验证。
- 其他应用独占全屏（部分游戏或采集软件）可能盖住 `.screenSaver` 级面板；该场景未逐一验证，设计降级为事件照常记录、不崩溃。
- App Nap 或定时器合并可能让提醒晚数秒。已用 beginActivity 缓解；隔离数据实机验证中，全屏面板在到点后约 1 秒内出现，未做长时间计时精度统计。
- `SMAppService.mainApp.register()` 对未签名、ad-hoc 签名或不在应用程序目录的应用可能失败。本地开发 ad-hoc 签名，分发行需要 Developer ID 与公证，由所有者决定。
- 磁盘满或目录无权限：计划保存被阻止并报错；事件日志写失败时提醒被跳过而不是重复；原子 rename 保证不会出现半个文件。
- 双击启动产生两个实例会重复提醒，用 `flock` 单实例锁拦截。
- 角色素材按所有者 2026-12-14 的决定随 `v0.1.0` 分发，未取得权利人授权，记录于 [NOTICE.md](../../NOTICE.md)；不得再引入其他未授权素材。

原开放问题的最终结论（2026-12-14）：

1. 最低系统版本：macOS 14 Sonoma。
2. Bundle ID 与签名方式：`com.daycue.app`，本地 ad-hoc；未使用 Developer ID 与公证。
3. 持久化最终选型：按日 JSON，原子写加 `.bak` 回退。
4. 相邻边界语义：`end == 下一项 start` 合法且合并提醒。
5. 提醒精度：分钟级，秒恒为 00。
6. 恰好 5 分钟的任务是否完全不发收尾提醒：时长小于等于 5 分钟不发。
7. 通知权限请求时机：首次保存成功后请求；拒绝后说明影响，保存不受阻。
8. 退出警告范围：仅当天还有未触发的后续事件时警告。
9. 是否允许规划未来日期的计划：只规划当天，历史页只改状态。
10. 是否启用 App Sandbox：V0.1 不启用，直接 DMG 分发。

## 8. 验收对齐

下表每一条都是可检查语句，作为实现与实机验收的依据；已覆盖项与未验证项见 [总体规划](00-master-plan.md) 的阶段状态与风险。

PRD 阶段 1 退出条件（可以保存、修改、查询计划，重启后数据不丢失）：

- 空标题、结束不晚于开始、时间段重叠三种草稿被拒绝保存，对应行显示错误，磁盘文件不变化。
- 合法草稿一次保存写入 `plans/YYYY-MM-DD.json`，修改、删除任务后再次保存覆盖同一文件，`savedAt` 更新。
- 历史页按日期读取对应文件，显示计划、已确认状态与未确认状态，重启应用后内容一致。
- 主文件人为损坏时回退 `.bak` 并提示；`schemaVersion` 高于支持版本时只读不覆盖。
- 时间经过、关闭提示后任务文件字节不变，不出现 completed。

PRD 阶段 2 退出条件（实际时间触发正确，连续任务不重复提醒，睡眠唤醒后正常恢复）：

- 用 `DayCue.app` 运行 1 至 2 分钟的真实任务，开始、提前 5 分钟收尾、结束三个事件在对应分钟边界 1 秒内触发。
- 相邻任务在共享边界只出现一个转换提示（下一项全屏加上一项状态 HUD），两个事件 key 在事件文件中各出现一次。
- 最后一项任务结束时出现状态 HUD，可点击三种状态任一保存并立即落盘；不点击则保持 pending。
- 不足 5 分钟的任务没有收尾提示。
- 睡眠跨过多个事件后唤醒，不出现任何过期全屏或过期 HUD，最多出现一张当前任务恢复卡，再次唤醒不重复。
- 应用重启或同一事件重复校对时，已 fired 的 key 不再展示。
- 拒绝通知权限后保存计划仍成功，今天页与设置页出现影响说明。
- 调度器测试对同一输入返回确定性输出，覆盖合并、短任务、宽限、唤醒、时钟回拨、暂停、重启。

F01 至 F08 映射：

| 需求 | 检查语句 |
| --- | --- |
| F01 每日规划 | 添加、编辑、删除任务后一次性保存；三类校验错误阻止保存并定位到行；保存为单文件原子写 |
| F02 后台调度 | 保存后自动排程，修改删除同步重排；关闭窗口后定时器仍触发；退出时按规则弹出提醒停止警告；登录项开关读写 SMAppService 实时状态 |
| F03 开始提醒 | 到开始分钟展示全屏面板，含任务名、时间段与角色；约 3 秒自动退场；点击可提前关闭；另一应用输入框持续输入不丢焦点 |
| F04 收尾提醒 | 结束前 5 分钟展示轻量 HUD，不全屏；时长小于等于 5 分钟的任务无此提示 |
| F05 状态记录 | 结束时展示 已完成、未完成、跳过 三按钮，单击即写盘；相邻任务与下一项开始合并；最后一项有入口；忽略后保持 pending |
| F06 历史记录 | 按日期查询计划与状态；修正立即写盘并刷新；测试断言时间经过与关闭提示不改变状态 |
| F07 异常恢复 | 重启与睡眠唤醒后按校对算法恢复；过期事件不补弹；fired 先落盘再展示，同一 key 不二次触发；权限被拒绝时说明影响且保存不受阻 |
| F08 菜单栏 | 模板图标无常驻文字、徽章或倒计时；点击弹出紧凑卡片显示当天最近至多 4 项任务（含空状态），底部保留打开今日计划、历史记录、暂停或恢复、退出四项；暂停期间到期事件不展示且恢复后不补发 |

阶段 3 至 5 的动画参数、实机测试矩阵、签名与 DMG 命令由对应规划文档负责，本文件只定义它们依赖的数据、调度与生命周期边界。
