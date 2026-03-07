---
name: Buff Effect System
overview: 基于组件化+数据驱动原则，设计一套可扩展的 MOBA Buff 系统核心结构，效果通过 BuffEffect 子类扩展。
todos:
  - id: buff-data
    content: 创建 BuffData 资源类（核心配置结构）
    status: completed
  - id: buff-effect
    content: 创建 BuffEffect 效果基类（扩展点）
    status: completed
  - id: buff-instance
    content: 创建 BuffInstance 运行时实例类
    status: completed
  - id: buff-component
    content: 创建 BuffComponent 实体组件
    status: completed
  - id: entity-integration
    content: 在 Entity 基类中集成 BuffComponent
    status: completed
isProject: false
---

# MOBA Buff 系统核心架构

## 1. 设计理念

遵循项目的**组件化 + 数据驱动**原则，设计一个**可扩展的骨架结构**：

- **BuffData**：数据模具，定义 Buff 的静态配置
- **BuffInstance**：运行时实例，管理生命周期和效果
- **BuffEffect**：效果基类，作为扩展点（类似 AbilityComponent）
- **BuffComponent**：实体组件，管理该实体上的所有 Buff

后续添加新效果只需创建 `BuffEffect` 子类，无需修改核心结构。

## 2. 核心结构图

```mermaid
graph TB
    subgraph Entity [实体层]
        E[Entity]
        BC[BuffComponent]
        SC[StatContainer]
        E --> BC
        E --> SC
    end
    
    subgraph Runtime [运行时]
        BI[BuffInstance]
        BE[BuffEffect 效果基类]
        BC --> BI
        BI --> BE
    end
    
    subgraph Data [数据层]
        BD[BuffData.tres]
        BD --> BI
    end
    
    subgraph ExtensionPoints [扩展点 - 后续添加]
        BE --> E1[StatModifierEffect]
        BE --> E2[PeriodicEffect]
        BE --> E3[ShieldEffect]
        BE --> E4[StatusEffect]
        BE --> E5[TriggerEffect]
        BE --> E6[...]
    end
```

## 3. 核心类设计

### 3.1 BuffData（数据资源）

```gdscript
## Buff 配置资源 (数据模具)
## 定义 Buff 的静态属性，具体数值在 .tres 文件中配置
class_name BuffData
extends Resource

## ===== 基础信息 =====
@export var buff_id: StringName = &""      # 唯一标识（用于查询/去重）
@export var buff_name: String = ""          # 显示名称
@export var description: String = ""        # 描述文本
@export var icon: Texture2D                 # UI 图标
@export var buff_type: BuffType = BuffType.BUFF  # 增益/减益

## ===== 生命周期 =====
@export_group("Lifecycle")
@export var duration: float = 5.0           # 持续时间（-1 为永久）
@export var max_stacks: int = 1             # 最大堆叠层数
@export var stack_behavior: StackBehavior = StackBehavior.REFRESH
@export var is_dispellable: bool = true     # 是否可被驱散
@export var dispel_level: int = 0           # 驱散等级（0=基础，1=强力，2=死亡）

## ===== 效果列表 =====
@export_group("Effects")
@export var effects: Array[BuffEffect] = [] # 效果列表（扩展点）

## ===== 表现层（可选）=====
@export_group("Visuals")
@export var vfx_scene: PackedScene          # 特效场景
@export var sfx_apply: AudioStream          # 应用音效
@export var sfx_remove: AudioStream         # 移除音效

## 枚举定义
enum BuffType { BUFF, DEBUFF, HIDDEN }
enum StackBehavior { 
    REFRESH,      # 刷新持续时间
    EXTEND,       # 延长持续时间  
    INDEPENDENT,  # 独立计时
    DENY          # 拒绝重复
}
```

### 3.2 BuffEffect（效果基类 - 核心扩展点）

```gdscript
## Buff 效果基类
## 所有具体效果（属性修改、周期伤害、护盾等）都继承此类
## 设计理念：类似 AbilityComponent，通过子类扩展实现不同效果
class_name BuffEffect
extends Resource

## 效果应用时调用（Buff 生效）
func apply(context: BuffContext) -> void:
    pass

## 效果移除时调用（Buff 结束/驱散）
func remove(context: BuffContext) -> void:
    pass

## 每帧更新（用于周期性效果）
func tick(context: BuffContext, delta: float) -> void:
    pass

## 堆叠层数变化时调用
func on_stack_changed(context: BuffContext, old_stacks: int, new_stacks: int) -> void:
    pass
```

### 3.3 BuffContext（效果上下文）

```gdscript
## Buff 效果执行上下文
## 传递给 BuffEffect 的所有必要信息
class_name BuffContext
extends RefCounted

var target: Node              # 目标实体
var source: Node              # 来源实体（可为 null）
var buff_instance: BuffInstance  # 所属 Buff 实例
var buff_data: BuffData       # Buff 配置数据

## 便捷访问
var stacks: int:
    get: return buff_instance.current_stacks if buff_instance else 1

var remaining_time: float:
    get: return buff_instance.remaining_time if buff_instance else 0.0

## 获取目标组件
func get_target_component(type) -> Node:
    if target and target.has_method("get_component"):
        return target.get_component(type)
    return null
```

### 3.4 BuffInstance（运行时实例）

```gdscript
## Buff 运行时实例
## 管理单个 Buff 的生命周期、堆叠、效果执行
class_name BuffInstance
extends RefCounted

signal expired                 # Buff 过期
signal stacks_changed(old: int, new: int)  # 堆叠变化

var buff_data: BuffData        # 配置数据引用
var source: Node               # 来源
var target: Node               # 目标
var current_stacks: int = 1    # 当前层数
var remaining_time: float      # 剩余时间
var is_permanent: bool         # 是否永久

var _context: BuffContext      # 效果上下文
var _effects: Array[BuffEffect] # 效果实例列表

## 初始化
func initialize(data: BuffData, p_target: Node, p_source: Node = null) -> void:
    buff_data = data
    target = p_target
    source = p_source
    remaining_time = data.duration
    is_permanent = data.duration < 0
    _setup_context()
    _apply_effects()

## 尝试堆叠
func try_stack() -> bool:
    # 根据 stack_behavior 处理
    pass

## 刷新持续时间
func refresh(new_duration: float = -1.0) -> void:
    pass

## 每帧更新
func tick(delta: float) -> void:
    # 更新时间 & 调用效果 tick
    pass

## 移除所有效果
func remove_effects() -> void:
    pass
```

### 3.5 BuffComponent（实体组件）

```gdscript
## Buff 管理组件
## 挂载在 Entity 上，管理该实体的所有 Buff
class_name BuffComponent
extends Node

signal buff_applied(buff_id: StringName, instance: BuffInstance)
signal buff_removed(buff_id: StringName)
signal buff_stacks_changed(buff_id: StringName, stacks: int)

var _active_buffs: Dictionary = {}  # { buff_id: BuffInstance }

## ===== 公共 API =====

## 应用 Buff
func apply_buff(buff_data: BuffData, source: Node = null) -> BuffInstance:
    pass

## 移除指定 Buff
func remove_buff(buff_id: StringName) -> void:
    pass

## 根据来源移除
func remove_buffs_by_source(source: Node) -> void:
    pass

## 驱散（按类型和等级）
func dispel(buff_type: BuffData.BuffType, dispel_level: int = 0) -> int:
    pass

## 清除所有 Buff
func clear_all() -> void:
    pass

## ===== 查询 API =====

func has_buff(buff_id: StringName) -> bool:
    return _active_buffs.has(buff_id)

func get_buff(buff_id: StringName) -> BuffInstance:
    return _active_buffs.get(buff_id)

func get_all_buffs() -> Array[BuffInstance]:
    return _active_buffs.values()

func get_buff_stacks(buff_id: StringName) -> int:
    var inst = _active_buffs.get(buff_id)
    return inst.current_stacks if inst else 0
```

## 4. 目录结构

```
src/framework/buffs/
├── buff_data.gd           # Buff 配置资源类
├── buff_effect.gd         # 效果基类（扩展点）
├── buff_context.gd        # 效果上下文
├── buff_instance.gd       # 运行时实例
├── buff_component.gd      # 实体组件
└── effects/               # 效果实现（后续扩展）
    ├── stat_modifier_effect.gd   # 属性修改
    ├── periodic_effect.gd        # 周期效果
    ├── shield_effect.gd          # 护盾
    ├── status_effect.gd          # 状态控制
    └── ...                       # 更多效果

resources/stats/buffs/
└── (按需创建具体 Buff 配置)
```

## 5. 生命周期流程

```mermaid
sequenceDiagram
    participant Skill as 技能/系统
    participant BC as BuffComponent
    participant BI as BuffInstance
    participant BE as BuffEffect
    
    Skill->>BC: apply_buff(buff_data, source)
    BC->>BC: 检查已存在的 Buff
    
    alt 已存在相同 Buff
        BC->>BI: try_stack() / refresh()
        BI->>BE: on_stack_changed()
    else 新 Buff
        BC->>BI: initialize()
        BI->>BE: apply() 对每个效果
    end
    
    BC-->>Skill: BuffInstance
    
    loop 每帧
        BC->>BI: tick(delta)
        BI->>BE: tick() 对每个效果
        
        alt 时间耗尽
            BI->>BE: remove() 对每个效果
            BI-->>BC: expired 信号
            BC->>BC: 移除实例
        end
    end
```

## 6. 扩展示例：添加新效果类型

后续需要添加新效果时，只需创建 `BuffEffect` 子类：

```gdscript
## 属性修改效果（示例）
class_name StatModifierEffect
extends BuffEffect

@export var modifiers: Array[StatModifier] = []

func apply(context: BuffContext) -> void:
    var stat_container = context.get_target_component(StatContainer)
    if stat_container:
        for mod in modifiers:
            var instance = mod.duplicate()
            instance.source_id = context.buff_data.buff_id
            stat_container.add_modifier(instance)

func remove(context: BuffContext) -> void:
    var stat_container = context.get_target_component(StatContainer)
    if stat_container:
        stat_container.remove_modifier(context.buff_data.buff_id)
```

## 7. MOBA 常见效果类型参考（后续扩展）

以下效果可作为后续扩展的参考：

- **StatModifierEffect**：属性加成/减少
- **PeriodicEffect**：周期性伤害/治疗
- **ShieldEffect**：护盾（物理/魔法/混合）
- **StatusEffect**：状态控制（眩晕/沉默/定身等）
- **TriggerEffect**：触发效果（受击反弹、击杀回血等）
- **AuraEffect**：光环效果（范围增益）
- **MarkEffect**：标记/印记（达到层数后触发）
- **ImmunityEffect**：免疫效果
- **TransformEffect**：变形效果

## 8. 与现有系统集成

### Entity 初始化

```gdscript
# entity.gd 中添加
func _setup_buff_component() -> void:
    var comp = get_component(BuffComponent)
    if not comp:
        comp = BuffComponent.new()
        comp.name = "BuffComponent"
        add_child(comp)
```

### 技能中应用 Buff

```gdscript
# AbilityComponent 子类中
@export var buff_to_apply: BuffData

func _activate(context: AbilityContext) -> void:
    if buff_to_apply and context.target:
        var buff_comp = context.target.get_component(BuffComponent)
        if buff_comp:
            buff_comp.apply_buff(buff_to_apply, context.owner)
```