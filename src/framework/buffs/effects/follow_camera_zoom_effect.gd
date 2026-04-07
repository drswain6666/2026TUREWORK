## Buff 期间调整主跟随相机缩放（经 [CombatEventBus] 投递，不直接操作摄像机）。
##
## 与 Godot [Camera2D.zoom] 一致：数值**越小**画面越远（拉远）；**越大**越近（拉近）。
## [member zoom_delta] 为**加在场景基础 zoom 上的增量**，拉远用**负数**（如 -0.35）。
class_name FollowCameraZoomEffect
extends BuffEffect

@export var zoom_delta: float = 0.0


func apply(context: BuffContext) -> void:
	_emit_delta(context, zoom_delta)


func remove(context: BuffContext) -> void:
	_emit_delta(context, -zoom_delta)


func _emit_delta(context: BuffContext, delta: float) -> void:
	if delta == 0.0:
		return
	if context == null or context.target == null:
		return
	CombatEventBus.emit_follow_camera_zoom_delta(context.target.get_instance_id(), delta)
