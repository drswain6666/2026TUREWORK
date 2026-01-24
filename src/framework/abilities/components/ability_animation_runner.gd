## 技能动画执行器 (Ability Animation Runner)
## 负责在技能激活时请求实体的表现层播放特定动画，可控制是否隐藏武器。
class_name AbilityAnimationRunner
extends AbilityComponent

@export var animation_name: String
@export var weapon_animation_name: String

func _activate(context: AbilityContext):
	var caster = context.caster
	
	if animation_name and not animation_name.is_empty():
		caster.play_anim(animation_name, true)
	else:
		# 核心修复：即使没有全身动画，如果指定了武器动画，也要进入高优先级状态，防止被移动动画打断
		if weapon_animation_name and not weapon_animation_name.is_empty():
			caster.play_anim("", true)
	
	if weapon_animation_name and not weapon_animation_name.is_empty():
		var visual = caster.get_visual()
		if visual and visual.has_method("play_weapon_animation"):
			visual.play_weapon_animation(weapon_animation_name)
