## 技能动画执行器 (Ability Animation Runner)
## 负责在技能激活时请求实体的表现层播放特定动画，可控制是否隐藏武器。
class_name AbilityAnimationRunner
extends AbilityComponent

@export var animation_name: String
@export var hide_weapon: bool = false

func _activate(context: AbilityContext):
	var caster = context.caster
	caster.play_anim(animation_name, true)
	
	if hide_weapon:
		var visual = caster.get_visual()
		if visual and visual.has_method("set_weapon_visible"):
			visual.set_weapon_visible(false)
			# 监听动作结束，自动恢复武器
			caster.animation_requested.connect(func(_name, priority): 
				if not priority: # 回到非高优先级（Idle/Run）时恢复
					visual.set_weapon_visible(true)
			, CONNECT_ONE_SHOT)
