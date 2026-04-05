# 配置表目录（tables）

本目录为 **Luban 导表 Excel 源数据** 根目录；各子目录内均有 **`README.md`**，说明该目录下每张表的字段含义与常用配置示例。

**表头约定**：第 1～3 行为 `##var` / `##type` / `##group`；第 4 行 **`##comment`** 为各列**中文备注**（Luban 忽略）；**数据从第 5 行起**（校验脚本如 `validate_stats_tables.py` / `validate_buff_tables.py` / `validate_skill_tables.py` 均从第 5 行读数据）。

- **物品**三张表：重新跑 `bootstrap_item_tables.py` 后若无注释行，执行 `tools/python/py312/python.exe tools/luban/ensure_item_tables_comment_row.py` 自动补全。
- **Buff / 技能 / Stats（角色·敌人·关卡）**：仓库内 xlsx 已含 `##comment` 行。

| 子目录 | 系统 | 导表入口 |
|--------|------|----------|
| [buffs/](buffs/README.md) | Buff | `tools/luban/gen.bat` |
| [abilities/](abilities/README.md) | 技能主表 | `tools/luban/gen_skill.bat` |
| [attribute/](attribute/README.md) | 属性 3 选 1 池（与技能同管线） | `tools/luban/gen_skill.bat` |
| [characters/](characters/README.md) | 角色/职业数值 | `tools/luban/gen_stats.bat` |
| [enemies/](enemies/README.md) | 敌人 | `tools/luban/gen_stats.bat` |
| [levels/](levels/README.md) | 关卡 | `tools/luban/gen_stats.bat` |
| [tasks/](tasks/README.md) | 任务 | `tools/luban/gen_stats.bat` |
| [items/](items/README.md) | 物品 | `tools/luban/gen_item.bat` |

统一入口（按 `git status` 识别变更）：`tools/luban/run_all_export.bat` 或编辑器 **Luban / 导表生成**。

更完整的流程与约束见：`学习报告/系统指南/统一导表与回写说明.md`。
