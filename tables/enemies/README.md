# 敌人（Enemies）配置表说明

本目录由 **Stats 导表链路** 处理（`gen_stats.bat`）。表头：`##var` / `##type` / `##group`；第 4 行 `##comment`；**数据从第 5 行起**（`validate_stats_tables.py`）。

---

## `monster_base.xlsx` — 怪物数值与场景（MonsterBaseRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `monster_id` | int | 怪物配置 ID（>0） |
| `monster_level` | int | 怪物等级（>0） |
| `monster_name` | string | 显示名/备注 |
| `stats_path` | string | 敌人属性资源 `res://resources/stats/enemies/...` |
| `enemy_scene_path` | string | 敌人场景 `.tscn` |
| `movement_type` | int | 移动形态：`0` 地面、`1` 飞行（与 `EnemyStats.MovementType` 一致） |
| `max_health` | float | 最大生命 |
| `speed` | float | 移动速度 |
| `attack_power` | float | 攻击力 |
| `attack_speed` | float | 攻击速度 |
| `defense` | float | 防御 |
| `crit_rate` / `crit_damage` | float | 暴击相关 |
| `energy_max` / `energy_current` | float | 能量 |
| `energy_regen_per_second` | float | 能量恢复 |
| `exp_reward` | int | 击败经验奖励 |

**约束**：`(monster_id, monster_level)` 组合唯一。

**在 Godot 里改 `resources/stats/enemies/{id}.tres` 完全可以**（这正是 `.tres` 便于试数的好处）。注意两点：

1. **与 Excel 权威同步**：改完 `.tres` 后请跑 **`tools/luban/run_all_tres_sync.bat`**（或 Godot **Luban / .tres回写**），由 `sync_stats_tres_to_excel.py` 把数值写回 **`monster_base.xlsx`**。否则下一次 **`run_all_export` / 导表** 会按表重新生成 `.tres`，编辑器里未回写的改动会被覆盖。
2. **子资源完整性**：每级数值在 `LevelEntry_*` 里；若某级子资源缺 `speed`/`max_health` 等行，运行时会退回 `LevelBaseStatsEntry` 脚本默认（如 `speed=300`）。合并导出后可用 `validate_stats_tres_level_entries.py`（`run_all_export` 已挂）做门禁；若报错，再跑一次 `sync_stats_json_to_tres.py` 与合并 JSON 对齐即可。

---

## `monster_drop_package.xlsx` — 怪物绑定掉落包（MonsterDropPackageRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `monster_id` | int | 须存在于 `monster_base`（与等级无关，按配置 ID） |
| `package_id` | **int** | 对应 `drop_package_base.xlsx` 的 `package_id`（正整数）；同一怪物可多行绑定多个包 |

随机概率由掉落包内 `package_total_weight` 与条目 `weight` 表达（见 `tables/items/README.md`），**不在本表做额外掉率列**。

测试用绑定行可由 `tools/luban/seed_loot_chest_test_data.py` 写入本表（与 `drop_package_*` 同源流程）；**勿**在 GDScript 里写死 `package_id`。

---

## `enemy_skill_priority.xlsx` — 敌人技能优先级 AI（EnemySkillPriorityRow）

与 `monster_base.xlsx` 同一套 **Stats / `gen_stats.bat`** 管线导出；合并进 `resources/luban_json/enemies_db.json` 的 `enemy_skill_priorities`，并由 `sync_stats_json_to_tres.py` 生成：

- `resources/stats/enemies/ai/{monster_id}_skill_priority.tres`
- 并在对应 `EnemyStats`（`resources/stats/enemies/{monster_id}.tres`）上写入 `skill_priority_profile` 引用。

运行时由敌人实体 `Enemy` 在 `_ready` 中把 `EnemyStats.skill_priority_profile` 赋给 `AbilityController.enemy_skill_priority_profile`。

| 字段 | 类型 | 含义 |
|------|------|------|
| `monster_id` | int | 须存在于 `monster_base.xlsx` |
| `skill_id` | string | 与场上 Ability 的 `stats.skill_id` 一致 |
| `priority` | int | 越大越优先尝试 |
| `enabled` | bool | `false` 时 AI 跳过该条 |

**说明**：`monster_base` 中出现的每个 `monster_id` 在合并后都会有 `enemy_skill_priorities` 条目；未在表中配置任何行时对应列表为空（空 `entries` 的 profile）。

可选用 `tools/luban/bootstrap_enemy_skill_priority_xlsx.py` 生成/覆盖该表骨架。

**`.tres` 回写**：在编辑器中修改 `resources/stats/enemies/ai/{monster_id}_skill_priority.tres` 后，执行 **`tools/luban/run_all_tres_sync.bat`**（或 Godot **Luban/.tres回写**）时，由 `sync_stats_tres_to_excel.py` 将上述 AI 资源合并回 `enemy_skill_priority.xlsx`（未单独提供 `*_skill_priority.tres` 的怪物 ID 仍保留表内原有行）。

---

## 常用配置示例

### 1）普通小怪

- `monster_id=40001`，`monster_level=1`
- `enemy_scene_path` 指向 `entities/enemies/...` 下场景
- `stats_path` 指向对应 `.tres`
- `exp_reward` 设为小整数（如 10）

### 2）同一怪物高等级变体

- 保留同一 `monster_id`，增大 `monster_level`，提高 `max_health`、`attack_power`，可换 `stats_path` 若分级资源分离

### 3）Boss

- 单独 `monster_id`，`max_health` / `attack_power` 显著提高，`exp_reward` 加大

---

## 与关卡的关系

关卡刷怪在 `tables/levels` 中通过 `monster_id` + `monster_level` 引用本表行（见 `level_monster_group`）。

---

## 导表

- `tools/luban/gen_stats.bat` 或 `run_all_export.bat`（变更 `tables/enemies/*.xlsx`）
