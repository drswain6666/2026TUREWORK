# 学习报告：Buff 配置指南 (Buff System Configuration)

## 1. 概述

Buff 系统用于管理实体的增益/减益效果。通过配置 `.tres` 资源文件即可创建新 Buff，无需修改代码。

### 逻辑链路

```
技能/系统触发
  ↓
BuffComponent.apply_buff(buff_data, source)
  ↓
创建 BuffInstance（管理层数、时间）
  ↓
执行 BuffEffect.apply()（应用效果）
  ↓
每帧 tick() → 检查过期 → 执行 remove()
  ↓
发出信号 → UI/表现层更新
```

## 2. 配置流程

### 步骤一：创建 Buff 配置资源

1. 在 `resources/stats/buffs/` 目录创建 `.tres` 文件
2. 资源类型选择 `BuffData`
3. 配置基础属性（见下方表格）

### 步骤二：配置 Buff 属性

| 属性 | 说明 | 示例 |
|------|------|------|
| `buff_id` | 唯一标识符 | `"slow"` |
| `buff_name` | 显示名称 | `"减速"` |
| `buff_type` | 类型（BUFF/DEBUFF/HIDDEN） | `DEBUFF` |
| `duration` | 持续时间（秒，-1=永久） | `5.0` |
| `max_stacks` | 最大堆叠层数 | `3` |
| `stack_behavior` | 堆叠行为（见下方） | `STACK` |
| `dispel_level` | 驱散等级（见下方） | `BASIC` |
| `effects` | 效果列表（数组） | 添加 `StatModifierEffect` |

### 步骤三：添加效果

在 `effects` 数组中添加效果资源：

**属性修改效果（常用）**:
1. 创建 `StatModifierEffect` 资源
2. 在 `modifiers` 数组中添加 `StatModifier`
3. 配置 `StatModifier` 的 `stat_type`、`layer`、`value`

**示例配置**:
```
StatModifierEffect
└── modifiers: [
    StatModifier {
        stat_type: MOVE_SPEED (2)
        layer: PERCENT_ADD (1)
        value: -0.3  # 减速 30%
    }
]
```

### 步骤四：在代码中应用

```gdscript
# 获取目标的 BuffComponent
var buff_comp = target.get_component(BuffComponent)
if buff_comp:
    # 加载 Buff 配置
    var buff_data = load("res://resources/stats/buffs/1002.tres")
    # 应用 Buff（source 为来源实体）
    buff_comp.apply_buff(buff_data, source)
```

## 3. 堆叠行为配置

| 枚举值 | 说明 | 适用场景 |
|--------|------|----------|
| `REFRESH` | 刷新持续时间，不增加层数 | 护盾、持续治疗 |
| `EXTEND` | 延长持续时间 | 增益效果 |
| `STACK` | 增加层数，刷新持续时间 | 可叠加的 Buff |
| `INDEPENDENT` | 独立计时（多个实例并存） | 不同来源的相同 Buff |
| `DENY` | 拒绝重复应用 | 唯一效果 |

**配置建议**:
- 减速、中毒等可叠加效果 → `STACK`
- 护盾、持续治疗 → `REFRESH`
- 装备加成 → `INDEPENDENT`

## 4. 驱散等级配置

| 枚举值 | 说明 | 可被驱散 |
|--------|------|----------|
| `BASIC` | 基础驱散 | 普通净化技能 |
| `STRONG` | 强力驱散 | 终极技能 |
| `DEATH` | 死亡驱散 | 只有死亡能移除 |

**配置建议**:
- 普通 Buff/Debuff → `BASIC`
- 重要效果（如无敌） → `STRONG`
- 死亡标记 → `DEATH`

## 5. 与技能系统集成

### 方式一：技能组件直接应用

在技能场景中添加 `AbilityApplyBuff` 组件：

```
技能场景
└── AbilityApplyBuff
    ├── buff_data: [选择 BuffData 资源]
    └── target_type: SELF 或 TARGET
```

### 方式二：投射物命中应用

在投射物场景的 `ProjectileManifest` 中配置：

```
ProjectileManifest
└── hit_buff: [选择 BuffData 资源]
```

### 方式三：代码中手动应用

```gdscript
# 在技能组件中
func _activate(context: AbilityContext) -> void:
    var target = context.get_target()
    var buff_comp = target.get_component(BuffComponent)
    if buff_comp:
        buff_comp.apply_buff(my_buff_data, context.get_source())
```

## 6. 调试方法

### 检查 Buff 是否生效

```gdscript
# 在目标实体上检查
var buff_comp = entity.get_component(BuffComponent)
if buff_comp:
    print("是否有减速: ", buff_comp.has_buff("slow"))
    print("减速层数: ", buff_comp.get_buff_stacks("slow"))
    print("所有 Buff: ", buff_comp.get_all_buffs())
```

### 监听 Buff 信号

```gdscript
# 在 EntityVisual 或其他表现层
func _ready() -> void:
    var buff_comp = entity.get_component(BuffComponent)
    if buff_comp:
        buff_comp.buff_applied.connect(_on_buff_applied)
        buff_comp.buff_removed.connect(_on_buff_removed)

func _on_buff_applied(buff_id: StringName, instance: BuffInstance) -> void:
    print("Buff 应用: ", buff_id, " 层数: ", instance.stacks)
```

### 检查属性修改是否生效

```gdscript
# 检查目标属性值
var stat_container = target.get_component(StatContainer)
if stat_container:
    var move_speed = stat_container.get_stat(StatType.MOVE_SPEED)
    print("当前移速: ", move_speed)
```

## 7. 常见问题排查

### Q: Buff 没有生效？

**检查清单**:
1. [ ] 目标实体是否有 `BuffComponent`？
2. [ ] `BuffData.effects` 数组是否不为空？
3. [ ] 效果资源是否正确配置（如 `StatModifierEffect.modifiers`）？
4. [ ] `apply_buff()` 是否被调用？

**调试代码**:
```gdscript
var buff_comp = target.get_component(BuffComponent)
if not buff_comp:
    push_warning("目标没有 BuffComponent")
    return

var instance = buff_comp.apply_buff(buff_data, source)
if not instance:
    push_warning("Buff 应用失败")
```

### Q: 属性修改没有生效？

**检查清单**:
1. [ ] 目标是否有 `StatContainer` 组件？
2. [ ] `StatModifier.stat_type` 是否正确（使用枚举值）？
3. [ ] `StatModifier.value` 格式是否正确（百分比用小数，如 0.1 = 10%）？
4. [ ] `StatModifierEffect.modifiers` 数组是否不为空？

**调试代码**:
```gdscript
# 打印修饰器信息
for effect in buff_data.effects:
    if effect is StatModifierEffect:
        for mod in effect.modifiers:
            print("修饰器: ", mod.stat_type, " 值: ", mod.value, " 层级: ", mod.layer)
```

### Q: 堆叠不生效？

**检查清单**:
1. [ ] `BuffData.max_stacks` 是否大于 1？
2. [ ] `BuffData.stack_behavior` 是否设置为 `STACK`？
3. [ ] 重复应用时是否使用相同的 `buff_id`？

**调试代码**:
```gdscript
var instance = buff_comp.get_buff("slow")
if instance:
    print("当前层数: ", instance.stacks, " 最大层数: ", instance.buff_data.max_stacks)
```

### Q: Buff 没有自动移除？

**检查清单**:
1. [ ] `BuffData.duration` 是否为正数（-1 表示永久）？
2. [ ] `BuffComponent` 是否在运行（检查 `_process` 是否被调用）？

**调试代码**:
```gdscript
var instance = buff_comp.get_buff("slow")
if instance:
    print("剩余时间: ", instance.remaining_time)
```

### Q: 死亡后 Buff 还在？

**说明**: Entity 基类会在死亡时自动驱散所有 `BASIC` 和 `STRONG` 等级的 Buff。

**检查**: `BuffData.dispel_level` 是否设置为 `DEATH`（死亡无法驱散）。

## 8. 扩展新效果类型

### 步骤一：创建效果脚本

```gdscript
# 新建文件: src/framework/buffs/effects/my_custom_effect.gd
class_name MyCustomEffect
extends BuffEffect

func apply(context: BuffContext) -> void:
    # Buff 生效时执行
    var target = context.get_target()
    # 实现你的逻辑
    pass

func remove(context: BuffContext) -> void:
    # Buff 结束时执行
    pass

func tick(context: BuffContext, delta: float) -> void:
    # 每帧更新（周期性效果）
    pass
```

### 步骤二：在 BuffData 中使用

1. 创建 `MyCustomEffect` 资源
2. 添加到 `BuffData.effects` 数组
3. 配置效果参数（如有）

## 9. 文件清单

| 文件 | 说明 |
|------|------|
| `src/framework/buffs/buff_data.gd` | Buff 配置资源类（定义配置属性） |
| `src/framework/buffs/buff_component.gd` | 实体 Buff 管理器（运行时组件） |
| `src/framework/buffs/buff_effect.gd` | 效果基类（扩展点） |
| `src/framework/buffs/effects/stat_modifier_effect.gd` | 属性修改效果（常用） |
| `resources/stats/buffs/` | Buff 配置资源目录 |

## 10. 配置速查表

### 新建 Buff 检查项

- [ ] 在 `resources/stats/buffs/` 创建 `.tres` 文件
- [ ] 资源类型为 `BuffData`
- [ ] 配置 `buff_id`（唯一标识）
- [ ] 配置 `duration`（-1 为永久）
- [ ] 配置 `max_stacks` 和 `stack_behavior`（如需堆叠）
- [ ] 在 `effects` 中添加效果资源
- [ ] 效果资源正确配置（如 `StatModifierEffect.modifiers`）
- [ ] 在代码中调用 `apply_buff()` 应用
