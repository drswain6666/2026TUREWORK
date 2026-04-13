## 将 [CombatEventBus.screen_shake] 转为本地 [FollowCamera] 屏震请求。
## 该桥接层统一管理相机震屏基础数据（倍率、上下限、轴向形态、频率），
## 让战斗事件侧只关心“命中事实”，不耦合相机手感细节。
extends Node

const _DEFAULT_SHAKE_PROFILE := preload("res://resources/system/camera/follow_camera_shake_default.tres")

@export var camera_shake_profile: CameraShakeProfile = _DEFAULT_SHAKE_PROFILE


func _ready() -> void:
	if not CombatEventBus.screen_shake.is_connected(_on_screen_shake):
		CombatEventBus.screen_shake.connect(_on_screen_shake)
	_apply_profile_to_camera()


func _exit_tree() -> void:
	if CombatEventBus.screen_shake.is_connected(_on_screen_shake):
		CombatEventBus.screen_shake.disconnect(_on_screen_shake)


func _on_screen_shake(raw_strength: float, raw_duration: float) -> void:
	var scene: PlayScene = get_parent() as PlayScene
	if scene == null:
		return
	var cam: Node = scene.get_node_or_null("Camera2D")
	if not (cam is FollowCamera):
		return

	_apply_profile_to_camera(cam as FollowCamera)

	var strength: float = raw_strength
	var duration: float = raw_duration
	if camera_shake_profile != null:
		strength = camera_shake_profile.remap_strength(raw_strength)
		duration = camera_shake_profile.remap_duration(raw_duration)

	if strength <= 0.0 or duration <= 0.0:
		return
	(cam as FollowCamera).start_screen_shake(strength, duration)


func _apply_profile_to_camera(camera: FollowCamera = null) -> void:
	if camera_shake_profile == null:
		return
	var target_camera: FollowCamera = camera
	if target_camera == null:
		var scene: PlayScene = get_parent() as PlayScene
		if scene == null:
			return
		var cam_node: Node = scene.get_node_or_null("Camera2D")
		target_camera = cam_node as FollowCamera
	if target_camera == null:
		return
	target_camera.configure_screen_shake_pattern(
		camera_shake_profile.轴向比例,
		camera_shake_profile.震动频率Hz
	)
