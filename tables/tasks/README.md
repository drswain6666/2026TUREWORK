# 任务（Tasks）配置表说明

本目录由 `tools/luban/gen_stats.bat` 导出，表头遵循 Luban 规范：

- 第 1 行：`##var`
- 第 2 行：`##type`
- 第 3 行：`##group`
- 第 4 行：`##comment`（中文备注）
- 第 5 行起：数据行

## `task_base.xlsx`（任务主表）


| 字段                  | 类型     | 说明                                              |
| ------------------- | ------ | ----------------------------------------------- |
| `task_id`           | int    | 任务唯一ID                                          |
| `task_type`         | int    | 任务类型：`1=击杀怪物`，`2=到达地点`                          |
| `task_desc`         | string | 战斗界面显示的任务描述                                     |
| `reward_grant_mode` | int    | 奖励发放模式：`1=每个小点发一次`，`2=全部完成发一次`                  |
| `reward_type`       | string | 奖励类型（英文）：如 `EXP` / `ITEM` / `PROGRESS` / `NONE` |
| `reward_value_1`    | string | 奖励参数1（如 `ITEM` 时填物品ID）                          |
| `reward_value_2`    | int    | 奖励参数2（如 `EXP` 时填经验值，`ITEM` 时填数量）                |
| `complete_param_1`  | string | 完成参数1（扩展字段）                                     |
| `complete_param_2`  | string | 完成参数2（扩展字段）                                     |
| `is_enabled`        | bool   | 是否启用任务                                          |


## `task_objective.xlsx`（任务小点）


| 字段                        | 类型    | 说明                     |
| ------------------------- | ----- | ---------------------- |
| `task_id`                 | int   | 关联 `task_base.task_id` |
| `objective_id`            | int   | 小点ID（同任务内唯一）           |
| `objective_order`         | int   | 小点顺序                   |
| `param_1_x` / `param_1_y` | float | 小点坐标                   |
| `param_2_monster_id`      | int   | 怪物ID（击杀任务使用）           |
| `param_2_monster_level`   | int   | 怪物等级（击杀任务使用）           |

关卡进度仅在 `level_task_chain` 的 `progress_on_start` / `progress_on_success` / `progress_on_fail` 以及任务奖励 `PROGRESS` 中推进，完成单个小点不会单独增加关卡进度。

到达判定半径、停留秒数、指引留白与刷新间隔等**固定玩法参数**已不在本目录表中维护，见脚本 `LevelTaskManager` 中的 `DEFAULT_*` 常量及 `reach_task_zone_location_preview` 场景上的任务地点环导出。

## `level_task_chain.xlsx`（关卡任务链）

与 `task_base` / `task_objective` 同目录，用于按关卡串联任务：

- `level_id`：关卡ID
- `chain_id`：任务链ID
- `task_order`：链内顺序
- `task_id`：关联任务
- `time_limit_seconds`：任务时限（`<=0` 表示无限）
- `progress_on_start` / `progress_on_success` / `progress_on_fail`：任务开始/成功/失败时推进值

## 初始化空表

```
tools/python/py312/python.exe tools/luban/bootstrap_task_tables.py
```

