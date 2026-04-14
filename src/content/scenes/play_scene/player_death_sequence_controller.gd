## 玩家死亡演出编排：慢镜、镜头、黑幕、角色红化、血效与收尾回调。
class_name PlayerDeathSequenceController
extends Node

const _DEFAULT_BLOOD_VFX_SCENE := preload("res://src/content/vfx/player_death_blood_vfx.tscn")

@export_range(0.05, 1.0, 0.01) var slow_time_scale: float = 0.18
@export_range(0.05, 1.0, 0.01) var death_float_text_speed_scale: float = 0.35
@export_range(0.0, 10.0, 0.01) var death_text_delay_seconds: float = 3.8
@export_range(0.1, 30.0, 0.01) var total_duration_seconds: float = 8.0
@export var death_camera_zoom_delta: float = 0.55
@export_range(0.01, 2.0, 0.01) var death_camera_zoom_transition_seconds: float = 0.24
@export var death_camera_vertical_bias_delta: float = -22.0
@export_range(0.01, 2.0, 0.01) var death_camera_bias_motion_seconds: float = 0.55
@export_range(0.0, 16.0, 0.1) var death_camera_impact_shake_strength: float = 3.4
@export_range(0.0, 2.0, 0.01) var death_camera_impact_shake_seconds: float = 0.22
@export var death_text: String = "死亡"
@export var blood_vfx_scene: PackedScene = _DEFAULT_BLOOD_VFX_SCENE

var _running: bool = false
var _active_token: int = 0
var _character: Entity = null
var _time_scale_before: float = 1.0
var _zoom_applied: bool = false
var _zoom_delta_applied: float = 0.0
var _camera_motion_applied: bool = false
var _camera_vertical_bias_before: float = 0.0
var _camera_dead_zone_before: Vector2 = Vector2.ZERO
var _camera_use_look_ahead_before: bool = false
var _camera_motion_tween: Tween = null
var _active_blood_vfx: Node = null
var _timers: Array[Timer] = []
var _temporarily_hidden_visible_nodes: Array[Node] = []
var _battle_hud_visible_before: bool = true
var _float_text_speed_scale_before: float = 1.0


func _ready() -> void:
	set_process(false)


func _exit_tree() -> void:
	_cleanup_sequence(true)


func is_running() -> bool:
	return _running


func start_sequence(character: Entity, token: int) -> void:
	if character == null or not is_instance_valid(character):
		return
	if _running:
		return
	var scene: PlayScene = _get_scene()
	if scene == null:
		return
	_running = true
	_active_token = token
	_character = character
	_time_scale_before = Engine.time_scale
	Engine.time_scale = clampf(slow_time_scale, 0.01, 1.0)
	_apply_float_text_speed_scale()

	_apply_camera_zoom()
	_hide_battle_hud()
	_hide_background_canvas_items()
	_set_character_tint(true)
	_spawn_blood_vfx()
	_show_overlay_initial()

	var text_delay_sec: float = maxf(0.0, death_text_delay_seconds)
	var text_anim_sec: float = maxf(0.05, _get_overlay_death_text_anim_duration())
	## 结束定时器不得早于「死亡文字」展示与渐出，否则 [_clear_timers] 会拆掉尚未触发的 Timer，表现为无渐出。
	var min_total_sec: float = text_delay_sec + text_anim_sec + 0.35
	var effective_total_sec: float = maxf(total_duration_seconds, min_total_sec)
	_schedule_timer(text_delay_sec, Callable(self, "_on_show_death_text").bind(token))
	_schedule_timer(effective_total_sec, Callable(self, "_on_sequence_finished").bind(token))


func abort_sequence() -> void:
	_cleanup_sequence(true)
	_running = false
	_active_token = 0
	_character = null


func _show_overlay_initial() -> void:
	var overlay: Node = _get_overlay()
	if overlay and overlay.has_method("show_overlay"):
		overlay.show_overlay(death_text)


func _on_show_death_text(token: int) -> void:
	if not _is_token_active(token):
		return
	var overlay: Node = _get_overlay()
	if overlay and overlay.has_method("set_death_text_visible"):
		overlay.set_death_text_visible(true)


func _on_sequence_finished(token: int) -> void:
	if not _is_token_active(token):
		return
	var scene: PlayScene = _get_scene()
	_clear_timers()
	_restore_time_scale()
	_restore_float_text_speed_scale()
	_restore_camera_zoom()
	_set_character_tint(false)
	_free_blood_vfx()
	_running = false
	_active_token = 0
	if scene != null:
		scene.notify_player_death_sequence_finished(token)
	_character = null


func _cleanup_sequence(restore_view: bool) -> void:
	set_process(false)
	_clear_timers()
	_restore_time_scale()
	_restore_float_text_speed_scale()
	_restore_camera_zoom()
	_set_character_tint(false)
	_free_blood_vfx()
	if restore_view:
		_restore_background_canvas_items()
		_restore_battle_hud()
		var overlay: Node = _get_overlay()
		if overlay and overlay.has_method("hide_overlay"):
			overlay.hide_overlay()


func _restore_time_scale() -> void:
	Engine.time_scale = _time_scale_before


func _apply_float_text_speed_scale() -> void:
	_float_text_speed_scale_before = 1.0
	if not is_instance_valid(FloatText):
		return
	if FloatText.has_method("get_runtime_animation_speed_scale"):
		_float_text_speed_scale_before = float(FloatText.call("get_runtime_animation_speed_scale"))
	if FloatText.has_method("set_runtime_animation_speed_scale"):
		FloatText.call(
			"set_runtime_animation_speed_scale",
			clampf(death_float_text_speed_scale, 0.05, 1.0)
		)


func _restore_float_text_speed_scale() -> void:
	if not is_instance_valid(FloatText):
		return
	if FloatText.has_method("set_runtime_animation_speed_scale"):
		FloatText.call(
			"set_runtime_animation_speed_scale",
			clampf(_float_text_speed_scale_before, 0.05, 4.0)
		)


func _apply_camera_zoom() -> void:
	_zoom_applied = false
	_zoom_delta_applied = 0.0
	_camera_motion_applied = false
	_kill_camera_motion_tween()
	var scene: PlayScene = _get_scene()
	if scene == null:
		return
	var cam: FollowCamera = scene.get_node_or_null("Camera2D") as FollowCamera
	if cam == null:
		return
	_camera_vertical_bias_before = cam.vertical_bias
	_camera_dead_zone_before = cam.dead_zone_half_size
	_camera_use_look_ahead_before = cam.use_look_ahead
	_camera_motion_applied = true

	# 死亡镜头：收紧视野控制，降低跟随抖动，强化冲击感。
	cam.use_look_ahead = false
	cam.dead_zone_half_size = Vector2.ZERO
	if death_camera_impact_shake_strength > 0.0 and death_camera_impact_shake_seconds > 0.0:
		cam.start_screen_shake(death_camera_impact_shake_strength, death_camera_impact_shake_seconds)

	if absf(death_camera_zoom_delta) > 0.0001:
		var old_duration: float = cam.zoom_transition_duration
		cam.zoom_transition_duration = maxf(0.01, death_camera_zoom_transition_seconds)
		cam.add_runtime_zoom_delta(death_camera_zoom_delta)
		cam.zoom_transition_duration = old_duration
		_zoom_applied = true
		_zoom_delta_applied = death_camera_zoom_delta

	if absf(death_camera_vertical_bias_delta) <= 0.0001:
		return
	var first_bias: float = _camera_vertical_bias_before + death_camera_vertical_bias_delta * 1.12
	var final_bias: float = _camera_vertical_bias_before + death_camera_vertical_bias_delta
	_camera_motion_tween = create_tween()
	_camera_motion_tween.tween_property(
		cam,
		"vertical_bias",
		first_bias,
		maxf(0.05, death_camera_bias_motion_seconds * 0.42)
	).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_camera_motion_tween.tween_property(
		cam,
		"vertical_bias",
		final_bias,
		maxf(0.05, death_camera_bias_motion_seconds * 0.58)
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _restore_camera_zoom() -> void:
	var scene: PlayScene = _get_scene()
	var cam: FollowCamera = null
	if scene != null:
		cam = scene.get_node_or_null("Camera2D") as FollowCamera
	if cam != null:
		if _zoom_applied:
			var old_duration: float = cam.zoom_transition_duration
			cam.zoom_transition_duration = 0.0
			cam.add_runtime_zoom_delta(-_zoom_delta_applied)
			cam.zoom_transition_duration = old_duration
		if _camera_motion_applied:
			cam.use_look_ahead = _camera_use_look_ahead_before
			cam.dead_zone_half_size = _camera_dead_zone_before
			cam.vertical_bias = _camera_vertical_bias_before
	_kill_camera_motion_tween()
	_zoom_applied = false
	_zoom_delta_applied = 0.0
	_camera_motion_applied = false


func _kill_camera_motion_tween() -> void:
	if _camera_motion_tween != null and is_instance_valid(_camera_motion_tween):
		_camera_motion_tween.kill()
	_camera_motion_tween = null


func _set_character_tint(active: bool) -> void:
	if _character == null or not is_instance_valid(_character):
		return
	if not _character.has_method("get_visual"):
		return
	var visual: Node = _character.get_visual()
	if visual and visual.has_method("set_death_sequence_tint"):
		visual.call("set_death_sequence_tint", active)


func _hide_background_canvas_items() -> void:
	_restore_background_canvas_items()
	var scene: PlayScene = _get_scene()
	if scene == null:
		return
	_hide_visible_node_for_sequence(scene.get_node_or_null("Map"))
	_hide_visible_node_for_sequence(scene.get_node_or_null("ReachTaskZoneVisuals"))
	_hide_visible_node_for_sequence(scene.get_node_or_null("WorldItems"))
	_hide_visible_node_for_sequence(scene.get_node_or_null("SpawnPointsPreview"))
	_hide_visible_node_for_sequence(scene.get_node_or_null("OverheadBarCanvas"))
	_hide_visible_node_for_sequence(scene.get_node_or_null("WorldUI"))

	var entity_layer: Node = scene.get_entity_layer_for_world_items()
	if entity_layer == null:
		return
	for child: Node in entity_layer.get_children():
		if child == _character:
			continue
		_hide_visible_node_for_sequence(child)


func _hide_visible_node_for_sequence(node: Node) -> void:
	if node == null:
		return
	if not ("visible" in node):
		return
	if not bool(node.get("visible")):
		return
	node.set("visible", false)
	_temporarily_hidden_visible_nodes.append(node)


func _restore_background_canvas_items() -> void:
	for node: Node in _temporarily_hidden_visible_nodes:
		if node == null or not is_instance_valid(node):
			continue
		if "visible" in node:
			node.set("visible", true)
	_temporarily_hidden_visible_nodes.clear()


func _hide_canvas_item_for_sequence(item: CanvasItem) -> void:
	if item == null:
		return
	_hide_visible_node_for_sequence(item)


func _hide_battle_hud() -> void:
	var scene: PlayScene = _get_scene()
	if scene == null:
		return
	var hud: BattleHUD = scene.get_battle_hud()
	if hud == null:
		return
	_battle_hud_visible_before = hud.visible
	hud.visible = false


func _restore_battle_hud() -> void:
	var scene: PlayScene = _get_scene()
	if scene == null:
		return
	var hud: BattleHUD = scene.get_battle_hud()
	if hud == null:
		return
	hud.visible = _battle_hud_visible_before


func _spawn_blood_vfx() -> void:
	_free_blood_vfx()
	var scene: PlayScene = _get_scene()
	if scene == null or blood_vfx_scene == null:
		return
	var inst: Node = blood_vfx_scene.instantiate()
	var parent: Node = scene.get_entity_layer_for_world_items()
	if parent == null:
		parent = scene
	parent.add_child(inst)
	if inst is Node2D and _character != null and is_instance_valid(_character):
		var pos: Vector2 = _character.global_position
		if _character.has_method("get_physics_position"):
			pos = _character.get_physics_position()
		(inst as Node2D).global_position = pos
	var spray_dir: Vector2 = Vector2.ZERO
	if _character != null and is_instance_valid(_character):
		spray_dir = _character.get_last_damage_hit_direction()
		if spray_dir.length() <= 0.1:
			spray_dir = -_character.facing_direction
		if spray_dir.length() > 0.01:
			spray_dir = spray_dir.normalized()
		var visual: EntityVisual = _character.get_visual()
		if visual != null and is_instance_valid(visual):
			spray_dir.x *= signf(visual.scale.x)
	if inst.has_method("play_once"):
		inst.call("play_once", spray_dir)
	_active_blood_vfx = inst


func _free_blood_vfx() -> void:
	if _active_blood_vfx != null and is_instance_valid(_active_blood_vfx):
		_active_blood_vfx.queue_free()
	_active_blood_vfx = null


func _schedule_timer(wait_seconds: float, callback: Callable) -> void:
	var timer: Timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = maxf(0.0, wait_seconds)
	timer.ignore_time_scale = true
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(timer)
	_timers.append(timer)
	timer.timeout.connect(_on_timer_timeout.bind(timer, callback), CONNECT_ONE_SHOT)
	timer.start()


func _on_timer_timeout(timer: Timer, callback: Callable) -> void:
	_timers.erase(timer)
	if is_instance_valid(timer):
		timer.queue_free()
	if callback.is_valid():
		callback.call()


func _clear_timers() -> void:
	for timer: Timer in _timers:
		if timer != null and is_instance_valid(timer):
			timer.stop()
			timer.queue_free()
	_timers.clear()


func _is_token_active(token: int) -> bool:
	if not _running:
		return false
	if token != _active_token:
		return false
	var scene: PlayScene = _get_scene()
	if scene == null:
		return false
	return scene.is_player_death_sequence_token_active(token)


func _get_scene() -> PlayScene:
	return get_parent() as PlayScene


func _get_overlay() -> Node:
	var scene: PlayScene = _get_scene()
	if scene == null:
		return null
	return scene.get_node_or_null("PlayerDeathOverlay")


func _get_overlay_death_text_anim_duration() -> float:
	var overlay: Node = _get_overlay()
	if overlay != null and overlay.get("death_text_anim_duration") != null:
		return float(overlay.get("death_text_anim_duration"))
	return 1.05
