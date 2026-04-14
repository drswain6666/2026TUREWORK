## 属性修改效果 (Stat Modifier Effect)
##
## 通过 [StatModifier] 修改目标的属性值（攻击力、移速、防御等）。
## [br]是最常用的 Buff 效果类型之一。
## [br][br]
## [b]功能特性：[/b]
## [br]• 支持多个属性同时修改
## [br]• 支持堆叠时数值叠加
## [br]• Buff 结束时自动移除所有修改
## [br][br]
## [b]修改器层级：[/b]
## [br]属性计算按以下顺序：
## [codeblock]
## 最终值 = (基础值 + FLAT_ADD) × (1 + PERCENT_ADD) × PERCENT_MULT + FINAL_ADD
## [/codeblock]
## [br]
## [b]配置步骤：[/b]
## [br]1. 在 BuffData 的 effects 数组中添加此效果
## [br]2. 在 [member modifiers] 中添加 [StatModifier] 资源
## [br]3. 为每个修改器配置 stat_type、layer、value
## [br][br]
## [b]示例配置（移速+30%）：[/b]
## [codeblock]
## StatModifier:
##   stat_type: StatType.Type.MOVE_SPEED
##   layer: StatModifier.ModifyLayer.PERCENT_ADD
##   value: 0.3
## [/codeblock]
## [br]
## [b]示例配置（攻击力+50）：[/b]
## [codeblock]
## StatModifier:
##   stat_type: StatType.Type.ATTACK_POWER
##   layer: StatModifier.ModifyLayer.FLAT_ADD
##   value: 50.0
## [/codeblock]
## @tutorial(属性修饰器系统): res://学习报告/系统指南/属性修饰器系统.md
class_name StatModifierEffect
extends BuffEffect

## 要应用的属性修饰器列表。
## [br]每个修饰器定义一个属性修改：类型、层级、数值。
## [br][br]
## [b]可用属性类型：[/b]
## [br]• StatType.Type.MAX_HEALTH - 最大生命值
## [br]• StatType.Type.ATTACK_SPEED - 攻击速度
## [br]• StatType.Type.MOVE_SPEED - 移动速度
## [br]• StatType.Type.DEFENSE - 防御力
## [br]• StatType.Type.ATTACK_POWER - 攻击力
## [br]• StatType.Type.JAM_CHANCE / JAM_AUTO_RELOAD_DELAY_SECONDS - 卡壳概率与自动换弹等待（弹药玩法）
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
