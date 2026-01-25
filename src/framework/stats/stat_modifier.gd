## 属性修饰器资源 (Stat Modifier Resource)
## 定义对某个属性的修改效果，可被 Buff、装备、技能等系统复用。
## 修饰器通过分层计算确保效果可预测：
## 最终值 = (基础值 + 扁平加成) * (1 + 百分比加成) * 百分比乘算 + 最终加成
class_name StatModifier
extends Resource

## 修饰层级枚举，决定该修饰器参与哪个计算阶段
enum ModifyLayer {
	## 扁平加成：直接加到基础值上
	FLAT_ADD,
	## 百分比加成：累加后乘算（+10% +20% = +30%）
	PERCENT_ADD,
	## 百分比乘算：连乘计算（*1.1 *1.2 = *1.32）
	PERCENT_MULT,
	## 最终加成：在所有计算完成后再加
	FINAL_ADD,
}

@export_group("Modifier Settings")
## 目标属性类型（使用 StatType.Type 枚举值）
@export var stat_type: int = 0  # StatType.Type.MAX_HEALTH
## 修饰层级
@export var layer: ModifyLayer = ModifyLayer.FLAT_ADD
## 修饰数值（百分比类型使用小数，如 0.1 表示 10%）
@export var value: float = 0.0

@export_group("Lifecycle")
## 来源标识符：用于按来源批量移除修饰器（如 buff_id、equipment_id）
@export var source_id: String = ""
## 持续时间（秒），-1 表示永久生效
@export var duration: float = -1.0

@export_group("Stacking")
## 当前堆叠层数
@export var stack_count: int = 1
## 最大堆叠层数
@export var max_stacks: int = 1


## 创建修饰器的便捷工厂方法
static func create(
	p_stat_type: int,
	p_value: float,
	p_layer: int = 0,  # ModifyLayer.FLAT_ADD
	p_source_id: String = "",
	p_duration: float = -1.0
) -> StatModifier:
	var mod := StatModifier.new()
	mod.stat_type = p_stat_type
	mod.value = p_value
	mod.layer = p_layer
	mod.source_id = p_source_id
	mod.duration = p_duration
	return mod


## 尝试增加堆叠层数，返回是否成功
func try_add_stack() -> bool:
	if stack_count < max_stacks:
		stack_count += 1
		return true
	return false


## 重置持续时间（用于刷新型 Buff）
func refresh_duration(new_duration: float = -1.0) -> void:
	if new_duration > 0:
		duration = new_duration


## 检查是否为永久修饰器
func is_permanent() -> bool:
	return duration < 0.0


## 获取修饰器的有效数值（考虑堆叠）
func get_effective_value() -> float:
	return value * stack_count
