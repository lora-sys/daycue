---
doc_type: markdown
id: PLAN-MASTER
owner: lora-sys
status: active
---

# DayCue 日序 V0.1 总体规划

本文汇总 2026-12-14 的规划结论与实际交付状态。事实来源是 [DayCue_PRD.md](../../DayCue_PRD.md) 与 [design/](../../design/README.md)。PRD 与本文冲突时以 PRD 为准。详细方案分列在 [架构与数据](01-architecture-and-data.md)、[界面与动效](02-interface-design-motion.md)、[验收与发布](03-qa-release-open-source.md)。

## 目标与完成谓词

- 初始化阶段（已完成）：把 PRD、6 张设计稿、工程规划、Agent 入口、开源文件与仓库检查脚本收进仓库。
- 实现阶段目标：按 PRD 第 6 节阶段 1 至 5 完成 F01 至 F08，交付可安装的 `DayCue.dmg` 与实机演示。原始退出条件还要求 Developer ID 签名、公证装订与一个真实工作日验证；本机没有 Apple Developer 账号，2026-12-14 按所有者要求以 ad-hoc 签名发布 `v0.1.0`，公证与真实工作日验证未完成。
- 完成谓词（v0.1.0）：`swift test` 与 `bash verify/check-repo.sh` 通过；`DayCue-v0.1.0-macOS-universal.dmg` 在隔离数据下可挂载、拖拽安装并运行；F01 至 F08 的提醒、状态、历史、暂停恢复与安装流程有可复现的实机或自动化证据；未验证项在交付说明中如实标注。

## 范围与不做

V0.1 只做 PRD 的 F01 至 F08：每日规划、后台调度、开始提醒、收尾提醒、状态记录、历史记录、异常恢复、菜单栏入口。

设计稿中的侧栏、任务库、专注统计、数据回顾、标签管理、今日重点、快捷操作、当日笔记、周/月视图、搜索、分镜里的「开始/稍后」按钮和 DMG 稿的「进度复盘」文案都不进入 V0.1。

## 命名与版本

- 产品名：DayCue，中文名：日序（Day + Cue，为一天排好顺序并在切换时给出提示）。
- 仓库：`lora-sys/daycue`，默认分支 `main`。
- `v0.1.0-init`：原计划的初始化基线预发布，未单独发布 tag 或 Release；初始化内容随 `v0.1.0` 首次提交进入仓库。
- `v0.1.0`：首个可用版本，2026-12-14 发布，包含 universal `DayCue.app`、`DayCue-v0.1.0-macOS-universal.dmg`、SHA-256 与实机演示。

## 三份子规划的核心结论

### 架构与数据（01）

- 形态：SwiftPM 多 target，SwiftUI 主窗口加 AppKit 提醒面板；无第三方依赖；用脚本组装 `DayCue.app`，不依赖 `.xcodeproj` 和 `xcodebuild`。
- 存储：推荐按日 JSON 文件放在 `~/Library/Application Support/DayCue/`，原子写加 `.bak` 回退；SwiftData 在当前只有 Command Line Tools 的工具链下缺少宏插件，不作为推荐；系统 SQLite 为所有者备选。
- 模型：每日计划与任务（标题、开始分钟、结束分钟、状态、确认时间）；状态只有 `pending`、`completed`、`incomplete`、`skipped`，未确认不落盘为独立状态。
- 不变量：标题非空，结束晚于开始，半开区间不重叠；保存全有或全无；时间经过、关闭提醒、忽略提示都不写 `completed`；状态修正立即持久化。
- 调度：事件 key 为 `date|taskID|kind|anchorMinute`（start、prewrap、end、resume）；任务时长小于等于 5 分钟不生成 prewrap；同一分钟边界上的上一项 end 与下一项 start 合并展示；事件先原子写入 fired 或 suppressed 再展示；宽限窗口默认 120 秒；重启、睡眠唤醒、时钟变化后重新校对，过期不补弹。
- 提醒通道：主通道是应用自己的非激活 NSPanel；系统通知只作锁屏兜底；通知权限被拒绝时说明影响，保存计划不受阻。

### 界面与动效（02）

- 视觉：奶白 `#FFF7EF`、暖橘 `#FF8A3D`、深棕 `#3B2A2A`；系统字体 PingFang SC 与 SF Pro；暖橘底配深棕字；今日窗口 960×640，单列任务最大宽度 680pt；历史页左侧日期列表加右侧任务与状态，无图表。
- 全屏提醒：nonactivating NSPanel 加 Core Animation 图层树；3.0 秒总时长（入场 0.3、角色 0.5、文字 0.6、定格 1.0、退场 0.6）；最多 5 个圆环、90 个粒子；点击提前关闭；减少动态效果时改为 720×420 静态卡片，仍 3 秒关闭。
- 状态确认：独立右上角轻提示，默认 8 秒；三项一键按钮，点击即写盘；忽略保持未确认且不催促；相邻任务先播下一项全屏，退场后显示上一项状态卡片并重新计时；最后一项任务同样出现。
- 角色：V0.1 需要 4 个预设姿态（入场待机、提醒、肯定、思考可选），透明底 2048px；表情包 12 张 512px 与场景立绘 4 张属于素材交付清单；不加入 AI 对话、配音或口型同步。
- 品牌：应用图标原图为 1254×1254，由 `scripts/prepare-assets.swift` 生成透明圆角母版与 `AppIcon.icns`；DMG 背景由 `scripts/make-dmg-background.swift` 生成 1536×960、144 DPI 的画面，沿用设计稿的角色与品牌元素，窗口内不显示版本号角标。应用内角色图来自 `design/` 素材，按所有者 2026-12-14 的决定随 V0.1.0 分发。
- 全屏提醒适配：实现时新增 `ReminderLayout` 纯布局模型，按宽高比在横屏左右分栏与竖屏上下堆叠之间切换，字号、角色、圆环与粒子按屏幕缩放，超宽屏保持居中构图，并支持 Reduce Motion 静态卡片。

### 验收与发布（03）

- 阶段：阶段 1 规划、数据存储、历史记录；阶段 2 后台调度、基础提醒、状态记录与异常恢复；阶段 3 全屏动画与角色接入；阶段 4 UI、品牌与安装界面；阶段 5 实机回归与 DMG 打包。
- 验证矩阵：45 个用例，分为数据、业务、权限、集成、操作、异常、回归七层；每个用例标注首次阶段与录屏要求。
- 打包：本机只有 Command Line Tools；实际交付走 `swift build` 加 `scripts/build-app.sh` 组装 `.app`（arm64 + x86_64）和 ad-hoc 签名，`scripts/build-dmg.sh` 生成 DMG。公开分发所需的 Apple Developer Program、Developer ID 签名、公证与装订未执行。
- 发布：`v0.1.0` 于 2026-12-14 发布，附件包含 universal DMG、SHA-256 与演示视频。该构建为 ad-hoc 签名，未公证；`v0.1.0-init` 未单独发布。
- 演示视频：[daycue-v0.1.0-demo.mp4](../demo/daycue-v0.1.0-demo.mp4)（10.0 秒）由安装后的 `v0.1.0` 在隔离数据下的实机窗口截图、同一构建的全屏提醒离屏渲染与字幕合成（非连续屏幕录制），从空状态界面开始呈现今日计划 → 添加任务 → 保存并调度 → 全屏开始提醒 → 状态与历史的核心流程；README 内嵌可直接播放，说明见 [docs/demo/README.md](../demo/README.md)。

## 阶段路线与交付

| 阶段 | 主要交付 | 退出条件 | 状态 |
| --- | --- | --- | --- |
| 1 | SwiftPM 包、按日 JSON 存储、校验、历史查询、最小可运行入口 | 可保存、修改、查询计划，重启不丢数据 | 已完成，`DayCueDomainTests`、`DayCueStoreTests` 覆盖 |
| 2 | 调度器、事件去重、开始与收尾及状态提示、异常恢复、通知权限、菜单栏、登录项、暂停 | 真实时间到点正确，连续任务不重复，睡眠唤醒恢复 | 已完成，`DayCueSchedulerTests` 与隔离数据实机测试覆盖 |
| 3 | 全屏 Core Animation 动画与角色预设姿态接入 | 动画完整、3 秒自动退场、不抢焦点；跨尺寸屏幕自适应 | 已完成，`DayCuePresentationTests`、离屏预览与实机时间线验证 |
| 4 | 最终今日与历史界面、菜单栏图标、`.app` 组装脚本、图标与 DMG 背景 | 界面符合 PRD 第 5 节，DMG 可挂载并显示设计稿安装界面 | 已完成，安装流程实机验证 |
| 5 | 安装版回归、DMG、实机演示、真实工作日记录 | F01 至 F08 通过；公证与真实工作日验证未完成 | 部分完成：实机回归与演示已录，ad-hoc 签名发布，未公证、未做真实工作日验证 |

## 开放决策与最终结论

| 编号 | 决策 | 采用的结论 | 影响 |
| --- | --- | --- | --- |
| Q1 | 最低 macOS 版本 | macOS 14 Sonoma | 决定可用 API、`LSMinimumSystemVersion` 与测试范围 |
| Q2 | 持久化最终选型 | 按日 JSON 文件，原子写加 `.bak` 回退 | 已实现于 `DayCueStore` |
| Q3 | Bundle ID 与签名 | `com.daycue.app`，本地 ad-hoc；未使用 Developer ID 或公证 | 首次分发后 Bundle ID 不再变更；Gatekeeper 会提示未验证开发者 |
| Q4 | 角色素材授权 | 所有者 2026-12-14 明确决定直接使用并随 V0.1.0 分发，未取得权利人授权，记录于 [NOTICE.md](../../NOTICE.md) | 分发责任由所有者承担，不得再引入其他未授权素材 |
| Q5 | 相邻边界与 5 分钟规则 | `end == 下一项 start` 合法并合并；时长不超过 5 分钟不发收尾提醒 | 已实现于 `DayCueScheduler` |
| Q6 | 规划范围与沙盒 | 只规划当天；V0.1 不启用 App Sandbox，直接 DMG 分发 | 数据目录为 `~/Library/Application Support/DayCue/`，可用 `DAYCUE_DATA_DIR` 覆盖 |
| Q7 | Apple Developer 账号 | 未加入；仅 ad-hoc 签名 | 不能公证或装订，其他 Mac 首次打开需右键打开或移除隔离属性 |

## 风险与未决项

- 公证、装订与 Developer ID 签名未完成；若需要对外正式分发，先确认 Apple Developer 账号并补做签名与公证。
- 角色素材授权未取得，仅按所有者决定分发；若权利人提出异议，见 [NOTICE.md](../../NOTICE.md)。
- 真实工作日验证尚未进行；现有证据来自自动化测试与隔离数据下的实机操控测试。
- 全屏提醒面板不激活且位于 layer 999；2026-12-16 的增量验证已通过 `CGWindowList` 时间线、按窗口 ID 截图与播放器日志直接核对到该面板与状态确认轻提示，普通全屏截屏仍可能不包含它。

## 当前状态

2026-12-14 已交付 `v0.1.0`：源码、测试、构建与 DMG 脚本、安装镜像、实机演示和更新后的文档均已进入仓库。后续改动遵循 [AGENTS.md](../../AGENTS.md) 的范围与验证规则。

2026-12-16 完成所有者授权的两项增量：本机合成的提醒音效（五种提示音、设置开关与试听、暂停与锁屏通知联动）与暖调液态玻璃界面打磨；PRD、规划文档与验证记录已同步，详见 [界面与动效规划](02-interface-design-motion.md) 与 [验收、构建与发布规划](03-qa-release-open-source.md) 的增量验证小节。
