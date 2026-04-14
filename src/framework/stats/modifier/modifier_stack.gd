## 修饰器栈 (Modifier Stack)
##
## 管理单个属性上的所有修饰器集合，提供增删查和时效处理功能。
## [br]被 [StatContainer] 用于管理每个属性类型的修饰器。
## [br][br]
## [b]核心功能：[/b]
## [br]• 添加/移除修饰器
## [br]• 支持堆叠和持续时间管理
## [br]• 按层级获取修饰器（供计算器使用）
class_name ModifierStack
extends RefCounted

## 当修饰器被添加或移除时触发
signal stack_changed

## 内部存储的修饰器列表
var _modifiers: Array = []


## 添加一个修饰器到栈中
## 如果存在相同来源的修饰器且支持堆叠，则尝试增加层数
func add_modifier(mod) -> void:
	# 检查是否存在相同来源的修饰器（用于堆叠逻辑）
	if mod.source_id != "":
		for existing in _modifiers:
			if existing.source_id == mod.source_id and existing.stat_type == mod.stat_type:
				# 尝试堆叠
				if existing.try_add_stack():
					existing.refresh_duration(mod.duration)
					stack_changed.emit()
					return
				# 已达最大堆叠，刷新持续时间
				existing.refresh_duration(mod.duration)
				stack_changed.emit()
				return
	
	# 没有可堆叠的，直接添加
	_modifiers.append(mod)
	stack_changed.emit()


## 根据来源 ID 移除所有匹配的修饰器
func remove_modifier_by_source(source_id: String) -> void:
	var removed: bool = false
	for i in range(_modifiers.size() - 1, -1, -1):
		if _modifiers[i].source_id == source_id:
			_modifiers.remove_at(i)
			removed = true
	
	if removed:
		stack_changed.emit()


## 移除指定的修饰器实例
func remove_modifier(mod) -> void:
	var idx: int = _modifiers.find(mod)
	if idx >= 0:
		_modifiers.remove_at(idx)
		stack_changed.emit()


## 获取指定层级的所有修饰器
func get_modifiers_by_layer(layer: int) -> Array:
	var result: Array = []
	for mod in _modifiers:
		if mod.layer == layer:
			result.append(mod)
	return result


## 获取所有修饰器
func get_all_modifiers() -> Array:
	return _modifiers.duplicate()


## 清空所有修饰器
func clear() -> void:
	if _modifiers.size() > 0:
		_modifiers.clear()
		stack_changed.emit()


## 处理时效修饰器的时间流逝
## 返回是否有修饰器过期被移除
func tick(delta: float) -> bool:
	var expired: bool = false
	
	for i in range(_modifiers.size() - 1, -1, -1):
		var mod = _modifiers[i]
		# 只处理非永久修饰器
		if not mod.is_permanent():
			mod.duration -= delta
			if mod.duration <= 0.0:
				_modifiers.remove_at(i)
				expired = true
	
	if expired:
		stack_changed.emit()
	
	return expired


## 检查栈是否为空
func is_empty() -> bool:
	return _modifiers.size() == 0


## 获取修饰器数量
func size() -> int:
	return _modifiers.size()


## 调试用：打印栈内所有修饰器信息
func debug_print() -> String:
	var stat_names: Dictionary = {
		StatType.Type.MAX_HEALTH: "MAX_HEALTH",
		StatType.Type.CURRENT_HEALTH: "CURRENT_HEALTH",
		StatType.Type.MOVE_SPEED: "MOVE_SPEED",
		StatType.Type.ATTACK_POWER: "ATTACK_POWER",
		StatType.Type.ATTACK_SPEED: "ATTACK_SPEED",
		StatType.Type.DEFENSE: "DEFENSE",
		StatType.Type.CRIT_RATE: "CRIT_RATE",
		StatType.Type.CRIT_DAMAGE: "CRIT_DAMAGE",
		StatType.Type.ENERGY_REGEN: "ENERGY_REGEN",
		StatType.Type.ABILITY_RANGE_BONUS: "ABILITY_RANGE_BONUS",
		StatType.Type.HEALTH_REGEN: "HEALTH_REGEN",
		StatType.Type.ATTACK_RANGE_POINTS: "ATTACK_RANGE_POINTS",
		StatType.Type.MAGAZINE_MAX: "MAGAZINE_MAX",
		StatType.Type.RESERVE_AMMO_MAX: "RESERVE_AMMO_MAX",
		StatType.Type.RELOAD_TIME_SECONDS: "RELOAD_TIME_SECONDS",
		StatType.Type.JAM_CHANCE: "JAM_CHANCE",
		StatType.Type.JAM_AUTO_RELOAD_DELAY_SECONDS: "JAM_AUTO_RELOAD_DELAY_SECONDS",
	}
	var output: String = "ModifierStack (%d modifiers):\n" % _modifiers.size()
	for mod in _modifiers:
		var stat_name: String = stat_names.get(mod.stat_type, "UNKNOWN")
		output += "  - [%s] %s: %.2f (layer=%d, stacks=%d/%d, duration=%.1f)\n" % [
			mod.source_id if mod.source_id != "" else "anonymous",
			stat_name,
			mod.value,
			mod.layer,
			mod.stack_count,
			mod.max_stacks,
			mod.duration
		]
	return output
