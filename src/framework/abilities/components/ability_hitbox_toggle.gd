## 命中盒开关组件 (Ability Hitbox Toggle)
## 负责在技能激活期间，按指定的时间轴控制 Ability.hitbox_toggle。
## 适用于怪物等没有 AnimationPlayer 控制属性的情况。
class_name AbilityHitboxToggle
extends AbilityComponent

## 命中盒开启持续时间
@export var duration: float = 0.2

func _activate(context: AbilityContext):
	var ability = context.ability
	if not ability: return
	
	# 开启判定
	ability.hitbox_toggle = true
	
	# 持续一段时间
	if duration > 0:
		await get_tree().create_timer(duration, false).timeout
	
	# 关闭判定
	ability.hitbox_toggle = false
