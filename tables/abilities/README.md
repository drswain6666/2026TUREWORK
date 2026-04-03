# 技能（Abilities）配置表说明 — 策划用

本文档说明 **`tables/abilities/`** 下各 Excel **支持配置哪些内容、每个字段/参数在玩法上代表什么**。改表后请走导表（见文末）；技术流程见 `学习报告/系统指南/Skill配置数据流程文档.md`。

表头约定：`##var` / `##type` / `##group`；第 4 行 `##comment`；**数据从第 5 行起**。

---

## `skill_base.xlsx` — 技能等级主表

- **主键**：同一技能多等级多行，用 **`skill_id` + `level`** 区分。
- **列顺序**：与 `tools/luban/schema/skill_schema.xml` 一致；**先填 `skill_type`**，再按类型决定哪些列要重点填。

### 主表列说明（按列顺序）

| 字段 | 类型 | 策划含义（做什么用） |
|------|------|----------------------|
| `skill_id` | string | 技能在配置里的**唯一 ID**（常用数字字符串，如 `21112`）。程序、绑定表、资源路径会引用它。 |
| `level` | int | **该行的技能等级**（1～最大级）。成长技能每个等级一行，数值可逐级不同。 |
| `skill_name` | string | **技能显示名**（技能栏、说明面板等）。 |
| `description` | string | **技能说明文案**（可多行，给玩家看的描述）。 |
| `skill_type` | string | **技能类别**，决定成长规则、槽位限制、是否走持续技逻辑等。允许值见下表 **「skill_type 取值说明」**。 |
| `cooldown` | float | **冷却时间（秒）**。技能进入冷却后的等待时间。**`-1`** 在部分技能上表示「不按普通冷却条限制」（具体以持续技/程序为准）；一般主动技填 **≥0** 的秒数。持续开关技：**关闭**后再次开启前通常走本列冷却。 |
| `windup_duration` | float | **前摇（秒）**：从按下/开始施放到**真正打出效果**之间的硬直，用于对齐动画与判定时机。 |
| `active_duration` | float | **生效段（秒）**：伤害窗、引导、多段判定等「正在起作用」的时间段（按技能实现为准，很多技能填 `0`）。 |
| `recovery_duration` | float | **后摇（秒）**：效果结束后的收招硬直。 |
| `can_move_during_recovery` | bool | **后摇期间是否允许移动**：`true` 可走位/可被取消感更强；`false` 则后摇内更「锁身」。 |
| `energy_cost` | float | **能量消耗**：一次**施放或一次开关动作**立即扣除的能量（与「每秒扣」不同）。**持续技**开启时若需要**先扣一截蓝**可填这里；若只靠持续扣蓝可填 `0`。单位与角色能量条一致。 |
| `tracking_range` | float | **索敌/感知距离（像素）**。项目约定：**主要对普攻（`basic_attack`）有意义**；其它类型技能常填 `0` 或沿用美术/程序默认。 |
| `ability_range` | float | **施法/生效距离（像素）**：角色与目标或落点的大致有效距离，用于走位停下、指示器等（具体以技能组件为准）。 |
| `icon_path` | string | **技能图标**资源路径，须 **`res://` 开头**；预检会校验路径。 |
| `stats_path` | string | **本行等级对应的 `AbilityStats` 资源**（`.tres`），`res://` 路径；导表会用来对齐等级切片。 |
| `ability_scene_path` | string | **技能逻辑/表现场景**（`.tscn`），内含 `Ability` 与子组件（目标选择、伤害、特效等）。 |
| `damage_strategy_json` | string | **伤害如何计算**的 JSON（基础伤害、攻击力加成、缩放来源等）。结构需与同项目已有技能一致；不懂时可**复制同类技能再改数**。与 `AbilityStats.damage_strategy` 对应。 |
| `parameters_json` | string | **扩展参数**：JSON 字符串。**通用玩法参数**（仅填程序/组件已接线的键，见下文）与 **持续技专用参数**（见 **「parameters_json 详解」**）都写在这里；**不要**在表里为持续技再开单独列。 |

---

### `skill_type` 取值说明（策划选型）

| 取值 | 含义概要 |
|------|----------|
| `basic_attack` | **普攻**；绑定槽位一般为 `basic_attack`。 |
| `passive_ability` | **英雄初始被动**（旧写法）；与 `hero_passive_skill` 在**成长规则上等价**。 |
| `hero_passive_skill` | **英雄初始被动**（推荐写法）；绑定 `passive_ability` 槽；**开局即满级，不消耗技能点升级**。 |
| `active_skill` | **技能栏主动技**；一般需技能点解锁升级（以程序成长规则为准）。 |
| `passive_skill` | **技能栏被动**（可升级类被动），与「初始被动」不同。 |
| `sustained_skill` | **持续开关技**（如开关 BUFF、开关姿态）：可开/关，**开启期间**可能按时间/普攻额外扣能量；场景内需挂持续技相关组件（如 `AbilitySustainedToggle`）。**持续扣蓝等参数写在 `parameters_json`**，见下节。 |

**说明**：表内**不再使用 `is_passive` 列**；是否被动由 **`skill_type`** 表达。运行时仍会同步出 `is_passive` 给引擎资源，策划**无需单独维护**。

---

### `parameters_json` 详解（策划重点）

`parameters_json` 是一个 **JSON 对象**字符串，例如：`{"knockback_force":120}` 或与持续技键组合。

#### 1）持续开关技专用键（仅当 `skill_type = sustained_skill` 时必配核心项）

这些键会由导表写入 `AbilityStats` 的对应字段，供 **开启持续技期间** 的能量逻辑使用：

| JSON 键 | 类型 | 含义（策划理解） |
|---------|------|------------------|
| **`sustained_energy_drain_per_second`** | float | **开启后，每一秒**额外消耗的能量。例如填 `4` 表示只要技能处于「开启」状态，大约每秒钟扣 4 点能量（与帧率无关的按秒累计，具体以程序实现为准）。填 **`0`** 表示**不按时间**持续扣蓝。 |
| **`sustained_energy_drain_per_basic_attack`** | float | **开启持续技期间，每完成一次普攻生效阶段**额外扣的能量。用于「开技能后普攻更费蓝」类设计。填 **`0`** 表示**不因普攻**额外扣这段蓝。 |

**开启前能量**：不再单独配置门槛键。若 `sustained_energy_drain_per_second > 0`，程序要求**当前能量不低于该每秒消耗值**再允许开启（与「至少够扣一秒」一致）；若该项为 `0` 则不做此项预检。**`energy_cost`** 仍会在开启时**额外**瞬扣（若大于 0）。

**与 `energy_cost` 的分工**：

- **`energy_cost`**：**按下开关那一瞬间**（或一次施法）立即扣的能量。
- **`sustained_energy_drain_per_second` / `…_per_basic_attack`**：**维持开启状态期间**按时间或按普攻再扣的能量。

**预检**：`sustained_skill` 时，表校验要求 `parameters_json` 里**至少要有** `sustained_energy_drain_per_second` 键（可为 `0`，表示声明「不按秒扣」）。

**示例（仅持续技相关键）**：

```json
{"sustained_energy_drain_per_second":4,"sustained_energy_drain_per_basic_attack":0}
```

#### 2）通用玩法参数（按技能组件需要选填）

下列键进入 `AbilityStats.parameters`。**检视器「高级属性」**与下表「当前内容在用」一致，避免误以为全技能都要填。

**伤害与范围**：常规技能伤害一律走 **`damage_strategy_json`** / `AbilityStats.damage_strategy`；**不要**用 `parameters` 填伤害数字。若缺策略，`HitboxSpawner` 仅使用场景上的 **`damage_fallback`**，**不会**再读 `parameters` 里的 `damage` / `base_damage`（已移除）。

| JSON 键 | 当前内容是否在用（示例） | 说明 |
|---------|--------------------------|------|
| `knockback_force` | 是（如自爆 `20016` 等级 `.tres`） | `HitboxSpawner` / `AbilityApplyDamage` / `AbilityKnockbackTarget` 可读。 |
| `summon_monster_id` / `summon_count` / `summon_monster_level` | 是（召唤 `20990`） | 技能场景须挂 `AbilitySummonEnemies`。 |

**框架仍可能用到的 `parameters` 键**（当前仓库技能数据多未填；与伤害无关的见下表）：

| JSON 键 | 读取方（代码） |
|---------|----------------|
| `duration` | `AbilitySpawnManifest` + `use_toggle_control` 时可覆盖表现层秒数（如盖伦 E 当前用组件默认 `duration`，`parameters` 为空）。 |
| `shield_value` / `shield_duration` | `AbilityApplyShield` 在组件导出为 0 时回退（如薇恩 Q 护盾写在场景 `shield_value`/`duration`）。 |
| `push_back_distance` / `push_back_duration` | `AbilityPushBack` 在组件距离/时间为 0 时回退（如火箭跳跃写在场景导出）。 |
| `passive_splash_radius` | `AbilityEmbeddedKillSplash` 无子节点 `HitboxSpawner` 模板时的圆半径回退（小炮 E 已配子节点形状，不走此键）。 |

**说明**：`attack_scaling` 仅出现在未接线的 `DamageCalculator.calculate_damage*` 路径，**不要**指望 `parameters_json` 生效；攻击力段用 `damage_strategy_json`。

**注意**：同一 `parameters_json` 里可以**同时**包含「持续技专用键」与「通用键」，例如持续扣蓝相关：

```json
{"sustained_energy_drain_per_second":4,"sustained_energy_drain_per_basic_attack":0}
```

（示例键名以项目内实际技能为准。小炮 E 被动爆炸范围在技能场景 `AbilityEmbeddedKillSplash` 子节点 [HitboxSpawner] 上可视化配置。）

---

### `damage_strategy_json`（简要）

用于描述**伤害公式结构**（子资源 ID、各段 scaling、是否吃攻击力等）。**策划改数**时建议：在表里找同类技能**整段复制**再改系数；深入结构见 `学习报告` 伤害/技能相关文档与工程内已有 `.tres`。

---

## `skill_bindings.xlsx` — 技能装配表

把技能挂到**具体英雄/实体**的槽位上。

| 字段 | 类型 | 策划含义 |
|------|------|----------|
| `owner_id` | string | 拥有者 ID（如某英雄包 ID）。 |
| `owner_scene_path` | string | 拥有者场景 `res://`。 |
| `slot_name` | string | 槽位：`basic_attack`、`passive_ability`、`slot_1`～`slot_4`（对应 QWER 等由输入配置决定）。 |
| `skill_id` | string | 对应 `skill_base` 的 `skill_id`。 |
| `skill_scene_path` | string | 该槽实例使用的场景路径（按项目约定）。 |

**规则**：`slot_name = passive_ability` 时，`skill_base` 里该技能的 `skill_type` 须为 **`passive_ability` 或 `hero_passive_skill`**。

---

## `skill_progression_constants.xlsx` — 技能成长全局常量

通常一行：全游戏共用的技能点规则。

| 字段 | 类型 | 策划含义 |
|------|------|----------|
| `upgrade_cost_constant` | int | 每次升级消耗技能点相关常量。 |
| `initial_skill_points` | int | 开局可用技能点。 |
| `skill_points_per_level` | int | 英雄每升一级给多少技能点。 |
| `attribute_select_unlock_level` | int | 达到该**玩家等级**后才弹出属性 3 选 1；`0` 表示始终可触发（以程序为准）。 |

**属性随机池**不在本目录，见 **`../attribute/README.md`**（`attribute_pool.xlsx`，与技能表共用 `gen_skill.bat` 导出）。

---

## 配置示例（按类型）

### 主动技能某一等级

- `skill_type = active_skill`
- 填 `cooldown`、`energy_cost`、`ability_range` 等；`parameters_json` 仅按需填组件实际读取的键（见上文通用参数表）。
- `damage_strategy_json` 复制同类改数。

### 普攻

- `skill_type = basic_attack`，`skill_bindings` 里 `slot_name = basic_attack`。
- `tracking_range` / `ability_range` 按普攻索敌与射程填。

### 英雄初始被动（推荐）

- `skill_type = hero_passive_skill`，绑定 `passive_ability` 槽。

### 技能栏可升级被动

- `skill_type = passive_skill`。

### 持续开关技

- `skill_type = sustained_skill`；**必须**在 `parameters_json` 中配置 **`sustained_energy_drain_per_second`**（可为 0），并按需配置另两个 sustained 键。
- `energy_cost` 表示**开关瞬间**是否额外扣蓝；关闭后再开走 `cooldown`。
- 场景内需持续技组件（参考 `21112` / `rapid_fire.tscn`）。

---

## 导表与迁移

- 改 `tables/abilities/*.xlsx` 或 **`tables/attribute/*.xlsx`** 后：`tools/luban/gen_skill.bat` 或统一 `run_all_export.bat`。
- 从旧版表结构迁移：`python tools/luban/migrate_skill_base_layout.py`（若脚本仍会生成备份文件，确认无误后可自行删除备份）。
