## 属性容器组件 (Stat Container Component)
## 运行时属性管理组件，挂载在 Entity 上，负责：
## - 从 EntityStats 初始化基础属性值
## - 管理每个属性的修饰器栈
## - 提供属性查询和修改接口
## - 处理时效修饰器的生命周期
class_name StatContainer
extends Node

## 属性变化信号，用于通知 UI 或其他系统
signal stat_changed(stat_type: int, old_value: float, new_value: float)
## 修饰器被添加时触发
signal modifier_added(modifier)
## 修饰器被移除时触发
signal modifier_removed(source_id: String, stat_type: int)
const ALL_STAT_TYPES: int = -1

## 基础属性值缓存（从 EntityStats 读取）
var _base_stats: Dictionary = {}
## 每个属性的修饰器栈
var _modifier_stacks: Dictionary = {}
## 计算结果缓存
var _cached_values: Dictionary = {}
## 脏标记（标记哪些属性需要重新计算）
var _dirty_flags: Dictionary = {}

## 是否有需要 tick 的时效修饰器
var _has_timed_modifiers: bool = false


func _ready() -> void:
	set_process(false)  # 默认关闭 process，有时效修饰器时再开启


func _process(delta: float) -> void:
	_tick_modifiers(delta)


## 从 EntityStats 资源初始化基础属性
func initialize(stats) -> void:
	_base_stats.clear()
	_cached_values.clear()
	_dirty_flags.clear()
	
	# 使用 StatType.Type 枚举值确保一致性
	# 0=MAX_HEALTH, 1=CURRENT_HEALTH, 2=MAX_ENERGY, 3=CURRENT_ENERGY, 4=MOVE_SPEED
	# 5=ATTACK_POWER, 6=ATTACK_SPEED, 7=DEFENSE, 8=CRIT_RATE, 9=CRIT_DAMAGE
	# 10=ENERGY_REGEN, 11=ABILITY_RANGE_BONUS, 12=HEALTH_REGEN, 13=ATTACK_RANGE_POINTS
	
	# 映射 EntityStats 的属性
	_base_stats[StatType.Type.MAX_HEALTH] = stats.max_health
	_base_stats[StatType.Type.MAX_ENERGY] = stats.energy_max if "energy_max" in stats else 0.0
	_base_stats[StatType.Type.CURRENT_ENERGY] = stats.energy_current if "energy_current" in stats else _base_stats[StatType.Type.MAX_ENERGY]
	_base_stats[StatType.Type.ENERGY_REGEN] = stats.energy_regen_per_second if "energy_regen_per_second" in stats else 0.0
	_base_stats[StatType.Type.HEALTH_REGEN] = stats.health_regen_per_second if "health_regen_per_second" in stats else 0.0
	_base_stats[StatType.Type.MOVE_SPEED] = stats.speed
	
	# 战斗属性（如果 EntityStats 已扩展）
	if "attack_power" in stats:
		_base_stats[StatType.Type.ATTACK_POWER] = stats.attack_power
	else:
		_base_stats[StatType.Type.ATTACK_POWER] = 10.0  # 默认值
	
	# 攻速逻辑先屏蔽，get_stat 统一返回 1.0；此处仍写入基础值供调试/后续接入
	if "attack_speed" in stats:
		_base_stats[StatType.Type.ATTACK_SPEED] = stats.attack_speed
	else:
		_base_stats[StatType.Type.ATTACK_SPEED] = 1.0  # 默认 100% 攻速
	
	if "defense" in stats:
		_base_stats[StatType.Type.DEFENSE] = stats.defense
	else:
		_base_stats[StatType.Type.DEFENSE] = 0.0
	
	if "crit_rate" in stats:
		_base_stats[StatType.Type.CRIT_RATE] = stats.crit_rate
	else:
		_base_stats[StatType.Type.CRIT_RATE] = 0.0
	
	if "crit_damage" in stats:
		_base_stats[StatType.Type.CRIT_DAMAGE] = stats.crit_damage
	else:
		_base_stats[StatType.Type.CRIT_DAMAGE] = 1.5
	
	# 技能属性默认值
	_base_stats[StatType.Type.ABILITY_RANGE_BONUS] = 0.0
	if "attack_range_points" in stats:
		_base_stats[StatType.Type.ATTACK_RANGE_POINTS] = float(stats.attack_range_points)
	else:
		_base_stats[StatType.Type.ATTACK_RANGE_POINTS] = 0.0

	if "magazine_max" in stats:
		_base_stats[StatType.Type.MAGAZINE_MAX] = float(stats.magazine_max)
	else:
		_base_stats[StatType.Type.MAGAZINE_MAX] = 0.0
	if "reserve_ammo_max" in stats:
		_base_stats[StatType.Type.RESERVE_AMMO_MAX] = float(stats.reserve_ammo_max)
	else:
		_base_stats[StatType.Type.RESERVE_AMMO_MAX] = 0.0
	if "reload_time_seconds" in stats:
		_base_stats[StatType.Type.RELOAD_TIME_SECONDS] = float(stats.reload_time_seconds)
	else:
		_base_stats[StatType.Type.RELOAD_TIME_SECONDS] = 0.0
	if "jam_chance" in stats:
		_base_stats[StatType.Type.JAM_CHANCE] = float(stats.jam_chance)
	else:
		_base_stats[StatType.Type.JAM_CHANCE] = 0.0
	if "jam_auto_reload_delay_seconds" in stats:
		_base_stats[StatType.Type.JAM_AUTO_RELOAD_DELAY_SECONDS] = float(stats.jam_auto_reload_delay_seconds)
	else:
		_base_stats[StatType.Type.JAM_AUTO_RELOAD_DELAY_SECONDS] = 0.0

	# 初始化所有属性的脏标记
	for stat_type in _base_stats.keys():
		_dirty_flags[stat_type] = true


## 获取属性的最终计算值
func get_stat(stat_type: int) -> float:
	# 如果标记为脏，重新计算
	if _dirty_flags.get(stat_type, true):
		_recalculate(stat_type)
	
	return _cached_values.get(stat_type, _get_base_stat(stat_type))


## 获取属性的基础值（不含修饰器）
func get_base_stat(stat_type: int) -> float:
	return _get_base_stat(stat_type)


## 设置属性的基础值（通常用于等级提升等永久性变化）
func set_base_stat(stat_type: int, value: float) -> void:
	_base_stats[stat_type] = value
	_mark_dirty(stat_type)


## 添加一个修饰器
func add_modifier(mod) -> void:
	var stat_type: int = int(mod.stat_type)
	
	# 确保该属性有修饰器栈
	if not _modifier_stacks.has(stat_type):
		var stack := ModifierStack.new()
		stack.stack_changed.connect(_on_stack_changed.bind(stat_type))
		_modifier_stacks[stat_type] = stack
	
	_modifier_stacks[stat_type].add_modifier(mod)
	
	# 检查是否需要启用时效处理
	if not mod.is_permanent():
		_has_timed_modifiers = true
		set_process(true)
	
	modifier_added.emit(mod)


## 根据来源 ID 移除修饰器
## @param source_id: 来源标识符
## @param stat_type: 可选，指定只移除某个属性的修饰器。ALL_STAT_TYPES 表示移除所有属性
func remove_modifier(source_id: String, stat_type: int = ALL_STAT_TYPES) -> void:
	if stat_type > ALL_STAT_TYPES:
		# 只移除指定属性的修饰器
		if _modifier_stacks.has(stat_type):
			_modifier_stacks[stat_type].remove_modifier_by_source(source_id)
		modifier_removed.emit(source_id, stat_type)
	else:
		# 移除所有属性中该来源的修饰器
		for st in _modifier_stacks.keys():
			_modifier_stacks[st].remove_modifier_by_source(source_id)
		modifier_removed.emit(source_id, ALL_STAT_TYPES)


## 清空指定属性的所有修饰器
func clear_modifiers(stat_type: int) -> void:
	if _modifier_stacks.has(stat_type):
		_modifier_stacks[stat_type].clear()


## 清空所有修饰器
func clear_all_modifiers() -> void:
	for stack in _modifier_stacks.values():
		stack.clear()
	_modifier_stacks.clear()
	_has_timed_modifiers = false
	set_process(false)


## 获取指定属性的修饰器栈（用于调试）
func get_modifier_stack(stat_type: int):
	return _modifier_stacks.get(stat_type)


## 获取所有属性的当前值（用于调试或 UI 显示）
func get_all_stats() -> Dictionary:
	var result := {}
	for stat_type in _base_stats.keys():
		result[stat_type] = get_stat(stat_type)
	return result


## 打印详细的属性计算信息（调试用）
func debug_print_stat(stat_type: int) -> String:
	var base := _get_base_stat(stat_type)
	var stack = _modifier_stacks.get(stat_type)
	
	var stat_names: Dictionary = {
		StatType.Type.MAX_HEALTH: "MAX_HEALTH",
		StatType.Type.CURRENT_HEALTH: "CURRENT_HEALTH",
		StatType.Type.MAX_ENERGY: "MAX_ENERGY",
		StatType.Type.CURRENT_ENERGY: "CURRENT_ENERGY",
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
	var stat_name: String = stat_names.get(stat_type, "UNKNOWN")
	var output := "=== %s ===\n" % stat_name
	output += StatCalculator.format_calculation(base, stack, stat_type)
	
	if stack:
		output += "\nModifiers:\n"
		output += stack.debug_print()
	
	return output


# ========== 内部方法 ==========

func _get_base_stat(stat_type: int) -> float:
	return _base_stats.get(stat_type, 0.0)


func _recalculate(stat_type: int) -> void:
	var base: float = _get_base_stat(stat_type)
	var stack = _modifier_stacks.get(stat_type)
	
	var old_value: float = _cached_values.get(stat_type, base)
	var new_value: float = StatCalculator.calculate(base, stack, stat_type)
	
	_cached_values[stat_type] = new_value
	_dirty_flags[stat_type] = false
	
	# 只有值真正变化时才发信号
	if not is_equal_approx(old_value, new_value):
		stat_changed.emit(stat_type, old_value, new_value)


func _mark_dirty(stat_type: int) -> void:
	_dirty_flags[stat_type] = true
	# 修饰器栈变化时必须立刻重算；若仅置脏而「此前已是脏」则跳过，会导致 stat_changed 不派发（例如 HEALTH_REGEN 从未被 get_stat 清脏时喝药水，被动回血计时器不会启动）。
	_recalculate(stat_type)


func _on_stack_changed(stat_type: int) -> void:
	_mark_dirty(stat_type)


func _tick_modifiers(delta: float) -> void:
	var any_expired := false
	
	for stat_type in _modifier_stacks.keys():
		var stack = _modifier_stacks[stat_type]
		if stack.tick(delta):
			any_expired = true
	
	# 检查是否还有时效修饰器
	if any_expired:
		_check_timed_modifiers()


func _check_timed_modifiers() -> void:
	_has_timed_modifiers = false
	
	for stack in _modifier_stacks.values():
		for mod in stack.get_all_modifiers():
			if not mod.is_permanent():
				_has_timed_modifiers = true
				return
	
	# 没有时效修饰器了，关闭 process
	if not _has_timed_modifiers:
		set_process(false)
