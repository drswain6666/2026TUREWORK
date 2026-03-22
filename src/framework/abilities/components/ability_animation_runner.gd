## 动画播放组件 (Ability Animation Runner)
##
## 在技能激活时请求施法者播放特定动画。
## [br]支持角色动画和武器动画同时控制。
## [br][br]
## [b]功能特性：[/b]
## [br]• 播放角色全身动画
## [br]• 播放武器动画
## [br]• 自动设置高优先级防止被打断
## [br][br]
## [b]动画优先级：[/b]
## [br]技能动画会进入高优先级状态，不会被移动等低优先级动画打断。
## [br][br]
## [b]配置示例：[/b]
## [codeblock]
## animation_name: "attack"          # 角色动画名
## weapon_animation_name: "slash"    # 武器动画名
## [/codeblock]
## [br]
## [b]注意事项：[/b]
## [br]• 施法者需实现 play_anim() 方法
## [br]• 武器动画需要 Visual 节点实现 play_weapon_animation()
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityAnimationRunner
extends AbilityComponent

## 要播放的角色动画名称。
## [br]对应 AnimatedSprite2D 的动画名。
@export var animation_name: String

## 要播放的武器动画名称。
## [br]由 Visual 节点的 WeaponAnimation 播放。
@export var weapon_animation_name: String


func _activate(context: AbilityContext) -> void:
	var caster = context.caster
	
	if animation_name and not animation_name.is_empty():
		caster.play_anim(animation_name, true)
	else:
		# 即使没有全身动画，如果指定了武器动画，也要进入高优先级状态
		if weapon_animation_name and not weapon_animation_name.is_empty():
			caster.play_anim("", true)
	
	if weapon_animation_name and not weapon_animation_name.is_empty():
		var visual = caster.get_visual()
		if visual and visual.has_method("play_weapon_animation"):
			visual.play_weapon_animation(weapon_animation_name)


func should_execute_in_phase(phase: Ability.CastPhase) -> bool:
	return phase == Ability.CastPhase.WINDUP
