## 组件组 (Ability Component Group)
##
## 将多个 [AbilityComponent] 组合在一起，作为一个整体激活。
## [br]用于组织复杂技能的逻辑结构。
## [br][br]
## [b]功能特性：[/b]
## [br]• 自动收集子节点中的 AbilityComponent
## [br]• 激活时依次激活所有子组件
## [br]• 支持嵌套组织结构
## [br][br]
## [b]使用场景：[/b]
## [br]• 将相关组件分组管理
## [br]• 创建可复用的组件模板
## [br]• 组织复杂技能的层次结构
## [br][br]
## [b]示例结构：[/b]
## [codeblock]
## Ability
## ├── AbilityComponentGroup (视觉效果组)
## │   ├── AbilityAnimationRunner
## │   ├── AbilityPlaySound
## │   └── AbilityTrail
## └── AbilityComponentGroup (伤害逻辑组)
##     ├── AbilityTargetNearest
##     └── AbilityExecuteDamage
## [/codeblock]
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityComponentGroup
extends AbilityComponent

## 子组件列表（自动收集）
var sub_components: Array[AbilityComponent] = []


func _ready() -> void:
	# 自动收集子节点中的 AbilityComponent
	for child in get_children():
		if child is AbilityComponent:
			sub_components.push_back(child)


func _activate(context: AbilityContext) -> void:
	# 依次激活所有子组件
	for component in sub_components:
		component.activate(context)
