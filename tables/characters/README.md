# 角色（Characters）配置表说明

本目录表由 **Stats 导表链路** 处理（`tools/luban/gen_stats.bat`），与 `tables/enemies`、`tables/levels` 共用 `stats_schema.xml`。

表头：`##var` / `##type` / `##group`；第 4 行 `##comment`（中文列说明）；**数据从第 5 行起**（`validate_stats_tables.py` 自第 5 行读数据）。

---

## `characters_base.xlsx` — 职业/角色等级数值（ProfessionBaseRow）

每行表示某 **`profession_id` + `level`** 的一条成长记录（与 `stats_path` 指向的详细 `.tres` 配合使用）。

| 字段 | 类型 | 含义 |
|------|------|------|
| `profession_id` | int | 职业/角色系 ID（>0） |
| `level` | int | 等级（>0） |
| `profession_name` | string | 职业显示名或备注 |
| `stats_path` | string | `CharacterStats` 等资源路径（`res://resources/stats/characters/...`） |
| `character_scene_path` | string | 角色实体场景 `res://` |
| `max_health` | float | 最大生命 |
| `speed` | float | 移动速度（项目内语义与关卡一致） |
| `attack_power` | float | 攻击力 |
| `attack_speed` | float | 攻击速度相关 |
| `defense` | float | 防御 |
| `crit_rate` | float | 暴击率 |
| `crit_damage` | float | 暴击伤害倍率 |
| `footstep_interval` | float | 脚步音效间隔等 |
| `shield_max` / `shield_current` | float | 护盾上限/初始 |
| `shield_regen_per_second` | float | 护盾每秒恢复 |
| `shield_unbroken_recovery_delay` | float | 未破盾恢复延迟 |
| `shield_broken_recovery_delay` | float | 破盾后恢复延迟 |
| `shield_type` | int | 护盾类型枚举值 |
| `shield_priority` | int | 护盾优先级 |
| `energy_max` / `energy_current` | float | 能量上限/初始 |
| `energy_regen_per_second` | float | 能量每秒恢复 |
| `health_regen_per_second` | float | 生命每秒恢复 |
| `attack_range_points` | float | 普攻射程相关（与关卡点值折算一致） |
| `magazine_max` | float | 弹匣容量（最大子弹数；**0** 表示该职业不走弹药/换弹） |
| `reserve_ammo_max` | float | 备弹上限 |
| `reload_time_seconds` | float | 换弹时长（秒） |

**约束**：`(profession_id, level)` 组合唯一。

弹药三列与 `stats_schema.xml` 的 `ProfessionBaseRow`、`LevelBaseStatsEntry`、运行时 `AmmoReloadComponent` 一致；改表后请跑 **`tools/luban/gen_stats.bat`**。编辑器改 `.tres` 回写主表请用 **`tools/luban/run_all_tres_sync.bat`**（或 `sync_stats_tres_to_excel.py`），再导表校验。

---

## `characters_level_exp.xlsx` — 升级经验（CharacterLevelExpRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `profession_id` | int | 职业 ID |
| `profession_name` | string | 名称（备注/展示） |
| `level` | int | 目标等级 |
| `required_exp` | int | 升到该等级所需经验（或累计规则以玩法代码为准） |

---

## `character_gameplay_constants.xlsx` — 全局角色玩法常量（CharacterGameplayConstantsRow）

**仅允许一行数据**，`config_key` 固定为 `default`。合并进 `resources/luban_json/characters_db.json` 的 `gameplay_constants` 字段；运行时由 [CharacterRepository] 读取。

| 字段 | 类型 | 含义 |
|------|------|------|
| `config_key` | string | 固定 `default` |
| `pickup_range` | float | 地面物品拾取距离（角色物理位置到掉落物，>0） |
| `move_target_tolerance` | float | 右键走过去拾取时，移动目标点与掉落点的允许偏差（>0） |

空表或缺文件时 `gen_stats` 预检会失败。可运行 `tools/luban/bootstrap_gameplay_constants_tables.py` 生成带默认值的表。

---

## 常用配置示例

### 1）新建职业第 1 级

- 在 `characters_base` 增加一行：`profession_id=30005`，`level=1`
- `stats_path` 指向新做的 `30005.tres`（或沿用命名规范）
- `character_scene_path` 指向英雄实体场景
- 填一套基础 `max_health`、`speed`、`attack_power` 等

### 2）同一职业升级

- 复制上一等级行，改 `level`、`required_exp`（若在经验表维护），并调整战斗数值列

### 3）仅改某一等级数值

- 定位 `(profession_id, level)` 行，改浮点列；若详细曲线在 `CharacterStats` 的 level 表里，需与 `stats_path` 资源一致

---

## 导表

- `tools/luban/gen_stats.bat` 或 `run_all_export.bat`（变更 `tables/characters/*.xlsx`）
