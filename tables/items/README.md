# 物品（Items）配置表说明

本目录为 **物品系统** 的 Luban 表源，由 `tools/luban/gen_item.bat` 导出：合并为 `resources/luban_json/item_db.json` 后，由 `tools/luban/sync_item_json_to_tres.py` **写回** `resources/stats/items/**/*.tres`（与 Buff 的 `sync_excel_json_to_tres.py`、技能的 `sync_skill_json_to_tres.py` 同套路）。

表头 Luban：第 1～3 行为 `##var` / `##type` / `##group`；**第 4 行为 `##comment`**（中文列说明，Luban 忽略）；**数据从第 5 行起**。

- `bootstrap_item_tables.py` 只生成三行表头 + 数据（数据在原第 4 行）。重新 bootstrap 后若丢了注释行，可再运行：  
  `tools/python/py312/python.exe tools/luban/ensure_item_tables_comment_row.py`  
  会为 `item_base` / `equipment_base` / `consumable_base` 插入 `##comment` 行并填入中文，原数据下移到第 5 行起。
- 也可在 Excel 里手工插入第 4 行（A 列 `##comment`，B 列起中文），含义见下文字段表。

**其它目录**（`buffs`、`abilities`、`characters`、`enemies`、`levels`）下的 xlsx **仓库内已带第 4 行 `##comment` 与中文**，与 `validate_*_tables.py`（自第 5 行读数据）一致。

**运行时权威**：`ItemRepository` 仍只读 `.tres`；跑完 `gen_item.bat` 后表数据应已与 `.tres` 对齐。仅改 `.tres` 回写 Excel 见 `sync_item_tres_to_excel.py`（占位）。

重新生成带示例数据的空表：`tools/python/py312/python.exe tools/luban/bootstrap_item_tables.py`，然后按需执行 `ensure_item_tables_comment_row.py`。

---

## `drop_package_base.xlsx` — 掉落包主表（DropPackageBaseRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `package_id` | **int（正数）** | 包 ID；同步后为 `resources/stats/items/drop_packages/{id}.tres`。**建议与业务 ID 关联**，例如怪物 `40101` 的包用 `401011`（`monster_id * 10 + 槽位 1~9`），避免与无关系统混用 `1`、`2`。 |
| `package_name` | string | 备注名 |
| `package_type` | int | `0=FIXED`（条目全给），`1=RANDOM`（单次轮盘：见 `package_total_weight`） |
| `package_total_weight` | float | **RANDOM 专用**：轮盘总权重（如 `100`）。各条目 `weight` **之和**若 **小于** 该值，**差额**为「本次不掉落」所占权重；若 **大于** 该值，则以**条目权重之和**为总权重（视为策划填爆表，**无空奖**）。`FIXED` 可不填或填 `0`。 |

## `drop_package_entry.xlsx` — 掉落包条目（DropPackageEntryRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `package_id` | **int** | 所属包，与 `drop_package_base.package_id` 一致 |
| `entry_id` | int | 序号 |
| `item_id` | string | `item_base` |
| `min_count` / `max_count` | int | 本次掉落数量区间 |
| `weight` | float | RANDOM 时该条目权重 |

导表合并入 `item_db.json` 的 `drop_packages`，并同步为 `resources/stats/items/drop_packages/{package_id}.tres`（`DropPackageData`）。**`package_id = 401022` 的包**（与脚本常量 `PACKAGE_ID_AUTO_EXPAND_FROM_ALL_ITEMS` 一致）：`sync_item_json_to_tres.py` 行为为 **二选一**——若 `drop_package_entry.xlsx` 里对该 `package_id` **有至少一行有效 `item_id`**，则 **完全按表** 写入 `.tres`（含各条目 `weight`）；若 **没有任何条目**，才用 `item_base` **全表自动生成**随机池（此时会把 `package_total_weight` 调成与生成条目的 `weight` 合计一致，避免空奖误伤）。

若你仍使用旧表（`package_id` 为 `1`/`2`、列名为 `global_drop_weight`），可运行 `tools/luban/migrate_drop_package_excel_v2.py` 做一次 Excel 迁移后再导表。

### 掉落/宝箱：测试数据怎么进表（避免「脚本写死」误会）

配置权威在 **xlsx**，脚本只负责 **把示例写进表** 或 **导表/同步**，不会在运行时替代你的表。

1. `tools/python/py312/python.exe tools/luban/bootstrap_loot_and_chest_tables.py`：生成掉落/宝箱相关**空表**（仅表头）。
2. `tools/python/py312/python.exe tools/luban/seed_loot_chest_test_data.py`：向上述 xlsx **追加**示例行（勿重复跑，会重复追加）。
3. 物品 id 须存在：`bootstrap_item_tables.py` 已含示例 `2001`～`2102` 等；或你在 `item_base` 自行维护。
4. `tools/luban/gen_item.bat`（物品 + 掉落包）与关卡/敌人侧的 `gen_stats.bat`（含 `monster_drop_package`、关卡宝箱表）：生成 json 并 `sync_item_json_to_tres.py` 写 `.tres`。

之后改掉落只动 **`drop_package_*.xlsx`** 再导表即可；`sync_item_json_to_tres.py` 里对 `401022` 的「全表自动生成」**仅在该包 entry 表为空时**启用。

**导表未生效时**：`run_all_export.py` 依赖 git 检测变更；若未识别到改动，请执行 `python tools/luban/run_all_export.py --force`，或直接运行 `tools/luban/gen_item.bat`。

---

## `item_world_constants.xlsx` — 地面丢弃/散落常量（ItemWorldConstantsRow）

**仅允许一行数据**，`config_key` 固定为 `default`。合并进 `resources/luban_json/item_db.json` 的 `world_constants` 字段；运行时由 [ItemRepository] 读取（[PlayScene] 丢弃物品时的随机落点）。

| 字段 | 类型 | 含义 |
|------|------|------|
| `config_key` | string | 固定 `default` |
| `drop_scatter_attempts` | int | 相对角色随机落点的尝试次数（≥1） |
| `drop_radius_min` | float | 随机距离下限（世界单位） |
| `drop_radius_max` | float | 随机距离上限 |
| `drop_clearance_radius` | float | 落点是否与障碍重叠的检测圆半径 |

可与 `bootstrap_gameplay_constants_tables.py` 一并生成：`tools/python/py312/python.exe tools/luban/bootstrap_gameplay_constants_tables.py`。

---

## `item_base.xlsx` — 物品通用信息（ItemBaseRow）

| 字段 | 类型 | 含义 |
|------|------|------|
| `item_id` | string | 唯一 ID，建议与 Buff 段错开（如 `2001` 道具、`2101` 装备） |
| `item_name` | string | 显示名 |
| `description` | string | 描述 |
| `icon_path` | string | 图标 `res://`；规则同 Buff/Skill |
| `item_type` | int | `0=EQUIPMENT`（装备），`1=CONSUMABLE`（消耗品） |
| `rarity` | int | `0=COMMON` … `4=LEGENDARY`（与 `ItemData.Rarity` 枚举顺序一致） |
| `is_stackable` | bool | 是否可堆叠 |
| `max_stack` | int | 最大堆叠数；不可堆叠时常为 1 |

---

## `equipment_base.xlsx` — 装备扩展（EquipmentBaseRow）

`item_id` 须在 `item_base` 中存在，且对应行的 `item_type=0`。

| 字段 | 类型 | 含义 |
|------|------|------|
| `item_id` | string | 与 `item_base` 一致；**运行时唯一识别键** |
| `item_name` | string | **物品名称（仅备注）**：给人看的行说明，可与 `item_base.item_name` 相同或不同；**不参与**任何逻辑、匹配或 UI 展示，**禁止**用作 ID。 |
| `equipment_slot` | int | `0=WEAPON` … `6=TRINKET`（与 `EquipmentData.EquipmentSlot` 一致） |
| `stat_modifiers_json` | string | JSON 数组，元素含 `stat_type`（`StatType.Type` 枚举整型）、`layer`（`ModifierLayer` 整型）、`value`（float） |
| `passive_buff_ids` | string | 被动 Buff ID 列表，英文逗号分隔；Buff 须存在且一般为永久类 |
| `inventory_stats_unique` | bool | `true` 时背包内同 `item_id` 多格仅**最小格子序号**施加被动；**属性修饰仍每格叠加**。`false` 时每格被动各自施加 |

### `stat_modifiers_json` 示例

```json
[{"stat_type":5,"layer":0,"value":15}]
```

表示 `ATTACK_POWER` 的 `FLAT_ADD` +15（具体枚举值以 `stat_type.gd` 为准）。

---

## `consumable_base.xlsx` — 消耗品扩展（ConsumableBaseRow）

`item_id` 须在 `item_base` 中存在，且对应 `item_type=1`。

| 字段 | 类型 | 含义 |
|------|------|------|
| `item_id` | string | 与 `item_base` 一致；**运行时唯一识别键** |
| `item_name` | string | **物品名称（仅备注）**：给人看的行说明，可与 `item_base.item_name` 相同或不同；**不参与**任何逻辑、匹配或 UI 展示，**禁止**用作 ID。 |
| `consumable_type` | int | 当前仅 `0=POTION`（药水），预留扩展 |
| `use_cooldown` | float | 使用冷却（秒）；`0` 无冷却 |
| `buff_id` | string | 使用后对自身施加的 Buff ID（须在 Buff 表中存在） |

药水统一走 **`BuffComponent.apply_buff`**：净化、回血、回能等均在 Buff 层用不同 `BuffEffect` 实现。

---

## 常用配置示例（与仓库内测试数据一致）

### 1）可堆叠药水三件套

**item_base**（三行，`item_type=1`，`is_stackable=true`，`max_stack=20`）：

| item_id | item_name | buff_id（在 consumable 表填） |
|---------|-----------|-------------------------------|
| 2001 | 净化药水 | 1011 |
| 2002 | 红药水 | 1012 |
| 2003 | 蓝药水 | 1013 |

**consumable_base**（`item_name` 列可填与主表相同文案，便于在子表扫一眼，**不得**当键用）：

| item_id | item_name（备注） | consumable_type | use_cooldown | buff_id |
|---------|-------------------|-----------------|--------------|---------|
| 2001 | 净化药水 | 0 | 30 | 1011 |
| 2002 | 红药水 | 0 | 15 | 1012 |
| 2003 | 蓝药水 | 0 | 15 | 1013 |

### 2）不可堆叠装备

**item_base**：

| item_id | item_name | item_type | is_stackable | max_stack |
|---------|-----------|-----------|--------------|-----------|
| 2101 | 测试长剑 | 0 | false | 1 |
| 2102 | 测试板甲 | 0 | false | 1 |

**equipment_base**（`item_name` 同理仅备注）：

| item_id | item_name（备注） | equipment_slot | stat_modifiers_json | passive_buff_ids |
|---------|-------------------|----------------|---------------------|--------------------|
| 2101 | 测试长剑 | 0 | `[{"stat_type":5,"layer":0,"value":15}]` | （可空） |
| 2102 | 测试板甲 | 1 | `[{"stat_type":7,"layer":0,"value":12}]` | （可空） |

---

## 配置优先：新药水 / 新 Buff 类消耗品（推荐顺序）

药水效果在运行时走 **`BuffComponent.apply_buff`**，`consumable_base.buff_id` 只存 **Buff ID 字符串**；因此 **必须先在 Buff 表里把 Buff 配全并导入**，再绑到物品。

1. **`tables/buffs/buff_base.xlsx`**：新增一行（`buff_id`、`duration`、`max_stacks`、表现字段等）。
2. **`tables/buffs/buff_effects.xlsx`**：同一 `buff_id` 下增加效果行（`effect_type`、`param_key` / `param_value` 等），与 `src/framework/buffs/effects/` 中脚本一致。
3. 走 **Buff 导表链路**（见 `tables/buffs/README.md` 与 `学习报告/系统指南/Buff配置数据流程文档.md`），生成/同步 `resources/stats/buffs/*.tres`。
4. **`consumable_base.xlsx`**：`item_id` 对应物品，`buff_id` 填上一步的 Buff ID（如 `1011`）。
5. **`item_base.xlsx`**：同一 `item_id` 必须有 **`item_type=1`（CONSUMABLE）**，并设好 `is_stackable` / `max_stack` 等；**没有 `item_type` 列则 Luban 与运行时都会缺字段，请勿删列**。（表内第 4 行为 `##comment` 时，数据从第 5 行起。）
6. **物品导表**：`tools/luban/gen_item.bat` 或 `run_all_export.bat`，再执行 `sync_item_json_to_tres.py` 写回 `resources/stats/items/`。

Excel 里 ID 列若出现绿色三角（数字当文本存），一般不影响 Luban 按 **string** 导出；若导表报错再统一为文本格式即可。

---

## 导表

- `tools/luban/gen_item.bat` 或 `run_all_export.bat`（变更 `tables/items/*.xlsx`）
