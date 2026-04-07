# Buff 配置表说明

本目录为 **Buff 系统** 的 Luban 表源（Excel）。表头：第 1～3 行 `##var` / `##type` / `##group`；第 4 行 **`##comment`**（各列**中文列说明**）。**数据从第 5 行起**（`validate_buff_tables.py`）。

完整数据流见：`学习报告/系统指南/Buff配置数据流程文档.md`。

---

## `buff_base.xlsx` — Buff 主表

| 字段 | 类型 | 含义 |
|------|------|------|
| `buff_id` | string | 唯一 ID，建议数字字符串（如 `1001`），与 `.tres` / 代码引用一致 |
| `buff_name` | string | 显示名 |
| `description` | string | Tooltip / 描述 |
| `icon_path` | string | 图标 `res://` 路径；可空；须符合 `tools/luban/luban_asset_paths.py` 规则 |
| `buff_type` | BuffType | `BUFF` / `DEBUFF` / `HIDDEN` |
| `duration` | float | 持续时间（秒）；`-1` 表示永久 |
| `max_stacks` | int | 最大层数 |
| `stack_behavior` | StackBehavior | `REFRESH` / `EXTEND` / `STACK` / `INDEPENDENT` / `DENY` |
| `is_dispellable` | bool | 是否可被驱散（净化等逻辑会参考） |
| `show_float_text` | bool | 是否显示飘字 |
| `float_text_content` | string | 飘字文案（可空则用 `buff_name`） |
| `float_text_animation` | string | 飘字动画名（可空用默认） |
| `float_text_color` | string | 颜色；可空或 `Color(r,g,b,a)` 形式，见现有表 |
| `vfx_scene` | string | 特效场景 `res://` 路径，可空 |
| `vfx_offset_x` / `vfx_offset_y` | float | 特效偏移 |
| `vfx_scale_x` / `vfx_scale_y` | float | 特效缩放 |
| `sfx_apply` / `sfx_remove` | string | 音效资源路径，可空 |

---

## `buff_effects.xlsx` — Buff 效果行表

同一 `buff_id` 可有多行，由 `effect_order` + `effect_type` 组合；同一组合下 `param_key` 不可重复。

| 字段 | 类型 | 含义 |
|------|------|------|
| `buff_id` | string | 对应 `buff_base` |
| `effect_order` | int | 执行顺序（越小越先） |
| `effect_type` | string | 效果脚本名（无 `.gd`），见下表 |
| `enabled` | bool | 是否启用 |
| `param_key` | string | 参数名（对应效果脚本的 `@export` 或约定键） |
| `param_type` | string | `string` / `float` / `int` / `bool` / `json` 等 |
| `param_value` | string | 参数值；`json` 类型填 JSON 字符串 |

### 常用 `effect_type`（与 `src/framework/buffs/effects/` 下脚本对应）

| effect_type | 说明 |
|-------------|------|
| `stat_modifier_effect` | 属性修饰；常用 `modifiers` 等，见现有 Buff 与 `sync_tres_to_excel` |
| `heal_over_time_effect` | 周期治疗：`heal_per_tick`、`tick_interval`、`scale_with_stacks` |
| `damage_over_time_effect` | 周期伤害 |
| `cleanse_debuff_effect` | 驱散可驱散 DEBUFF（一般无参） |
| `consume_on_hit_effect` | 命中消耗层数等 |
| `duration_vfx_effect` / `weapon_glow_effect` / `trail_effect` | 表现类 |
| `follow_camera_zoom_effect` | 本地玩家跟随相机缩放（经总线）；`zoom_delta`（float），**加在场景基础 zoom 上**；**负值拉远**、正值拉近（与 `Camera2D.zoom` 一致） |

具体 `param_key` 以各效果脚本的导出字段为准，可参考 `resources/stats/buffs/*.tres` 或导表回写结果。

---

## 常用配置示例（概念示例）

### 1）短时增益：攻击力 +10%，持续 8 秒

- **buff_base**：`buff_type=BUFF`，`duration=8`，`stack_behavior=REFRESH`，`is_dispellable=true`
- **buff_effects**：`effect_type=stat_modifier_effect`，用 `json` 类型配置 `modifiers` 数组（与现有 `1014` 类 Buff 相同结构）

### 2）持续回血药水

- **buff_base**：`duration=10`，`buff_type=BUFF`
- **buff_effects**：`effect_type=heal_over_time_effect`，`heal_per_tick`（float）、`tick_interval`（float）

### 3）中毒 DoT

- **buff_base**：`buff_type=DEBUFF`，`duration=3`
- **buff_effects**：`effect_type=damage_over_time_effect`，配置每秒伤害等参数

### 4）净化（瞬发，不占 Buff 栏位）

- **buff_base**：`buff_type=HIDDEN`，`duration=0.1`，`stack_behavior=DENY`，`show_float_text=false`
- **buff_effects**：单行 `effect_type=cleanse_debuff_effect`，可无 `param_key`

---

## 导表与运行时

- 导表：`tools/luban/gen.bat` 或编辑器 `Luban/导表生成`（若 `git status` 含本目录 xlsx）
- 运行时 Buff 定义以 `resources/stats/buffs/**/*.tres` 为准（`BuffRepository` 扫描）
