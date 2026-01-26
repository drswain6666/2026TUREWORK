## 持续伤害效果 (Damage Over Time Effect)
## 每隔一段时间对目标造成伤害。
## 常用于中毒、灼烧、流血等 DoT 类 Buff。
class_name DamageOverTimeEffect
extends BuffEffect

## 每次伤害的数值
@export var damage_per_tick: float = 5.0

## 伤害间隔（秒）
@export var tick_interval: float = 1.0

## 伤害是否受堆叠层数影响
@export var scale_with_stacks: bool = true

## 内部计时器
var _timer: float = 0.0


## 应用效果时重置计时器
func apply(_context: BuffContext) -> void:
	_timer = 0.0


## 移除效果（DoT 无需特殊清理）
func remove(_context: BuffContext) -> void:
	pass


## 每帧更新：累计时间并在间隔到达时造成伤害
func tick(context: BuffContext, delta: float) -> void:
	_timer += delta
	
	while _timer >= tick_interval:
		_timer -= tick_interval
		_deal_damage(context)


## 堆叠变化时不需要特殊处理（伤害在 tick 时动态计算）
func on_stack_changed(_context: BuffContext, _old_stacks: int, _new_stacks: int) -> void:
	pass


## 造成伤害
func _deal_damage(context: BuffContext) -> void:
	var target := context.target
	if not target or not target.has_method("apply_damage"):
		return
	
	# 计算最终伤害
	var final_damage := damage_per_tick
	if scale_with_stacks and context.buff_instance:
		final_damage *= context.buff_instance.current_stacks
	
	# 创建伤害数据（DoT 伤害通常没有方向和击退）
	var damage_data := DamageData.new()
	damage_data.direction = Vector2.ZERO
	damage_data.knockback_force = 0.0
	# DoT 伤害不需要打击特效
	damage_data.hit_effect = null
	
	# 应用伤害
	target.apply_damage(final_damage, damage_data)


## 调试描述
func get_debug_description() -> String:
	return "DoT: %.1f dmg every %.1fs" % [damage_per_tick, tick_interval]
