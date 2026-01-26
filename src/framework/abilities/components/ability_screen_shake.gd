## 屏幕振动组件 (Screen Shake Component)
##
## 技能释放时触发屏幕晃动效果，增强打击感。
## [br]仅对玩家角色生效，避免敌人技能也触发振动。
## [br][br]
## [b]功能特性：[/b]
## [br]• 可配置振动强度和持续时间
## [br]• 自动查找场景中的主摄像机
## [br]• 非玩家施法者自动跳过
## [br][br]
## [b]配置示例：[/b]
## [codeblock]
## strength: 5.0   # 振动强度（像素偏移）
## duration: 0.2   # 持续时间（秒）
## [/codeblock]
## [br]
## [b]摄像机要求：[/b]
## [br]• 摄像机需加入 "main_camera" 组
## [br]• 需实现 shake(strength, duration) 方法
## @tutorial(技能系统指南): res://学习报告/系统指南/技能系统指南.md
class_name ScreenShakeComponent
extends AbilityComponent

## 振动强度（像素偏移量）。
## [br]数值越大振动幅度越大。
@export var strength: float = 5.0

## 振动持续时间（秒）。
@export var duration: float = 0.2


func _activate(context: AbilityContext) -> void:
	# 校验：屏幕振动仅对玩家生效
	var caster = context.caster
	if not (caster and (caster.is_in_group("player") or caster.name.to_lower().contains("player"))):
		push_warning("[ScreenShakeComponent] 非玩家实体触发屏幕振动，已跳过")
		return
		
	# 寻找场景中的主摄像机
	var cameras = get_tree().get_nodes_in_group("main_camera")
	if cameras.size() > 0:
		var cam = cameras[0]
		if cam.has_method("shake"):
			cam.shake(strength, duration)
