## 持续治疗效果 (Heal Over Time Effect)
##
## 每隔一段时间对目标进行治疗（HoT）。
## [br]适用于回血、再生、生命恢复等 Buff。
## [br][br]
## [b]功能特性：[/b]
## [br]• 可配置治疗间隔和治疗量
## [br]• 支持堆叠层数倍增
## [br]• 自动管理内部计时器
## [br][br]
## [b]配置示例（盖伦被动）：[/b]
## [codeblock]
## heal_per_tick: 5.0        # 每次治疗5点
## tick_interval: 2.0        # 每2秒治疗一次
## scale_with_stacks: false  # 不受堆叠影响
## [/codeblock]
## [br]
## [b]注意事项：[/b]
## [br]• 目标需有 [HealthComponent]
## [br]• 计时器状态会被 [method Resource.duplicate] 隔离
## @tutorial(Buff系统指南): res://学习报告/系统指南/Buff系统指南.md
class_name HealOverTimeEffect
extends BuffEffect

## 每次治疗的数值。
@export var heal_per_tick: float = 5.0

## 治疗间隔（秒）。
## [br]数值越小治疗频率越高。
@export var tick_interval: float = 2.0

## 治疗是否受堆叠层数影响。
## [br]开启后治疗量 = heal_per_tick × 当前层数。
@export var scale_with_stacks: bool = false

## 为 true 时在 Buff 施加当帧立刻治疗一次（仍参与 [member tick_interval] 的后续周期）。
@export var immediate_tick_on_apply: bool = false

## 内部计时器
var _timer: float = 0.0


func apply(context: BuffContext) -> void:
	_timer = 0.0
	if immediate_tick_on_apply:
		_heal_target(context)


func remove(_context: BuffContext) -> void:
	pass


func tick(context: BuffContext, delta: float) -> void:
	_timer += delta
	
	while _timer >= tick_interval:
		_timer -= tick_interval
		_heal_target(context)


func on_stack_changed(_context: BuffContext, _old_stacks: int, _new_stacks: int) -> void:
	pass


## 进行治疗
func _heal_target(context: BuffContext) -> void:
	var health_comp: HealthComponent = context.get_target_component(HealthComponent)
	if not health_comp:
		return
	
	var final_heal := heal_per_tick
	if scale_with_stacks and context.buff_instance:
		final_heal *= context.buff_instance.current_stacks
	
	health_comp.heal(final_heal)


func get_debug_description() -> String:
	return "HoT: %.1f heal every %.1fs" % [heal_per_tick, tick_interval]
