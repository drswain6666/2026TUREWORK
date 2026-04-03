# 属性（升级 3 选 1）配置表

本目录存放 **等级提升时属性随机池** 等与「属性选择」相关的 Excel；与 `tables/abilities/` 下的技能主表分离，仍由 **同一套技能 Luban 管线**导出（`tools/luban/gen_skill.bat` / `run_all_export.bat`）。

## `attribute_pool.xlsx`

- **用途**：按 `character_id`（空=全英雄）、玩家等级区间、`stat_type` / `modify_layer` / `quality` / `value` / `weight` 定义池内条目；运行时合并进 `resources/luban_json/attribute_pool_db.json`。
- **表头约定**：与其它表一致，`##var` / `##type` / `##group` / `##comment`，数据自第 5 行起。
- **解锁等级**：在 `tables/abilities/skill_progression_constants.xlsx` 的 `attribute_select_unlock_level` 配置（见 `abilities/README.md`）。

改本目录下 xlsx 后请跑 **`gen_skill.bat`** 或统一 **`run_all_export.bat`**。
