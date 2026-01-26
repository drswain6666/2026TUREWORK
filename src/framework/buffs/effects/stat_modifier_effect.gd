## 属性修改效果 (Stat Modifier Effect)
## 通过 StatModifier 修改目标的属性值。
## 支持堆叠时数值叠加。
class_name StatModifierEffect
extends BuffEffect

## 要应用的属性修饰器列表
@export var modifiers: Array[StatModifier] = []


## 应用效果：将所有修饰器添加到目标的 StatContainer
func apply(context: BuffContext) -> void:
	var stat_container = context.get_target_component(StatContainer)
	if not stat_container:
		push_warning("[StatModifierEffect] 目标没有 StatContainer 组件")
		return
	
	for mod in modifiers:
		if mod:
			# 复制修饰器确保实例隔离
			var instance := mod.duplicate() as StatModifier
			# 使用 Buff ID 作为 source_id，便于批量移除
			instance.source_id = context.buff_id
			# 设置持续时间为 -1（由 BuffInstance 管理生命周期）
			instance.duration = -1.0
			stat_container.add_modifier(instance)


## 移除效果：从目标的 StatContainer 移除所有该 Buff 的修饰器
func remove(context: BuffContext) -> void:
	var stat_container = context.get_target_component(StatContainer)
	if not stat_container:
		return
	
	# 按来源 ID 移除所有修饰器
	stat_container.remove_modifier(context.buff_id)


## 堆叠变化时：重新应用修饰器（更新堆叠倍数）
func on_stack_changed(context: BuffContext, _old_stacks: int, new_stacks: int) -> void:
	# 简单实现：移除后重新应用
	# 高级实现可以只更新数值而不重建实例
	remove(context)
	
	var stat_container = context.get_target_component(StatContainer)
	if not stat_container:
		return
	
	for mod in modifiers:
		if mod:
			var instance := mod.duplicate() as StatModifier
			instance.source_id = context.buff_id
			instance.duration = -1.0
			# 堆叠数影响效果值
			instance.stack_count = new_stacks
			instance.max_stacks = context.buff_data.max_stacks
			stat_container.add_modifier(instance)


## 调试描述
func get_debug_description() -> String:
	var desc := "StatModifierEffect: "
	for mod in modifiers:
		if mod:
			desc += "[%d: %.2f] " % [mod.stat_type, mod.value]
	return desc
