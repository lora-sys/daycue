# DayCue 日序

本文件是 DayCue 仓库的 Agent 入口。项目中的明确禁令优先于通用 skill 的默认流程。只读与当前任务相关的文档，不必加载整棵文档树。

## Product principles & Invariants

DayCue 是本地优先的 macOS 时间块管理工具。用户每天早上安排当天任务，应用在任务切换时主动提醒，并用一次点击记录状态。V0.1 只做 [DayCue_PRD.md](DayCue_PRD.md) 的 F01–F08。AI 对话和账号体系不做，云同步与项目管理也不做。番茄钟、打卡、统计和工作行为监控不在范围内。

- 核心对象：每日计划与任务（开始时间、结束时间、名称、状态）归用户本地所有，数据只保存在本机。
- 状态不变量：时间经过、关闭提醒、忽略提示都不得把任务标记为已完成；未确认状态保持未确认；状态修改立即持久化。
- 计划校验：名称非空，结束时间晚于开始时间，时间段不得重叠；保存是原子操作。
- 提醒状态机：开始提醒、结束前 5 分钟收尾提醒（任务不足 5 分钟不重复）、结束状态确认；相邻任务状态确认与下一任务开始提醒合并；最后一项任务仍有确认入口；同一事件不重复触发。
- 提醒音效：开始、收尾、状态确认、继续提示与记录成功由本机实时合成，不引入外部音频或语音；设置提供开关与试听，默认开启；暂停提醒期间不播放，播放失败不影响提醒与记录。
- 不打扰：全屏提醒约 3 秒自动退场，可提前关闭，不抢键盘焦点；状态确认使用单独的轻提示（默认约 8 秒）；忽略后不催促补填。
- 隐私：无网络请求也能完整使用，不得把用户数据发到外部服务。

## Architecture & Contracts

应用是 SwiftPM 多 target 的 SwiftUI + AppKit macOS 原生程序，数据与调度边界见 [架构与数据规划](docs/planning/01-architecture-and-data.md)。

- 模块：`DayCueDomain`（模型、校验、契约）、`DayCueStore`（按日 JSON 存储与原子写）、`DayCueScheduler`（事件生成、去重、调度）、`DayCuePresentation`（全屏提醒、状态轻提示、本机合成的提醒音效、玻璃面板底板、自适应布局）、`DayCueUI`（今日、历史、设置）、`DayCue`（入口、菜单栏、登录项、通知）。
- 边界与所有权：存储、调度、提醒展示、今日规划、历史记录、菜单栏各自单一职责；调度事件 ID 由任务和事件类型确定，触发前持久化去重。
- 公开契约：模块协作只经过既定接口，不绕过所有者直接改其存储。
- 依赖约束：UI 不直接读写数据库文件；调度不依赖窗口是否打开。

## Where code lives

- `Sources/`：应用源码；`Tests/`：Swift Testing 用例。
- `Resources/`：应用图标源图、角色图片与 `Info.plist`。
- `scripts/`：`build-app.sh`（组装 `.app`、生成图标、ad-hoc 签名）、`build-dmg.sh`（生成 DMG 背景与安装镜像）、`prepare-assets.swift`、`make-dmg-background.swift`。
- `DayCue_PRD.md`：产品需求与验收基线。
- `design/`：6 张设计稿与索引，视觉参考，PRD 范围优先。
- `docs/planning/`：总体规划与架构、界面动效、验收发布规划。
- `docs/demo/`：实机 Demo 视频与录制说明；`docs/assets/`：文档引用的应用截图与提醒布局预览。
- `verify/`：仓库文件与本地链接检查脚本。

## Rules & Enforcement

- 硬规则：PRD 范围外功能不得进入 V0.1；`bash verify/check-repo.sh` 与 `swift test` 必须通过；`design/` 派生素材（角色图、图标、安装背景）按所有者 2026-12-14 的明确决定随 V0.1.0 分发，不得再引入未获授权的第三方素材。
- 过程规则：任务与状态修改立即持久化；调度触发先写去重记录再展示；每次改动对应可复现的验证证据。
- 判断规则：目标 macOS 版本、持久化选型与签名由项目所有者决定，已记录在 [总体规划](docs/planning/00-master-plan.md) 的开放问题中。

## Safety

- 用户数据：本地数据库只用隔离测试数据验证（`DAYCUE_DATA_DIR` 指向临时目录），不提交真实计划或个人信息。
- 凭据与私有数据：不得写入仓库、日志、截图或 Release 资产。
- 版权素材：`design/04-character-kurisu.png` 等角色图涉及第三方版权，所有者在 2026-12-14 明确决定直接内置并随 V0.1.0 分发；不得对外声称已获权利人授权，详见 [NOTICE.md](NOTICE.md)。

## Development

- 当前环境基线：macOS arm64，Swift 6.4.2 Command Line Tools，无完整 Xcode（`xcodebuild` 不可用），Node.js 26。
- 构建：`swift build`；测试：`swift test`。
- 组装应用：`bash scripts/build-app.sh 0.1.0` → `dist/DayCue.app`（universal，ad-hoc 签名）。
- 构建 DMG：`bash scripts/build-dmg.sh 0.1.0`（可用 `SKIP_APP_BUILD=1` 复用已有 `dist/DayCue.app`）→ `dist/DayCue-v0.1.0-macOS-universal.dmg` 与 `.sha256`。布局阶段会关闭所有 Finder 窗口并校验 `.DS_Store` 已写入背景图。
- 隔离运行：`open -n /Applications/DayCue.app --env DAYCUE_DATA_DIR=/tmp/daycue-test`。
- 仓库检查：`bash verify/check-repo.sh`（工作目录：仓库根目录）。

## Verification

- 基础检查：`bash verify/check-repo.sh`（必需文件与本地 Markdown 链接）、`swift test`（Domain、Store、Scheduler、Presentation）。
- 提醒布局测试：`Tests/DayCuePresentationTests` 覆盖横屏、竖屏、方形与超宽屏；设置 `DAYCUE_LAYOUT_PREVIEW_DIR` 可把离屏渲染预览导出为 PNG。
- 按 PRD 阶段 1–5 与验证矩阵分层验证：数据、业务、权限、集成、操作、异常、回归。
- 涉及 UI 或动效的改动必须提供实机截图或录屏；全屏提醒面板位于 layer 999 且不激活，AX 工具不可见，可用 `CGWindowList` 记录窗口几何与时间线，配合离屏预览核对版式；未运行、未验证项如实标注，不得写成已通过。

## Agent workflow

日常开发遵循「环 A（功能交付）」：明确需求 → 局部实现 → 运行验证 → 修复 → 提交证据。出现系统性错误、高代价违规或同类问题复现时，交付后再补自动检查和回归用例。

- 改动范围收敛在所属模块内，不顺手重构无关代码。
- 临时计划、Agent 草稿和 `.audit/` 决策日志不提交进仓库；长期决策写入 `docs/planning/`。
- 代码与文档默认走分支和 PR，不直接推送默认分支，除非仓库所有者明确要求。

## Documentation

| 文档 | 记录什么 | 何时阅读 |
| --- | --- | --- |
| `AGENTS.md` | 项目规则、不变量、边界、验证入口 | 每次进入项目 |
| `README.md` | 项目定位、功能点、演示、许可证与贡献入口 | 了解产品时 |
| `DayCue_PRD.md` | 需求与验收基线 | 改动功能或范围前 |
| `design/README.md` | 设计稿索引与范围取舍 | 涉及界面、动效、品牌时 |
| `docs/planning/` | 架构、界面动效、验收发布规划 | 实现或验收前 |
| `docs/planning/00-master-plan.md` | 阶段路线、开放问题、风险 | 规划与排期时 |
| `docs/demo/README.md` | 实机 Demo 视频说明与录制脚本 | 查看或重录演示时 |
| `verify/` | 检查脚本与验证入口 | 提交前 |
