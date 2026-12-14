# DayCue 日序

[![repo-check](https://github.com/lora-sys/daycue/actions/workflows/repo-check.yml/badge.svg)](https://github.com/lora-sys/daycue/actions/workflows/repo-check.yml)

<p>
  <img src="Resources/Assets/AppIcon-1024.png" width="112" alt="DayCue 应用图标">
</p>

DayCue 是面向个人的 macOS 时间块管理工具。每天早上安排当天任务，应用在任务切换时主动提醒，其他时间不打扰；状态最多一次点击记录，所有数据留在本机。

> 当前版本 `v0.1.0`（2026-12-14）：macOS 14 及以上，universal（Apple Silicon 与 Intel），ad-hoc 签名、未公证。安装包见 [Releases](https://github.com/lora-sys/daycue/releases/tag/v0.1.0)：下载 DMG，打开后把 DayCue 拖入 Applications；首次打开若被 Gatekeeper 拦截，请在访达中右键选择「打开」。

## 命名

DayCue = Day + Cue，给一天一个提示。中文名「日序」：早上排好一天的顺序，切换时由应用提醒你。

## 预览

今日计划、保存校验、历史记录与设置（安装后的 `v0.1.0` 实机窗口截图，隔离测试数据）：

| 今日计划 | 保存前校验 |
| --- | --- |
| ![今日计划](docs/assets/today.png) | ![保存前校验](docs/assets/validation.png) |
| **历史记录** | **设置** |
| ![历史记录](docs/assets/history.png) | ![设置](docs/assets/settings.png) |

全屏开始提醒在不同屏幕尺寸与方向下的自适应布局（同一构建的离屏渲染预览；面板位于 layer 999 且不激活，普通截屏与 AX 工具不可见）：

| 横屏 2560×1440 | 竖屏 800×1280 |
| --- | --- |
| ![横屏全屏提醒](docs/assets/reminder-landscape.png) | ![竖屏全屏提醒](docs/assets/reminder-portrait.png) |
| **方形 1024×1024** | **超宽屏 3440×1440** |
| ![方形全屏提醒](docs/assets/reminder-square.png) | ![超宽屏全屏提醒](docs/assets/reminder-ultrawide.png) |

![减少动态效果](docs/assets/reminder-reduced-motion.png)

DMG 安装窗口（把 DayCue 拖入 Applications）：

![DMG 安装界面](docs/assets/installer.png)

其余设计稿见 [design/README.md](design/README.md)。

## Demo 视频

[![DayCue v0.1.0 演示视频](docs/demo/daycue-demo-poster.png)](docs/demo/daycue-v0.1.0-demo.mp4)

[docs/demo/daycue-v0.1.0-demo.mp4](docs/demo/daycue-v0.1.0-demo.mp4)（35.6 秒，1280×800，H.264）同时作为 `v0.1.0` 的 Release 附件上传。

视频由安装后的 `v0.1.0` 在隔离数据下的实机窗口截图、同一构建的全屏提醒离屏渲染与字幕合成，不是连续屏幕录制：全屏提醒面板位于 layer 999 且不激活，当前环境未向终端授予屏幕录制权限，无法连续捕获其像素。分镜、合成方式与重录规则见 [docs/demo/README.md](docs/demo/README.md)。

## 功能点（V0.1）

- **每日规划（F01）**：按时间段添加、编辑、删除任务并一次性保存；空名称、结束时间不晚于开始时间、时间段重叠在保存前校验，校验失败则整日计划不写入。
- **后台调度（F02）**：保存后自动安排提醒，修改或删除任务时同步更新；关闭窗口不停止调度，退出应用时告知提醒将停止；可设置登录时自动启动。
- **开始提醒（F03）**：任务开始时全屏展示角色与文字动画，约 3 秒自动退场，不激活应用、不抢键盘焦点，可点击提前关闭；按屏幕尺寸与方向自适应。
- **收尾提醒（F04）**：结束前 5 分钟显示轻量提示，不遮挡当前工作；任务不足 5 分钟不重复提醒。
- **状态记录（F05）**：任务结束时在屏幕右上角轻提示中选择已完成、未完成或跳过，约 8 秒后自动消失；相邻任务的状态确认与下一任务开始提醒合并，最后一项任务仍有确认入口。
- **历史记录（F06）**：按日期查看计划与状态，可手动修正并立即保存；时间经过、关闭提醒、忽略提示都不会把任务标记为已完成，未确认保持未确认。
- **异常恢复（F07）**：重启与睡眠唤醒后恢复调度，同一事件不重复触发，过期提醒不集中补弹；系统通知权限被拒绝时说明影响，不阻止保存。
- **菜单栏入口（F08）**：菜单栏低调图标，提供今日计划、历史记录、暂停/恢复提醒与退出；不显示数字徽章或倒计时。
- **设置与本地优先**：支持暂停提醒、登录时启动、通知权限与数据目录；数据只保存在本机 JSON 文件，无网络请求也能完整使用。

不做：AI 对话、账号体系、云同步与项目管理；番茄钟、打卡、完成率统计和工作行为监控也不在 V0.1 范围内。完整需求见 [DayCue_PRD.md](DayCue_PRD.md)，工程规划与验证记录见 [docs/planning/00-master-plan.md](docs/planning/00-master-plan.md)。

## 开源许可证

代码、文档与脚本采用 [MIT License](LICENSE)。[design/](design/README.md) 下的设计稿及其派生素材（角色图、应用图标、DMG 安装背景、提醒预览）不在 MIT 范围内，其中角色素材涉及第三方版权（牧濑红莉栖 / Steins;Gate 0）。所有者于 2026-12-14 决定将这些素材随 `v0.1.0` 分发，该决定不代表已获得权利人授权，也不授予他人复用许可；详见 [NOTICE.md](NOTICE.md)。

## 如何贡献

1. 阅读 [DayCue_PRD.md](DayCue_PRD.md) 与 [AGENTS.md](AGENTS.md)。
2. 大改动先开 Issue 对齐范围；V0.1 只做 F01–F08。
3. 本地验证：`swift build`、`swift test`、`bash verify/check-repo.sh`。
4. 行为改动附测试或实机证据；不提交密钥、本地数据、构建产物或新的未授权第三方素材。

详细约定见 [CONTRIBUTING.md](CONTRIBUTING.md)。
