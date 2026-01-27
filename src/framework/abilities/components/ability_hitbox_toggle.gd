## 命中盒开关组件 (Ability Hitbox Toggle)
##
## 在技能激活期间，按指定时间控制命中盒的开启和关闭。
## [br]支持单次模式和周期性模式。
## [br][br]
## [b]工作流程（单次模式）：[/b]
## [codeblock]
## 1. 技能激活
## 2. 设置 ability.hitbox_toggle = true（开启判定）
## 3. 等待 duration 秒
## 4. 设置 ability.hitbox_toggle = false（关闭判定）
## [/codeblock]
## [br]
## [b]工作流程（周期性模式）：[/b]
## [codeblock]
## 1. 技能激活
## 2. 每 tick_interval 秒开启一次触发盒
## 3. 开启后持续 active_duration 秒
## 4. 关闭触发盒，等待下一次tick
## 5. 重复直到总持续时间结束
## [/codeblock]
## [br]
## [b]使用场景：[/b]
## [br]• 怪物近战攻击（单次模式）
## [br]• 简单的即时技能（单次模式）
## [br]• 持续伤害技能（周期性模式，如盖伦E）
## [br][br]
## [b]注意事项：[/b]
## [br]需要 [HitboxSpawner] 配合使用，直接挂载在 Ability 下时会自动管理触发盒
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityHitboxToggle
extends AbilityComponent

## 是否使用周期性模式。
## [br]• false: 单次开启，持续 duration 秒后关闭
## [br]• true: 周期性开启关闭，每 tick_interval 秒开启一次，持续 active_duration 秒
@export var periodic_mode: bool = false

## 命中盒开启持续时间（秒）。
## [br]单次模式：在此时间内 hitbox_toggle 为 true
## [br]周期性模式：每次开启后持续的时间
@export var duration: float = 0.2

## 周期性模式：每次伤害的间隔（秒）
@export var tick_interval: float = 0.5

## 周期性模式：总持续时间（秒）。
## [br]如果技能配置中有 duration 参数，会优先使用配置值。
## [br]此值仅作为备用。
@export var total_duration: float = 3.0

## 周期性模式：是否立即触发第一次
@export var immediate_first_tick: bool = true


func _activate(context: AbilityContext) -> void:
	var ability = context.ability
	if not ability:
		return
	
	# 从技能配置读取参数（优先）
	_load_parameters_from_stats(context)
	
	if periodic_mode:
		_activate_periodic(ability)
	else:
		_activate_single(ability)


## 从 AbilityStats.parameters 加载参数
## 优先使用 Stats 中的配置，否则使用 @export 默认值
func _load_parameters_from_stats(context: AbilityContext) -> void:
	if not context.ability or not context.ability.stats:
		return
	
	var params := context.ability.stats.parameters
	if params.is_empty():
		return
	
	# 数据驱动：优先从配置读取
	if periodic_mode:
		total_duration = params.get("duration", total_duration)
		tick_interval = params.get("tick_interval", params.get("interval", tick_interval))
		duration = params.get("active_duration", params.get("hitbox_duration", duration))
	else:
		duration = params.get("duration", params.get("hitbox_duration", duration))


## 单次模式：开启一段时间后关闭
func _activate_single(ability: Ability) -> void:
	# 开启判定
	ability.hitbox_toggle = true
	
	# 持续一段时间
	if duration > 0:
		await get_tree().create_timer(duration, false).timeout
	
	# 关闭判定
	ability.hitbox_toggle = false


## 周期性模式：周期性开启关闭
func _activate_periodic(ability: Ability) -> void:
	# 如果立即触发第一次，先开启一次
	if immediate_first_tick:
		ability.hitbox_toggle = true
		await get_tree().create_timer(duration).timeout
		ability.hitbox_toggle = false
	
	# 计算剩余时间
	var remaining_time = total_duration - (duration if immediate_first_tick else 0.0)
	var elapsed_time = 0.0
	
	# 周期性开启关闭
	while elapsed_time < remaining_time:
		await get_tree().create_timer(tick_interval).timeout
		elapsed_time += tick_interval
		
		if elapsed_time >= remaining_time:
			break
		
		# 开启触发盒
		ability.hitbox_toggle = true
		await get_tree().create_timer(duration).timeout
		# 关闭触发盒
		ability.hitbox_toggle = false
	
	# 确保最后关闭
	ability.hitbox_toggle = false
