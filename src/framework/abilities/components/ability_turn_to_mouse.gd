## 朝向鼠标组件 (Ability Turn To Mouse)
##
## 技能激活时将施法者朝向转向鼠标位置。
## [br]常用于指向性技能，确保角色面向施法方向。
## [br][br]
## [b]工作原理：[/b]
## [br]计算施法者到鼠标的方向向量，设置为 facing_direction。
## [br][br]
## [b]使用场景：[/b]
## [br]• 投射物技能发射前转向
## [br]• 冲刺技能面向移动方向
## [br]• 配合 [AbilityTargetCursor] 使用
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name AbilityTurnToMouse
extends AbilityComponent


func _activate(context: AbilityContext) -> void:
	var mouse_pos = get_window().get_camera_2d().get_global_mouse_position()
	context.caster.facing_direction = (mouse_pos - context.caster.global_position).normalized()
