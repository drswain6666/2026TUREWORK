# 学习报告：Buff 系统指南 (Buff System)

## 1. 概述
Buff 系统提供对实体状态效果的统一管理能力，支持增益/减益效果、属性修改、周期性效果等 MOBA 常见机制。系统采用组件化设计，通过继承 `BuffEffect` 基类扩展新效果类型。

## 2. 核心架构

### BuffComponent (Buff 管理器)
*   **职责**: 管理实体上所有活跃的 Buff，处理应用、移除、驱散、堆叠逻辑
*   **特性**: 自动处理 Buff 生命周期，支持按来源/类型批量操作

### BuffData (Buff 配置资源)
*   **本质**: 数据驱动的配置模具（.tres 文件）
*   **构成**: 定义 Buff 的基础属性、生命周期规则、效果列表

### BuffInstance (运行时实例)
*   **职责**: 管理单个 Buff 的状态（堆叠层数、剩余时间）
*   **生命周期**: 初始化 → 每帧 tick → 过期/移除

### BuffEffect (效果基类)
*   **地位**: 核心扩展点，类似 `AbilityComponent`
*   **设计**: 通过继承实现不同效果类型（属性修改、周期伤害、护盾等）

### BuffContext (效果上下文)
*   **职责**: 为效果提供目标、来源、实例等必要信息
*   **便捷访问**: 提供 `get_target_component()` 等辅助方法

## 3. 核心枚举

### BuffType (Buff 类型)
| 枚举值 | 说明 |
|--------|------|
| `BUFF` | 增益效果 |
| `DEBUFF` | 减益效果 |
| `HIDDEN` | 隐藏效果（不在 UI 显示） |

### StackBehavior (堆叠行为)
| 枚举值 | 说明 |
|--------|------|
| `REFRESH` | 刷新持续时间，不增加层数 |
| `EXTEND` | 延长持续时间 |
| `STACK` | 增加层数，刷新持续时间 |
| `INDEPENDENT` | 独立计时（多个实例并存） |
| `DENY` | 拒绝重复应用 |

### DispelLevel (驱散等级)
| 枚举值 | 说明 |
|--------|------|
| `BASIC` | 基础驱散（普通净化） |
| `STRONG` | 强力驱散（终极技能） |
| `DEATH` | 死亡驱散（只有死亡能移除） |

## 4. 效果类型

### StatModifierEffect (属性修改)
*   **功能**: 通过 `StatModifier` 修改目标属性
*   **复用**: 直接使用现有的属性修饰器系统
*   **堆叠**: 支持层数影响效果数值

```gdscript
# StatModifierEffect 配置示例
@export var modifiers: Array[StatModifier] = []
```

### 扩展新效果
继承 `BuffEffect` 并实现生命周期方法：

```gdscript
class_name MyCustomEffect
extends BuffEffect

func apply(context: BuffContext) -> void:
    # Buff 生效时执行
    pass

func remove(context: BuffContext) -> void:
    # Buff 结束时执行
    pass

func tick(context: BuffContext, delta: float) -> void:
    # 每帧更新（周期性效果）
    pass

func on_stack_changed(context: BuffContext, old_stacks: int, new_stacks: int) -> void:
    # 堆叠层数变化时执行
    pass
```

## 5. Buff 配置流程

### 步骤一：创建效果资源
如果需要属性修改，在 `BuffData.effects` 中添加 `StatModifierEffect`

### 步骤二：创建 Buff 配置
1.  在 `resources/buffs/` 创建 `.tres` 文件
2.  配置 `buff_id`、`duration`、`max_stacks` 等
3.  添加效果到 `effects` 数组

### 步骤三：应用 Buff
在技能或系统中调用：

```gdscript
var buff_comp = target.get_component(BuffComponent)
if buff_comp:
    buff_comp.apply_buff(buff_data, source)
```

## 6. 与技能系统集成

### 投射物命中应用 Buff
`ProjectileManifest` 支持 `hit_buff` 属性：

```gdscript
# 在投射物场景中配置
@export var hit_buff: BuffData
```

### 技能直接应用 Buff
使用 `AbilityApplyBuff` 组件：

```gdscript
# AbilityApplyBuff 配置
@export var buff_data: BuffData
@export var target_type: TargetType  # SELF 或 TARGET
```

## 7. BuffComponent API

### 应用与移除
| 方法 | 说明 |
|------|------|
| `apply_buff(data, source)` | 应用 Buff，返回实例 |
| `remove_buff(buff_id)` | 移除指定 Buff |
| `remove_buffs_by_source(source)` | 移除来源的所有 Buff |
| `dispel(type, level, count)` | 驱散 Buff |
| `clear_all()` | 清除所有 Buff |

### 查询
| 方法 | 说明 |
|------|------|
| `has_buff(buff_id)` | 检查是否拥有 Buff |
| `get_buff(buff_id)` | 获取 Buff 实例 |
| `get_all_buffs()` | 获取所有活跃 Buff |
| `get_buff_stacks(buff_id)` | 获取堆叠层数 |

### 信号
| 信号 | 参数 | 用途 |
|------|------|------|
| `buff_applied` | `buff_id, instance` | Buff 被应用 |
| `buff_removed` | `buff_id` | Buff 被移除 |
| `buff_stacks_changed` | `buff_id, stacks` | 堆叠层数变化 |
| `buff_refreshed` | `buff_id` | Buff 被刷新 |

## 8. 关键文件

| 文件 | 职责 |
|------|------|
| `src/framework/buffs/buff_data.gd` | Buff 配置资源类 |
| `src/framework/buffs/buff_effect.gd` | 效果基类（扩展点） |
| `src/framework/buffs/buff_context.gd` | 效果上下文 |
| `src/framework/buffs/buff_instance.gd` | 运行时实例 |
| `src/framework/buffs/buff_component.gd` | 实体 Buff 管理器 |
| `src/framework/buffs/effects/stat_modifier_effect.gd` | 属性修改效果 |
| `src/framework/abilities/components/ability_apply_buff.gd` | 技能应用 Buff 组件 |

## 9. 目录结构

```
src/framework/buffs/
├── buff_data.gd              # Buff 配置资源类
├── buff_effect.gd            # 效果基类
├── buff_context.gd           # 效果上下文
├── buff_instance.gd          # 运行时实例
├── buff_component.gd         # 实体组件
└── effects/                  # 效果实现
    └── stat_modifier_effect.gd

resources/buffs/
└── debuffs/
    └── slow.tres             # 减速 Buff 示例
```

## 10. 常见问题

### Q: Buff 没有生效？
*   检查目标实体是否有 `BuffComponent`
*   检查 `BuffData.effects` 是否正确配置
*   确认效果类的 `apply()` 方法正确实现

### Q: 属性修改没有生效？
*   检查目标是否有 `StatContainer` 组件
*   检查 `StatModifier.stat_type` 是否正确
*   确认 `StatModifierEffect.modifiers` 数组不为空

### Q: 堆叠不生效？
*   检查 `BuffData.max_stacks` 是否大于 1
*   检查 `BuffData.stack_behavior` 是否设置为 `STACK`

### Q: Buff 没有自动移除？
*   检查 `BuffData.duration` 是否为正数（-1 表示永久）
*   确认 `BuffComponent` 的 `_process` 正在运行

### Q: 死亡后 Buff 还在？
*   Entity 基类已集成死亡时自动驱散
*   检查 `BuffData.dispel_level` 是否设置为 `DEATH`（死亡无法驱散）
