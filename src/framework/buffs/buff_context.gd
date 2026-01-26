## Buff 效果上下文 (Buff Context)
##
## 传递给 [BuffEffect] 的执行上下文，包含所有必要的引用信息。
## [br]让效果实现无需关心如何获取目标、来源等信息。
## [br][br]
## [b]包含信息：[/b]
## [br]• [member target] - Buff 作用的目标实体
## [br]• [member source] - 施加 Buff 的来源实体
## [br]• [member buff_instance] - 运行时 Buff 实例
## [br]• [member buff_data] - 静态配置数据
## [br][br]
## [b]便捷属性：[/b]
## [br]• [member stacks] - 当前堆叠层数
## [br]• [member remaining_time] - 剩余持续时间
## [br]• [member buff_id] - Buff 唯一标识
## [br][br]
## [b]使用示例：[/b]
## [codeblock]
## func apply(context: BuffContext) -> void:
##     var health = context.get_target_component(HealthComponent)
##     if health:
##         health.heal(10.0 * context.stacks)
## [/codeblock]
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name BuffContext
extends RefCounted

## 目标实体（Buff 作用的对象）
var target: Node

## 来源实体（施加 Buff 的对象，可为 null）
var source: Node

## 所属 Buff 实例（运行时状态）
var buff_instance: BuffInstance

## Buff 配置数据（静态配置）
var buff_data: BuffData


## 便捷属性：当前堆叠层数
var stacks: int:
	get:
		return buff_instance.current_stacks if buff_instance else 1


## 便捷属性：剩余持续时间
var remaining_time: float:
	get:
		return buff_instance.remaining_time if buff_instance else 0.0


## 便捷属性：Buff ID
var buff_id: StringName:
	get:
		return buff_data.buff_id if buff_data else &""


## 创建上下文实例（静态工厂方法）
static func create(
	p_target: Node,
	p_source: Node,
	p_instance: BuffInstance,
	p_data: BuffData
) -> BuffContext:
	var ctx := BuffContext.new()
	ctx.target = p_target
	ctx.source = p_source
	ctx.buff_instance = p_instance
	ctx.buff_data = p_data
	return ctx


## 获取目标实体上的组件。
## [br]封装了组件访问逻辑，效果实现无需直接操作目标。
## [br][br]
## @param type 组件类型（如 HealthComponent）
## @return 组件实例，未找到则返回 null
func get_target_component(type) -> Node:
	if target and target.has_method("get_component"):
		return target.get_component(type)
	return null


## 获取来源实体上的组件。
## [br][br]
## @param type 组件类型
## @return 组件实例，未找到则返回 null
func get_source_component(type) -> Node:
	if source and source.has_method("get_component"):
		return source.get_component(type)
	return null
