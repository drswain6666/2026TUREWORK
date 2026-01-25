# 工具手册：NodeUtils 工具库

## 1. 概述
`NodeUtils` 是一个静态工具类，提供安全的节点查找、遍历和类型检测功能。它避免了重复编写节点查找逻辑，并提供了类型安全的接口。

## 2. 核心方法

### get_first_parent_of_type()

向上递归查找指定类型的父节点。

```gdscript
static func get_first_parent_of_type(node: Node, target_type) -> Node
```

| 参数 | 类型 | 说明 |
|------|------|------|
| `node` | Node | 起始节点 |
| `target_type` | class | 目标类型（如 Entity, Node2D） |
| **返回值** | Node | 第一个符合类型的父节点，未找到返回 null |

**使用场景**：
*   组件查找其所属的 Entity
*   Hitbox 查找施法者
*   子节点获取根实体引用

**示例**：
```gdscript
# Hitbox 脚本中，查找所属的 Entity
func _ready() -> void:
    var entity = NodeUtils.get_first_parent_of_type(self, Entity)
    if entity:
        print("所属实体: ", entity.name)
```

### get_child_of_type()

向下查找指定类型的第一个子节点。

```gdscript
static func get_child_of_type(parent: Node, target_type, recursive: bool = false) -> Node
```

| 参数 | 类型 | 说明 |
|------|------|------|
| `parent` | Node | 父节点 |
| `target_type` | class | 目标类型 |
| `recursive` | bool | 是否递归查找所有后代（默认 false） |
| **返回值** | Node | 第一个符合类型的子节点，未找到返回 null |

**示例**：
```gdscript
# 查找直接子节点中的 HealthComponent
var health = NodeUtils.get_child_of_type(entity, HealthComponent)

# 递归查找所有后代
var sensor = NodeUtils.get_child_of_type(entity, SensorComponent, true)
```

### get_children_of_type()

向下查找指定类型的所有子节点。

```gdscript
static func get_children_of_type(parent: Node, target_type, recursive: bool = false) -> Array[Node]
```

**示例**：
```gdscript
# 获取所有 Ability 子节点
var abilities = NodeUtils.get_children_of_type(controller, Ability, true)
for ability in abilities:
    ability.reset_cooldown()
```

## 3. 使用场景

### Entity.get_component()

Entity 使用 NodeUtils 实现组件查找：

```gdscript
func get_component(type) -> Node:
    return NodeUtils.get_child_of_type(self, type, true)
```

### 组件查找父实体

```gdscript
# 在 HealthComponent 中
class_name HealthComponent
extends Node

var _entity: Entity

func _ready() -> void:
    _entity = NodeUtils.get_first_parent_of_type(self, Entity)
```

## 4. 关键文件

| 文件 | 职责 |
|------|------|
| `src/core/utils/node_utils.gd` | 节点工具库 |

## 5. 常见问题

### Q: 返回 null？
*   检查目标节点是否存在于场景树中
*   检查类型是否正确（使用 class_name 而非脚本路径）
*   对于向上查找，确保父级链中存在目标类型

### Q: 递归查找性能问题？
*   对于深层节点树，递归查找可能有性能开销
*   避免在 `_process` 中频繁调用

### Q: 如何查找内置类型？
*   直接传递类型即可：`NodeUtils.get_child_of_type(node, Sprite2D)`
*   支持所有 Godot 内置类型和自定义 class_name
