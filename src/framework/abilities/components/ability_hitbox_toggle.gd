## 命中盒开关组件 (Ability Hitbox Toggle)
##
## 在技能激活期间，按指定时间控制命中盒的开启和关闭。
## [br]适用于没有 AnimationPlayer 控制的情况（如怪物技能）。
## [br][br]
## [b]工作流程：[/b]
## [codeblock]
## 1. 技能激活
## 2. 设置 ability.hitbox_toggle = true（开启判定）
## 3. 等待 duration 秒
## 4. 设置 ability.hitbox_toggle = false（关闭判定）
## [/codeblock]
## [br]
## [b]使用场景：[/b]
## [br]• 怪物近战攻击
## [br]• 简单的即时技能
## [br]• 不需要复杂动画同步的技能
## [br][br]
## [b]注意事项：[/b]
## [br]需要 [AbilitySpawnManifest] 配合使用，并设置 use_toggle_control = true
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityHitboxToggle
extends AbilityComponent

## 命中盒开启持续时间（秒）。
## [br]在此时间内 hitbox_toggle 为 true。
@export var duration: float = 0.2


func _activate(context: AbilityContext) -> void:
	var ability = context.ability
	if not ability:
		return
	
	# 开启判定
	ability.hitbox_toggle = true
	
	# 持续一段时间
	if duration > 0:
		await get_tree().create_timer(duration, false).timeout
	
	# 关闭判定
	ability.hitbox_toggle = false
