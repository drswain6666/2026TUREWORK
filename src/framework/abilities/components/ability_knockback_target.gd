## 击退目标组件 (Ability Knockback Target)
##
## 对目标施加击退效果，将其推离施法者。
## [br]适用于薇恩E（恶魔审判）、李青R等击退技能。
## [br][br]
## [b]功能特性：[/b]
## [br]• 可配置击退力度
## [br]• 击退方向为施法者指向目标
## [br]• 目标由 [AbilityTargetSearcher] 组件提供
## [br][br]
## [b]击退机制：[/b]
## [br]经 [CCComponent.apply_knockback] 叠加击退（无组件时 fallback 写 [member Entity.knockback_velocity]），
## [br]由 [EntityKnockbackMotion] 与 [MoverComponent] 在物理帧中结算位移。
## [br][br]
## [b]配置示例（薇恩E）：[/b]
## [codeblock]
## # 在技能场景中：
## AbilityTargetNearest
##   target_type = AUTO_NEAREST
##   requires_target = true
## AbilityKnockbackTarget
##   knockback_force: 400.0
##   (不再需要 auto_target_nearest)
## [/codeblock]
## [br]
## [b]注意：[/b]
## [br]目标选择逻辑已迁移到 [AbilityTargetSearcher] 体系。
## [br]此组件现在只负责从 [member AbilityContext.targets] 获取目标并应用击退。
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityKnockbackTarget
extends AbilityComponent

const _CCComponentScript = preload("res://src/framework/components/cc_component.gd")

## 击退力度。
## [br]数值越大击退距离越远。
@export var knockback_force: float = 400.0


func _activate(context: AbilityContext) -> void:
	var caster := context.caster as Entity
	if not caster:
		push_warning("[AbilityKnockbackTarget] 施法者不是 Entity")
		return
	
	# 从 AbilityStats.parameters 读取参数（优先）
	_load_parameters_from_stats(context)
	
	# 从 context.targets 获取目标（由 AbilityTargetSearcher 填充）
	if context.targets.is_empty():
		return
	
	var first_target = context.targets[0]
	if not (first_target is Entity):
		return
	
	var target: Entity = first_target as Entity
	
	# 计算击退方向：从施法者指向目标
	var direction := (target.global_position - caster.global_position).normalized()
	
	var cc_comp: Node = target.get_component(_CCComponentScript) as Node
	if cc_comp and cc_comp.has_method("apply_knockback"):
		cc_comp.call("apply_knockback", direction, knockback_force)
	else:
		target.knockback_velocity += direction * knockback_force


## 从 AbilityStats.parameters 加载参数
func _load_parameters_from_stats(context: AbilityContext) -> void:
	if not context.ability or not context.ability.stats:
		return
	
	var params := context.ability.stats.parameters
	if params.is_empty():
		return
	
	# 数据驱动：优先从配置读取
	knockback_force = params.get("knockback_force", params.get("knockback", knockback_force))
