## Buff 效果上下文 (Buff Context)
## 传递给 BuffEffect 的执行上下文，包含所有必要的引用信息。
## 设计目的：让效果实现无需关心如何获取目标、来源等信息。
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


## 创建上下文实例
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


## 获取目标实体上的组件
## @param type: 组件类型
## @return: 组件实例，未找到则返回 null
func get_target_component(type) -> Node:
	if target and target.has_method("get_component"):
		return target.get_component(type)
	return null


## 获取来源实体上的组件
## @param type: 组件类型
## @return: 组件实例，未找到则返回 null
func get_source_component(type) -> Node:
	if source and source.has_method("get_component"):
		return source.get_component(type)
	return null
