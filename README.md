<div align="center">
  <img src="Resources/Assets/AppIcon-1024.png" width="112" alt="DayCue 应用图标">
  <h1>DayCue 日序</h1>
  <p>
    <a href="https://github.com/lora-sys/daycue/actions/workflows/repo-check.yml"><img src="https://img.shields.io/github/actions/workflow/status/lora-sys/daycue/repo-check.yml?style=flat-square&logo=githubactions&logoColor=white&label=repo-check" alt="repo-check"></a>
    <a href="Package.swift"><img src="https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6"></a>
    <img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+">
    <a href="https://github.com/lora-sys/daycue/releases/tag/v0.1.0"><img src="https://img.shields.io/badge/v0.1.0-FF8A3D?style=flat-square&logo=github&logoColor=white" alt="Release v0.1.0"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-3DA639?style=flat-square&logo=opensourceinitiative&logoColor=white" alt="License MIT"></a>
  </p>
</div>

## Demo

https://github.com/user-attachments/assets/6c1de0f8-6fac-45f0-a44c-48f1c5c56081

10 秒流程演示：今日计划 → 添加任务 → 保存并调度 → 全屏开始提醒 → 状态记录与历史。由安装后的 `v0.1.0` 实机窗口截图、同一构建的全屏提醒离屏渲染与字幕合成，非连续屏幕录制；分镜与重录规则见 [docs/demo/README.md](docs/demo/README.md)。

## 功能点（V0.1）

- 每日规划：按时间段添加、编辑、删除任务并一次性保存；空名称、结束时间不晚于开始时间、时间段重叠在保存前校验。
- 后台调度：保存后自动安排提醒，关闭窗口不停止调度，登录时可自动启动。
- 开始提醒：任务开始时全屏展示角色与文字动画并播放开始提示音，约 3 秒自动退场，不抢键盘焦点，可点击提前关闭，按屏幕尺寸与方向自适应。
- 收尾提醒：结束前 5 分钟轻量提示并播放收尾提示音，不遮挡当前工作。
- 状态记录：任务结束时一次点击选择已完成、未完成或跳过，状态确认与记录成功分别播放对应提示音；相邻任务的状态确认与下一任务开始提醒合并，忽略不催促。
- 历史记录：按日期查看计划与状态，可手动修正并立即保存；未确认保持未确认，不会被自动标为已完成。
- 异常恢复：重启与睡眠唤醒后恢复调度，同一事件不重复触发，过期提醒不补弹。
- 提醒音效：开始、收尾、状态确认、继续提示与记录成功使用本机实时合成的轻柔玻璃铃声，不引入外部音频或语音；设置中可开关与试听，默认开启，暂停提醒时不播放。
- 菜单栏与设置：点击菜单栏图标弹出当天离当前时间最近的任务卡片，支持暂停提醒、登录启动、通知权限与数据目录；界面采用暖调液态玻璃风格（半透明材质、细描边高光与柔和分层阴影）；数据只保存在本机，无网络请求也能完整使用。

不做 AI 对话、账号体系、云同步与项目管理，也不做番茄钟、打卡、完成率统计和工作行为监控。完整需求见 [DayCue_PRD.md](DayCue_PRD.md)。

## 开源许可证

代码、文档与脚本采用 [MIT License](LICENSE)。[design/](design/README.md) 下的设计稿及其派生素材（角色图、应用图标、DMG 安装背景、提醒预览）不在 MIT 范围内，其中角色素材涉及第三方版权（牧濑红莉栖 / Steins;Gate 0）。所有者于 2026-12-14 决定将这些素材随 `v0.1.0` 分发，该决定不代表已获得权利人授权，也不授予他人复用许可；详见 [NOTICE.md](NOTICE.md)。

## 如何贡献

1. 阅读 [DayCue_PRD.md](DayCue_PRD.md) 与 [AGENTS.md](AGENTS.md)。
2. 大改动先开 Issue 对齐范围；V0.1 只做 F01–F08。
3. 本地验证：`swift build`、`swift test`、`bash verify/check-repo.sh`。
4. 行为改动附测试或实机证据；不提交密钥、本地数据、构建产物或新的未授权第三方素材。

详细约定见 [CONTRIBUTING.md](CONTRIBUTING.md)。
