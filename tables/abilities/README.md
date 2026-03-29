# 技能（Abilities）配置表说明

本目录为 **技能系统** 的 Luban 表源（Excel）。表头：`##var` / `##type` / `##group`；第 4 行 `##comment`（中文列说明）；**数据从第 5 行起**（与 `validate_skill_tables.py` 一致）。

完整流程见：`学习报告/系统指南/Skill配置数据流程文档.md`。

---

## `skill_base.xlsx` — 技能等级主表

主键逻辑为 **`skill_id` + `level`**（同一技能多等级多行）。

| 字段 | 类型 | 含义 |
|------|------|------|
| `skill_id` | string | 技能唯一 ID（数字字符串常见） |
| `level` | int | 技能等级 |
| `skill_name` | string | 显示名 |
| `description` | string | 描述 |
| `icon_path` | string | 图标 `res://` 路径（常必填）；路径规则见 `luban_asset_paths.py` |
| `skill_type` | string | `basic_attack` / `passive_ability` / `active_skill` / `passive_skill` |
| `is_passive` | bool | 是否被动 |
| `cooldown` | float | 冷却（秒） |
| `windup_duration` | float | 前摇 |
| `active_duration` | float | 持续/活跃段 |
| `recovery_duration` | float | 后摇 |
| `can_move_during_recovery` | bool | 后摇期是否可移动 |
| `energy_cost` | float | 能量消耗 |
| `tracking_range` | float | 追踪/索敌相关距离 |
| `ability_range` | float | 技能作用距离 |
| `stats_path` | string | 指向 `AbilityStats` 等资源路径（`res://...`） |
| `ability_scene_path` | string | 技能表现/逻辑场景（`.tscn`） |
| `damage_strategy_json` | string | 伤害策略 JSON（结构见项目内已有技能与文档） |
| `parameters_json` | string | 技能参数 JSON（投射物速度、段数等，随技能而异） |

---

## `skill_bindings.xlsx` — 技能装配表

将技能挂到具体英雄/实体的槽位。

| 字段 | 类型 | 含义 |
|------|------|------|
| `owner_id` | string | 拥有者 ID（如英雄包 ID） |
| `owner_scene_path` | string | 拥有者场景 `res://` |
| `slot_name` | string | 槽位：`basic_attack`、`passive_ability`、`slot_1`～`slot_4` |
| `skill_id` | string | 对应 `skill_base` 的 `skill_id`（通常配合某一等级或默认等级策略以代码为准） |
| `skill_scene_path` | string | 该槽实例场景等（按项目约定） |

---

## `skill_progression_constants.xlsx` — 技能成长全局常量

通常单行或少量行。

| 字段 | 类型 | 含义 |
|------|------|------|
| `upgrade_cost_constant` | int | 升级消耗相关常量 |
| `initial_skill_points` | int | 初始技能点 |
| `skill_points_per_level` | int | 每级获得技能点 |

---

## 常用配置示例（概念）

### 1）主动技能某一等级

- `skill_type=active_skill`，`is_passive=false`
- 填 `cooldown`、`energy_cost`、`ability_range`
- `stats_path` 指向该等级 `AbilityStats` 的 `.tres`
- `ability_scene_path` 指向技能场景
- `damage_strategy_json` / `parameters_json` 复制同系技能改数值

### 2）普攻槽

- `skill_type=basic_attack`，绑定 `slot_name=basic_attack`
- 在 `skill_bindings` 中为对应 `owner_id` 指定 `skill_id` 与场景路径

### 3）被动

- `skill_type=passive_skill` 或 `passive_ability`，`is_passive=true`
- `cooldown` 常为 0；具体触发仍由 `ability_scene` 与组件逻辑决定

---

## 导表

- `tools/luban/gen_skill.bat` 或统一 `run_all_export.bat`（变更 `tables/abilities/*.xlsx` 时）
