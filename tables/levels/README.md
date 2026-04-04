# 关卡（Levels）配置表说明

本目录由 **Stats 导表链路** 处理（`gen_stats.bat`）。表头：`##var` / `##type` / `##group`；第 4 行 `##comment`；**数据从第 5 行起**（`validate_stats_tables.py`）。

关卡数据描述：**地图边界、波次时间轴、批次触发、每组刷什么怪、出生点**。与 `tables/enemies/monster_base.xlsx` 通过 `monster_id` + `monster_level` 关联。

**全局性能 / LOD**：`level_performance_defaults.xlsx` 提供全关卡共用的 `LevelConfig`「Performance Budget」字段（同屏上限、远近圈、视距与 tick 等）。`level_base.xlsx` 不再逐关配置这些内容；导表后写入各关卡的 `.tres`。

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
| `spawn_interval_seconds` | float | 刷怪间隔（秒） |
| `auto_complete_after_seconds` | float | 自动通关延后（秒），0 表示不启用 |

---

## `level_performance_defaults.xlsx` — 全局性能 / LOD（LevelPerformanceDefaultsRow）

**仅一行数据**，`config_key` 必须为 `default`。合并进 `levels_db.json` 的 `level_performance_defaults`，经 `gen_stats` 写入**每个**关卡 `LevelConfig` `.tres` 的 **Performance Budget** 段；运行时由 `LevelConfig` 读出。

### 是否都在用？

除 `config_key` 外，**其余 18 个字段在运行时都有引用**：

- **`max_alive_enemies`**：`EnemyLevelManager` 通过 `LevelConfig.resolve_max_alive_enemies()` 限制场上存活敌数量（刷怪上限），见 `src/content/scenes/play_scene/levels/enemy_level_manager.gd`。
- **其余 17 项**：在 `EnemyLODController._apply_level_config_overrides()` 中从 `LevelConfig` 拷入，驱动距离分档、FSM 节流、可见预算与碰撞简化等逻辑，见 `src/framework/components/enemy_lod_controller.gd`（文件头注释概括了 LOD 设计意图）。

### 参数用途说明（与实现对齐）

| 字段 | 类型 | 具体用途 |
|------|------|----------|
| `config_key` | string | 导表用；合并时丢弃，须为 `default`。 |
| `max_alive_enemies` | int | 全场存活敌人数量硬上限，达到后不再刷怪。 |
| `max_active_enemies` | int | 按与玩家距离排序后，仅前 N 名敌人保持「高活跃」模拟（含 FSM 正常间隔）；超出者进入非活跃档。 |
| `inactive_enemy_interval` | int | 非活跃敌人的 FSM `physics_update` 节流间隔（帧），数值越大 AI 越省。 |
| `enemy_near_radius` | float | 与玩家距离平方小于该半径平方时，视为「近」档（未在镜头内时仍用近/中/远三档）。 |
| `enemy_medium_radius` | float | 「中」档外边界；更远为「远」档。须 ≥ `enemy_near_radius`。 |
| `enemy_near_interval` | int | 近档更新一次（1=每帧）。 |时 FSM 每多少物理帧
| `enemy_medium_interval` | int | 中档基础间隔；会与 `enemy_visual_medium_interval` 取较大值参与计算。 |
| `enemy_far_interval` | int | 远档 FSM 间隔。 |
| `enemy_crowd_collision_radius` | float | 不在相机视野内时，仅在与玩家距离小于该半径内的敌人保留敌体碰撞，其余关碰撞以减负。 |
| `enemy_visual_range_margin` | float | 在相机可见矩形基础上四向扩展的像素边距，用于判定「是否在镜头相关 LOD 路径」。 |
| `enemy_full_detail_radius` | float | 镜头内：距玩家小于该半径（或可见排名在预算内）时走最高 FSM 更新频率。 |
| `enemy_max_full_detail_visible` | int | 镜头内按距离排序后，前多少名敌人可与「全细节半径」同等待遇（高 FSM 频率）。 |
| `enemy_max_medium_detail_visible` | int | 镜头内可见排名中，次一档预算人数上限；区间内用 `enemy_visual_medium_interval` 等参与节流。 |
| `enemy_max_collision_visible` | int | 镜头内且超出全细节半径时，仍保留敌体碰撞的排名上限。 |
| `enemy_visual_medium_interval` | int | 镜头内中档、或镜头外中距时的 FSM 间隔下界（与 `medium_interval` 等组合）。 |
| `enemy_visual_crowd_interval` | int | 镜头内「人群」档 FSM 间隔下界（与 `medium_interval` 组合）。 |
| `freeze_inactive_enemy_motion` | bool | 非活跃时是否冻结位移（`MoverComponent` 停、可选 `set_motion_frozen`）。 |
| `disable_inactive_enemy_sensor` | bool | 非活跃时是否关闭 `SensorComponent.monitoring` 并清感知缓存（活跃时再打开）。 |

更细的档位组合见 `enemy_lod_controller.gd` 中 `_update_lod()` 对 `interval`、`enemy_body_collision_enabled` 的分支。

Excel 第 4 行 `##comment` 为列旁短注；**完整行为说明以本节与上述脚本为准**。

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

## `level_chest_spawn_point.xlsx` — 宝箱专用出生点（**与上表共用 Luban 行类型 `LevelSpawnPointRow`**）

列与 `level_spawn_point` 完全一致；导表产出独立 JSON，合并入 `levels_db.json` 的 `level_chest_spawn_points`；同步到 `LevelConfig.configured_chest_spawn_points`（资源仍为 `SpawnPointConfig`）。

---

## `level_chest_schedule.xlsx` — 宝箱刷新计划（LevelChestScheduleRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `level_id` | int | 关卡 ID |
| `schedule_id` | int | 计划唯一 ID（>0） |
| `spawn_point_ids` | string | 英文逗号分隔的 `point_id`，引用 `level_chest_spawn_point` |
| `time_mode` | int | `0=FIXED_TIME`（到点触发一次），`1=INTERVAL`（每隔 `time_value` 秒） |
| `time_value` | float | 秒；`FIXED_TIME` 且为 0 表示开局尽快触发 |
| `spawn_mode` | int | `0=FIXED`（所列点各刷一个），`1=PROBABILITY`（随机一点再以 `probability` 判定） |
| `probability` | float | 0～1，`PROBABILITY` 模式用 |
| `chest_scene_path` | string | 宝箱场景 `res://` |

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
