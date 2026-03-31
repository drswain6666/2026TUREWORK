# Skill 配置数据流程文档

本文档说明技能配置化改造后的主流程：Excel -> Luban -> `skill_db.json` -> 技能 `.tres`。

## 1. 当前目标与规则

- 技能主 ID 统一为数值字符串，区间从 `20001` 开始。
- Excel 为技能配置权威源，`.tres` 为调试与运行时资源镜像。
- 导表时会自动把 Excel 关键字段回写到技能 `AbilityStats` 资源。

## 2. 表结构

## 2.1 `tables/abilities/skill_base.xlsx`

- 一行一个技能基础配置；主键为 **`(skill_id, level)`**（与 Luban `SkillBaseRow` 一致）。**`skill_type` 列在表中靠前**（紧跟 `description`），与 `skill_schema.xml` 列顺序一致。
- 关键字段（与 `tools/luban/schema/skill_schema.xml` 中 `SkillBaseRow` 对齐）：
  - `skill_id`、`level`
  - `skill_name`、`description`
  - `skill_type`：如 `basic_attack`、`passive_ability`、**`hero_passive_skill`**（英雄初始被动，推荐）、`active_skill`、`passive_skill`、`sustained_skill`（校验见 `validate_skill_tables.py`）
  - `cooldown`、`windup_duration`、`active_duration`、`recovery_duration`、`can_move_during_recovery`
  - `energy_cost`（技能施放/开关一次的能量消耗）
  - `tracking_range`、`ability_range`
  - `icon_path`、`stats_path`、`ability_scene_path`
  - `damage_strategy_json`、`parameters_json`
- **被动语义**：不再使用表列 `is_passive`，由 `skill_type` 表达；运行时 `AbilityStats.is_passive` 仍由同步脚本按类型推导写入。
- **持续技能专用键**（`skill_type = sustained_skill`）：写入 **`parameters_json`**（键名 `sustained_energy_drain_per_second` 等），**不**再使用表级 `sustained_*` 列；详见 `tables/abilities/README.md`。

> 主表路径为 **`tables/abilities/skill_base.xlsx`**。若因环境原因暂时无法跑 Luban、只能改中间产物时，可维护 `tools/luban/generated_skill/tb_skill_base.json` 并执行 `merge_luban_json_to_skill_db.py` 与 `sync_skill_json_to_tres.py` 同步；**正常流程仍以 Excel 为准**，改表后跑 **`gen_skill.bat` / `run_all_export.bat`** 覆盖生成物（见 `.cursorrules` §11）。

### `icon_path` 填写规范（预检 enforced）

- **必填**：每行技能须有有效图标路径（HUD/技能栏展示）。
- 必须以 `res://` 开头。
- 使用 Raven 免费图标包时，推荐前缀：`res://assets/icon/Separated Files/64x64/`（如 `fc0001.png`）。
- **禁止**再使用已废弃路径段 `.../textures/icon/Free - Raven Fantasy Icons/...`；`validate_skill_tables.py` 会报错。

## 2.2 `tables/abilities/skill_bindings.xlsx`

- 描述实体技能槽位与技能 ID 的映射关系。
- 关键字段：
  - `owner_id`
  - `owner_scene_path`
  - `slot_name`（`basic_attack`、`passive_ability`、`slot_1`~`slot_4`）
  - `skill_id`
  - `skill_scene_path`

## 3. 导表入口

- 终端/双击：`tools/luban/run_all_export.bat`（统一入口，自动识别系统）
- 编辑器菜单：`Luban/导表生成`
- （保留）仅技能导表脚本：`tools/luban/gen_skill.bat`

执行步骤：

1. `validate_skill_tables.py` 预检 Excel。
2. Luban 使用 `skill_luban.conf` + `schema/skill_schema.xml` 导出中间 JSON 到 `tools/luban/generated_skill`。
3. `check_excel_skill_tres_conflicts.py` 对比 Excel 与 `.tres`（仅提示）。
4. `merge_luban_json_to_skill_db.py` 生成 `resources/luban_json/skill_db.json`。
5. `sync_skill_json_to_tres.py` 回写技能 `.tres`（以 Excel 为准）。

## 4. 技能 ID 迁移

- 一次性迁移脚本：`tools/luban/migrate_skills_to_numeric_and_generate_excel.py`
- 脚本能力：
  - 将旧技能 stats 资源重命名为 `20001+`。
  - 全局更新场景中的 stats 路径引用。
  - 写入/更新 `AbilityStats.skill_id`。
  - 生成 `skill_base.xlsx`、`skill_bindings.xlsx` 初始化内容。

## 5. `.tres` 回写 Excel（技能）

- 终端/双击：`tools/luban/run_all_tres_sync.bat`（统一入口）
- 编辑器菜单：`Luban/.tres回写`
- （仅技能）回写脚本：`tools/luban/sync_skill_tres_to_excel.py`

回写到 `skill_base.xlsx` 的字段（与 `sync_skill_tres_to_excel.py` 中 `fields` 一致；缺失列会 `_ensure_column` 自动补列）：
- `skill_name`、`description`、`skill_type`
- `cooldown`、`windup_duration`、`active_duration`、`recovery_duration`、`can_move_during_recovery`
- `energy_cost`、`tracking_range`、`ability_range`
- `parameters_json`（持续技的 `sustained_*` 从 `.tres` 合并进此 JSON）、`damage_strategy_json`

另：`stats_path` 在可解析时也会回写，便于对齐资源路径。

## 6. 日常修改建议

1. 在 Excel 修改技能数值和绑定关系。
2. 点击 `Luban/预检Skill配置`，先修完报错。
3. 点击 `Luban/导表生成skill_db`。
4. 进游戏验证技能表现。
5. 验证通过后再提交 Git。
