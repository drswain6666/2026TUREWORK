## 持续伤害效果 (Damage Over Time Effect)
##
## 每隔一段时间对目标造成伤害（DoT）。
## [br]适用于中毒、灼烧、流血等 Buff。
## [br][br]
## [b]功能特性：[/b]
## [br]• 可配置伤害间隔和伤害量
## [br]• 支持堆叠层数倍增
## [br]• DoT 无击退；无 HitEffectData，并置 [member DamageData.suppress_hit_particles] 以跳过受击爆发粒子
## [br][br]
## [b]配置示例（中毒）：[/b]
## [codeblock]
## damage_per_tick: 5.0      # 每次5点伤害
## tick_interval: 1.0        # 每1秒伤害一次
## scale_with_stacks: true   # 受堆叠影响
## [/codeblock]
## [br]
## [b]伤害特点：[/b]
## [br]• 无方向（direction = Vector2.ZERO）
## [br]• 无击退（knockback_force = 0）
## [br]• hit_effect = null 且 suppress_hit_particles = true（闪白/抖动仍可由 EntityVisual 默认处理）
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name DamageOverTimeEffect
extends BuffEffect

## 每次伤害的数值。
@export var damage_per_tick: float = 5.0

## 伤害间隔（秒）。
## [br]数值越小伤害频率越高。
@export var tick_interval: float = 1.0

## 伤害是否受堆叠层数影响。
## [br]开启后伤害 = damage_per_tick × 当前层数。
@export var scale_with_stacks: bool = true

## 内部计时器
var _timer: float = 0.0


func apply(_context: BuffContext) -> void:
	_timer = 0.0


func remove(_context: BuffContext) -> void:
	pass


func tick(context: BuffContext, delta: float) -> void:
	_timer += delta
	
	while _timer >= tick_interval:
		_timer -= tick_interval
		_deal_damage(context)


func on_stack_changed(_context: BuffContext, _old_stacks: int, _new_stacks: int) -> void:
	pass


## 造成伤害
func _deal_damage(context: BuffContext) -> void:
	var target := context.target
	if not target:
		return
	
	# 通过 HealthComponent 验证目标有效性
	var health_comp := context.get_target_component(HealthComponent)
	if not health_comp:
		return
	
	var final_damage := damage_per_tick
	if scale_with_stacks and context.buff_instance:
		final_damage *= context.buff_instance.current_stacks
	
	var damage_data := DamageData.new()
	damage_data.amount = final_damage
	damage_data.direction = Vector2.ZERO
	damage_data.knockback_force = 0.0
	damage_data.hit_effect = null
	damage_data.suppress_hit_particles = true
	
	target.apply_damage(final_damage, damage_data)


func get_debug_description() -> String:
	return "DoT: %.1f dmg every %.1fs" % [damage_per_tick, tick_interval]
