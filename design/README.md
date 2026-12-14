# 设计稿索引

这里保存 DayCue（日序）V0.1 的 6 张设计参考图。它们用于统一视觉方向和后续实现，不改变 [PRD](../DayCue_PRD.md) 的功能范围。

| 文件 | 内容 | 在 V0.1 中的用途 |
| --- | --- | --- |
| [01-today-plan.png](01-today-plan.png) | 今日计划主界面，1672×941 | 视觉参考：奶白背景、暖橘强调色、单列任务时间线、清晰留白。侧栏的任务库、专注统计、数据回顾、标签管理，以及今日重点、快捷操作等元素不在 PRD 范围内，不实现。 |
| [02-history.png](02-history.png) | 历史记录界面，1672×941 | 视觉参考：按日期展示任务与状态。周/月视图、搜索、标签管理、当日笔记不在 PRD 范围内，不实现。 |
| [03-reminder-storyboard.png](03-reminder-storyboard.png) | 全屏提醒动画分镜，1672×941 | 五拍分镜（0.0–3.0 秒）：启动入场，角色出场，任务呈现，确认与反馈，自动退场。实现为 `DayCuePresentation` 的 3 秒全屏提醒，并按屏幕尺寸与横竖屏自适应；状态确认与动画时长分开处理，不要求在 3 秒内做选择。 |
| [04-character-kurisu.png](04-character-kurisu.png) | 牧濑红莉栖角色素材包，1536×1024 | 配色、三视图、表情与动作参考；应用内置的 `Resources/Assets/Characters/` 由该稿整理而来。按所有者 2026-12-14 的决定随 V0.1.0 使用和分发，见 [NOTICE.md](../NOTICE.md)。 |
| [05-installer-dmg.png](05-installer-dmg.png) | DMG 安装界面，1536×1024 | 拖拽安装窗口的视觉参考：DayCue.app 拖到 Applications，奶白与暖橘品牌体系。`scripts/make-dmg-background.swift` 据此生成 1536×960 背景图（144 DPI），窗口内不显示版本号角标。 |
| [06-app-icon.png](06-app-icon.png) | 应用图标原图，1254×1254 | 应用图标来源；`scripts/prepare-assets.swift` 由它生成 `AppIcon.icns`。 |

## 原始附件映射

| 现文件名 | 原始附件文件名 |
| --- | --- |
| `01-today-plan.png` | `10c4c730-e924-48e9-910e-dca49398eb17.png` |
| `02-history.png` | `0974aa10-8564-4986-8946-7cb26b9ab49d.png` |
| `03-reminder-storyboard.png` | `786959f2-f93b-4a01-84da-e91a6f19b43e.png` |
| `04-character-kurisu.png` | `ac38e09b-f760-43ef-972b-b93164735d38.png` |
| `05-installer-dmg.png` | `cfad3d20-bed4-492d-9a66-1f8571859601.png` |
| `06-app-icon.png` | `04967c3c-f7f6-4203-938c-8597e2f4cfce.png` |

## 授权说明

`design/` 下的图片及其衍生素材（应用内角色图、应用图标、DMG 安装背景、文档中的提醒预览图）不适用 MIT 许可证。角色素材涉及第三方版权，仓库所有者于 2026-12-14 明确决定将其直接用于 V0.1.0 并随仓库与 Release 分发；这不代表已取得权利人授权，详见 [NOTICE.md](../NOTICE.md)。
