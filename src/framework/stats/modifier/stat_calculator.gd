## 属性计算器 (Stat Calculator)
##
## 纯函数式静态工具类，负责根据基础值和修饰器栈计算最终属性值。
## [br][br]
## [b]计算公式：[/b]
## [br]最终值 = (基础值 + 扁平加成) × (1 + 百分比加成) × 百分比乘算 + 最终加成
## [br][br]
## [b]层级顺序：[/b]
## [br]1. FLAT_ADD (层级 0) - 基础加法
## [br]2. PERCENT_ADD (层级 1) - 百分比加法（累加）
## [br]3. PERCENT_MULT (层级 2) - 百分比乘法（连乘）
## [br]4. FINAL_ADD (层级 3) - 最终加法
class_name StatCalculator


## 百分比加成层：移速在多个减速/加速并存时，取「最强减速 + 最强加速」再相加（而非全部百分比简单相加）。
static func _aggregate_percent_add(stack, stat_type: int) -> float:
	var mods: Array = stack.get_modifiers_by_layer(1)  # PERCENT_ADD
	if stat_type != StatType.Type.MOVE_SPEED:
		var sum_plain := 0.0
		for mod in mods:
			sum_plain += mod.get_effective_value()
		return sum_plain
	var max_neg := 0.0
	var max_pos := 0.0
	for mod in mods:
		var v: float = mod.get_effective_value()
		if v < 0.0:
			max_neg = minf(max_neg, v)
		else:
			max_pos = maxf(max_pos, v)
	return max_neg + max_pos


## 根据基础值和修饰器栈计算最终属性值
## @param base: 属性的基础值（来自 EntityStats）
## @param stack: 该属性的修饰器栈（ModifierStack 类型）
## @param stat_type: 属性类型（[enum StatType.Type]），用于移速等特殊聚合规则
## @return: 计算后的最终值
static func calculate(base: float, stack, stat_type: int = -1) -> float:
	if stack == null or stack.is_empty():
		return base
	
	# 分层累加
	var flat_add := 0.0
	var percent_add := 0.0
	var percent_mult := 1.0
	var final_add := 0.0
	
	# 扁平加成层
	for mod in stack.get_modifiers_by_layer(0):  # FLAT_ADD
		flat_add += mod.get_effective_value()
	
	# 百分比加成层
	percent_add = _aggregate_percent_add(stack, stat_type)
	
	# 百分比乘算层（连乘）
	for mod in stack.get_modifiers_by_layer(2):  # PERCENT_MULT
		percent_mult *= (1.0 + mod.get_effective_value())
	
	# 最终加成层
	for mod in stack.get_modifiers_by_layer(3):  # FINAL_ADD
		final_add += mod.get_effective_value()
	
	# 应用公式：(base + flat) * (1 + percent_add) * percent_mult + final
	var result := (base + flat_add) * (1.0 + percent_add) * percent_mult + final_add
	
	return result


## 计算并返回详细的计算过程（用于调试）
## @return: 包含各层贡献值的字典
static func calculate_detailed(base: float, stack, stat_type: int = -1) -> Dictionary:
	var flat_add := 0.0
	var percent_add := 0.0
	var percent_mult := 1.0
	var final_add := 0.0
	
	if stack != null and not stack.is_empty():
		for mod in stack.get_modifiers_by_layer(0):  # FLAT_ADD
			flat_add += mod.get_effective_value()
		
		percent_add = _aggregate_percent_add(stack, stat_type)
		
		for mod in stack.get_modifiers_by_layer(2):  # PERCENT_MULT
			percent_mult *= (1.0 + mod.get_effective_value())
		
		for mod in stack.get_modifiers_by_layer(3):  # FINAL_ADD
			final_add += mod.get_effective_value()
	
	var after_flat := base + flat_add
	var after_percent_add := after_flat * (1.0 + percent_add)
	var after_percent_mult := after_percent_add * percent_mult
	var final_value := after_percent_mult + final_add
	
	return {
		"base": base,
		"flat_add": flat_add,
		"after_flat": after_flat,
		"percent_add": percent_add,
		"after_percent_add": after_percent_add,
		"percent_mult": percent_mult,
		"after_percent_mult": after_percent_mult,
		"final_add": final_add,
		"final_value": final_value,
	}


## 格式化计算过程为可读字符串（用于调试输出）
static func format_calculation(base: float, stack, stat_type: int = -1) -> String:
	var details := calculate_detailed(base, stack, stat_type)
	
	var output := "Stat Calculation:\n"
	output += "  Base: %.2f\n" % details["base"]
	output += "  + Flat Add: %.2f = %.2f\n" % [details["flat_add"], details["after_flat"]]
	output += "  × (1 + %.2f%%) = %.2f\n" % [details["percent_add"] * 100, details["after_percent_add"]]
	output += "  × %.2f = %.2f\n" % [details["percent_mult"], details["after_percent_mult"]]
	output += "  + Final Add: %.2f = %.2f\n" % [details["final_add"], details["final_value"]]
	
	return output
