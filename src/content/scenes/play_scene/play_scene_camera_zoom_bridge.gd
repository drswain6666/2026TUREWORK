## 将 [CombatEventBus.follow_camera_zoom_delta] 转为本地玩家 [FollowCamera] 的累加 zoom 修正。
extends Node


func _ready() -> void:
	if not CombatEventBus.follow_camera_zoom_delta.is_connected(_on_follow_camera_zoom_delta):
		CombatEventBus.follow_camera_zoom_delta.connect(_on_follow_camera_zoom_delta)


func _exit_tree() -> void:
	if CombatEventBus.follow_camera_zoom_delta.is_connected(_on_follow_camera_zoom_delta):
		CombatEventBus.follow_camera_zoom_delta.disconnect(_on_follow_camera_zoom_delta)


func _on_follow_camera_zoom_delta(entity_instance_id: int, delta: float) -> void:
	var scene: PlayScene = get_parent() as PlayScene
	if scene == null:
		return
	var character: Node = scene.get_current_character()
	if character == null or character.get_instance_id() != entity_instance_id:
		return
	var cam: Node = scene.get_node_or_null("Camera2D")
	if cam is FollowCamera:
		(cam as FollowCamera).add_runtime_zoom_delta(delta)
