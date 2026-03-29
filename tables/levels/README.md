# 关卡（Levels）配置表说明

本目录由 **Stats 导表链路** 处理（`gen_stats.bat`）。表头：`##var` / `##type` / `##group`；第 4 行 `##comment`；**数据从第 5 行起**（`validate_stats_tables.py`）。

关卡数据描述：**地图边界、波次时间轴、批次触发、每组刷什么怪、出生点**。与 `tables/enemies/monster_base.xlsx` 通过 `monster_id` + `monster_level` 关联。

---

## `level_base.xlsx` — 关卡主信息（LevelBaseRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `level_id` | int | 关卡唯一 ID |
| `level_name` | string | 关卡名 |
| `level_config_path` | string | 关卡配置资源 `res://...`（如 `LevelConfig`） |
| `map_scene` | string | 地图场景 `res://` |
| `x_min` / `x_max` / `y_min` / `y_max` | float | 关卡逻辑边界（世界坐标） |
| `global_screen_hard_limit` | int | 屏幕内硬上限等全局刷怪限制 |
| `global_spawn_warning_seconds` | float | 刷怪预警时间 |
| `global_min_face_distance` | float | 朝向/站位相关最小距离 |
| `global_min_monster_spacing` | float | 怪之间最小间距 |
| `global_safe_zone_radius` | float | 安全区半径 |
| `global_face_adjust_range` | float | 朝向修正范围 |
| `global_spawn_timeout_seconds` | float | 刷怪超时 |

---

## `level_wave.xlsx` — 波次（LevelWaveRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `level_id` | int | 所属关卡 |
| `wave_id` | int | 波次唯一 ID（跨关卡建议全局唯一，便于批次引用） |
| `wave_index` | int | 关卡内波次顺序 |
| `survival_duration_seconds` | float | 生存/限时秒数（玩法相关） |
| `timeline_mode` | string | 时间轴模式（如固定间隔、时间线等，与代码枚举一致） |
| `fixed_interval_seconds` | float | 固定间隔刷怪时的间隔 |
| `fixed_interval_spawn_count` | int | 每间隔刷出数量（依模式而定） |

---

## `level_batch.xlsx` — 批次（LevelBatchRow）

一波内可分多批次，按时间或顺序触发。

| 字段 | 类型 | 含义 |
|------|------|------|
| `wave_id` | int | 所属波次 |
| `batch_id` | int | 批次唯一 ID |
| `batch_order` | int | 批次顺序 |
| `batch_mode` | string | 批次模式（与玩法代码一致） |
| `trigger_time_seconds` | float | 触发时间（秒，自波开始或相对时间以代码为准） |

---

## `level_monster_group.xlsx` — 刷怪组（LevelMonsterGroupRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `batch_id` | int | 所属批次 |
| `group_id` | int | 组 ID（同批次可多组） |
| `monster_id` | int | 对应 `monster_base` |
| `monster_level` | int | 怪物等级 |
| `spawn_count` | int | 本组生成数量 |

---

## `level_spawn_point.xlsx` — 出生点（LevelSpawnPointRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `level_id` | int | 关卡 ID |
| `point_id` | string | 点标识（供逻辑引用） |
| `x` / `y` | float | 世界坐标 |

---

## 常用配置示例

### 1）单关卡 + 单波 + 单批 + 一组怪

1. `level_base`：新建 `level_id`，填边界与 `map_scene`、`level_config_path`
2. `level_wave`：`level_id` 同上，`wave_id` 新号，`wave_index=1`
3. `level_batch`：`wave_id` 同上，`batch_id` 新号，`batch_order=1`，`trigger_time_seconds=0`
4. `level_monster_group`：`batch_id` 同上，填 `monster_id`、`monster_level`、`spawn_count`
5. 如需固定出生点，在 `level_spawn_point` 为同一 `level_id` 加点

### 2）分两波

- 两条 `level_wave` 记录同一 `level_id`，`wave_index` 递增，不同 `wave_id`
- 每波各自 `level_batch` → `level_monster_group`

### 3）同批多组怪

- 同一 `batch_id` 下多行 `level_monster_group`，改 `group_id` 区分

---

## 导表

- `tools/luban/gen_stats.bat` 或 `run_all_export.bat`（变更 `tables/levels/*.xlsx`）
