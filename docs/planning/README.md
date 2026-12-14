---
doc_type: markdown
id: PLANS-INDEX
owner: lora-sys
status: active
---

# 规划文档

这里保存 DayCue V0.1 的规划与交付记录。事实来源是 [DayCue_PRD.md](../../DayCue_PRD.md) 与 [design/](../../design/README.md) 中的设计稿，PRD 与规划冲突时以 PRD 为准。

| 文档 | 内容 |
| --- | --- |
| [00-master-plan.md](00-master-plan.md) | 总体路线、阶段顺序、开放问题与风险汇总 |
| [01-architecture-and-data.md](01-architecture-and-data.md) | 技术栈、数据模型、模块边界、调度与异常恢复 |
| [02-interface-design-motion.md](02-interface-design-motion.md) | 日常界面、全屏提醒动效、角色与品牌资产 |
| [03-qa-release-open-source.md](03-qa-release-open-source.md) | 验证矩阵、打包签名、发布与开源合规 |

- 所有者：lora-sys。
- 状态：`v0.1.0` 已交付（2026-12-14），交付结论、已知限制与未验证项见 [总体规划](00-master-plan.md)。
- 验证入口：`bash verify/check-repo.sh` 与 `swift test`。
