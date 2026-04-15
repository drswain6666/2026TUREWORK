## Main gameplay scene composition root.
##
## Runtime details are delegated to bootstrap/session helpers so this node
## only owns scene-level state and wiring.
class_name PlayScene
extends Node

const PlayScenePlayerSessionScript = preload("res://src/content/scenes/play_scene/play_scene_player_session.gd")
const PlaySceneLevelSessionScript = preload("res://src/content/scenes/play_scene/play_scene_level_session.gd")
const PlaySceneBootstrapScript = preload("res://src/content/scenes/play_scene/play_scene_bootstrap.gd")
const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")
const PlayerDeathSequenceControllerScript = preload(
	"res://src/content/scenes/play_scene/player_death_sequence_controller.gd"
)

@export var hero_select_scene: PackedScene
@export var character_spawn_position: Vector2 = Vector2.ZERO

var _session_state: PlaySceneSessionState = PlaySceneSessionState.new()
var _screen_transition: ColorRect = null
var _battle_hud: BattleHUD = null
var _level_manager: Node = null
var _entity_layer: Node2D = null
var _chest_level_manager: Node = null
var _task_manager: Node = null
var _player_death_sequence_controller: Node = null
var _vision_system: Node = null

const DEFAULT_HERO_ID: String = "garen"


func _ready() -> void:
	PlaySceneBootstrapScript.initialize(self)
	_player_death_sequence_controller = get_node_or_null("PlayerDeathSequenceController")
	if _player_death_sequence_controller == null:
		var ctrl: Node = PlayerDeathSequenceControllerScript.new()
		ctrl.name = "PlayerDeathSequenceController"
		add_child(ctrl)
		_player_death_sequence_controller = ctrl


func _exit_tree() -> void:
	if _player_death_sequence_controller and _player_death_sequence_controller.has_method("abort_sequence"):
		_player_death_sequence_controller.abort_sequence()


func _static_analysis_anchor() -> void:
	var _session_ref: PlaySceneSessionState = _session_state
	var _hero_select_ref: Control = _session_state.hero_select_ui
	var _world_items_ref: PlaySceneWorldItems = _session_state.world_items


func get_session_state() -> PlaySceneSessionState:
	return _session_state


func set_battle_hud(hud: BattleHUD) -> void:
	_battle_hud = hud


func get_battle_hud() -> BattleHUD:
	return _battle_hud


func set_screen_transition(transition: ColorRect) -> void:
	_screen_transition = transition


func get_screen_transition() -> ColorRect:
	return _screen_transition


func set_level_manager(level_manager: Node) -> void:
	_level_manager = level_manager


func get_level_manager() -> Node:
	return _level_manager


func set_entity_layer(entity_layer: Node2D) -> void:
	_entity_layer = entity_layer


func set_chest_level_manager(manager: Node) -> void:
	_chest_level_manager = manager


func get_chest_level_manager() -> Node:
	return _chest_level_manager


func set_task_manager(manager: Node) -> void:
	_task_manager = manager


func get_task_manager() -> Node:
	return _task_manager


func set_vision_system(system: Node) -> void:
	_vision_system = system


func get_vision_system() -> Node:
	return _vision_system


func set_current_character(character: Node) -> void:
	_session_state.current_character = character
	if character != null:
		InventoryRuntimeScript.set_owner_entity(character)
	if _vision_system != null and _vision_system.has_method("set_viewer"):
		var viewer: Node2D = character as Node2D
		_vision_system.call("set_viewer", viewer)


func get_current_character() -> Node:
	return _session_state.current_character


func set_hero_select_ui(hero_select_ui: Control) -> void:
	_session_state.hero_select_ui = hero_select_ui


func get_hero_select_ui() -> Control:
	return _session_state.hero_select_ui


func set_level_ended(level_ended: bool) -> void:
	_session_state.level_ended = level_ended


func is_level_ended() -> bool:
	return _session_state.level_ended


func set_world_items(world_items: PlaySceneWorldItems) -> void:
	_session_state.world_items = world_items


func get_world_items() -> PlaySceneWorldItems:
	return _session_state.world_items


func get_default_hero_id() -> String:
	return DEFAULT_HERO_ID


func get_level_progression() -> LevelProgressionRuntime:
	return _session_state.level_progression


func add_character_to_scene(character: Node) -> void:
	_get_entity_parent().add_child(character)


func bind_character_died_signal(character: Node) -> void:
	if character == null or not character.has_signal("died"):
		return
	if not character.died.is_connected(handle_game_over):
		character.died.connect(handle_game_over)


func set_camera_follow_target(target: Node2D) -> void:
	var camera: Node = get_node_or_null("Camera2D")
	if camera and "follow_target" in camera:
		camera.follow_target = target
		if camera is FollowCamera:
			(camera as FollowCamera).reset_runtime_zoom_delta()
		if camera.has_method("notify_follow_target_changed"):
			camera.notify_follow_target_changed()


func default_hero_id_for_direct_start() -> String:
	return DEFAULT_HERO_ID


func _default_hero_id_for_direct_start() -> String:
	return default_hero_id_for_direct_start()


func get_entity_layer_for_world_items() -> Node2D:
	return _entity_layer


func get_current_character_for_world_items() -> Node:
	return get_current_character()


func cleanup_runtime_nodes_for_fail_transition(fail_character: Entity) -> void:
	var world_items: PlaySceneWorldItems = get_world_items()
	if world_items and world_items.has_method("clear_world_items"):
		world_items.clear_world_items()
	var entity_layer: Node = get_entity_layer_for_world_items()
	if entity_layer == null:
		return
	for child: Node in entity_layer.get_children():
		if fail_character != null and child == fail_character:
			continue
		child.queue_free()


func show_hero_select() -> void:
	PlayScenePlayerSessionScript.show_hero_select(self)


func _show_hero_select() -> void:
	show_hero_select()


func on_hero_selected(hero_id: String) -> void:
	PlayScenePlayerSessionScript.handle_hero_selected(self, hero_id)


func _on_hero_selected(hero_id: String) -> void:
	on_hero_selected(hero_id)


func spawn_hero(hero_id: String) -> void:
	PlayScenePlayerSessionScript.spawn_hero(self, hero_id)


func _spawn_hero(hero_id: String) -> void:
	spawn_hero(hero_id)


func handle_game_over(character: Entity) -> void:
	if is_level_ended():
		return
	if character == null:
		return
	var current_character: Node = get_current_character()
	if current_character != null and character != current_character:
		return
	if is_player_death_sequence_running():
		return
	_session_state.death_sequence_running = true
	_session_state.death_sequence_token += 1
	_session_state.pending_fail_character = character
	var token: int = _session_state.death_sequence_token
	if _player_death_sequence_controller and _player_death_sequence_controller.has_method("start_sequence"):
		_player_death_sequence_controller.start_sequence(character, token)
		return
	notify_player_death_sequence_finished(token)


func begin_level() -> void:
	_clear_player_death_sequence_state()
	PlaySceneLevelSessionScript.begin_level(self)


func _begin_level() -> void:
	begin_level()


func handle_level_fail(character: Entity) -> void:
	_clear_player_death_sequence_state(false)
	await PlaySceneLevelSessionScript.handle_level_fail(self, character)


func _handle_level_fail(character: Entity) -> void:
	await handle_level_fail(character)


func handle_level_win() -> void:
	if is_player_death_sequence_running():
		return
	_clear_player_death_sequence_state()
	await PlaySceneLevelSessionScript.handle_level_win(self)


func _handle_level_win() -> void:
	await handle_level_win()


func notify_level_result(is_win: bool) -> void:
	PlaySceneLevelSessionScript.notify_level_result(self, is_win)


func _notify_level_result(is_win: bool) -> void:
	notify_level_result(is_win)


func bind_level_manager_signals() -> void:
	PlaySceneLevelSessionScript.bind_level_manager_signals(self)


func _bind_level_manager_signals() -> void:
	bind_level_manager_signals()


func on_wave_timer_updated(_wave_index: int, remaining_seconds: float) -> void:
	var battle_hud: BattleHUD = get_battle_hud()
	if battle_hud:
		battle_hud.set_level_time_remaining(remaining_seconds)


func _on_wave_timer_updated(_wave_index: int, remaining_seconds: float) -> void:
	on_wave_timer_updated(_wave_index, remaining_seconds)


func on_next_wave_confirmation_requested(next_wave_index: int) -> void:
	if is_player_death_sequence_running():
		return
	var battle_hud: BattleHUD = get_battle_hud()
	if battle_hud:
		battle_hud.show_next_wave_confirm(next_wave_index)


func _on_next_wave_confirmation_requested(next_wave_index: int) -> void:
	on_next_wave_confirmation_requested(next_wave_index)


func on_next_wave_confirmed() -> void:
	if is_player_death_sequence_running():
		return
	reset_character_for_new_wave()
	var level_manager: Node = get_level_manager()
	if level_manager and level_manager.has_method("confirm_start_next_wave"):
		level_manager.confirm_start_next_wave()


func _on_next_wave_confirmed() -> void:
	on_next_wave_confirmed()


func on_all_waves_finished() -> void:
	if is_player_death_sequence_running():
		return
	handle_level_win()


func _on_all_waves_finished() -> void:
	on_all_waves_finished()


func _get_entity_parent() -> Node:
	if _entity_layer:
		return _entity_layer
	return self


func reset_character_for_new_wave() -> void:
	_clear_player_death_sequence_state()
	PlayScenePlayerSessionScript.reset_character_for_new_wave(self)


func _reset_character_for_new_wave() -> void:
	reset_character_for_new_wave()


func apply_configured_map_scene_if_needed() -> void:
	PlaySceneLevelSessionScript.apply_configured_map_scene_if_needed(self)


func _apply_configured_map_scene_if_needed() -> void:
	apply_configured_map_scene_if_needed()


func fade_out_overlay() -> Tween:
	var screen_transition: ColorRect = get_screen_transition()
	if not screen_transition:
		return null
	var tween: Tween = create_tween()
	tween.tween_property(screen_transition, "color:a", 0.0, 1.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	return tween


func fade_in_overlay() -> Tween:
	var screen_transition: ColorRect = get_screen_transition()
	if not screen_transition:
		return null
	var tween: Tween = create_tween()
	tween.tween_property(screen_transition, "color:a", 1.0, 1.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN)
	return tween


func notify_player_death_sequence_finished(token: int) -> void:
	if not is_player_death_sequence_token_active(token):
		return
	var character: Entity = _session_state.pending_fail_character
	_session_state.death_sequence_running = false
	_session_state.pending_fail_character = null
	if is_level_ended():
		return
	handle_level_fail(character)


func is_player_death_sequence_running() -> bool:
	return _session_state.death_sequence_running


func is_player_death_sequence_token_active(token: int) -> bool:
	return _session_state.death_sequence_running and _session_state.death_sequence_token == token


func _clear_player_death_sequence_state(restore_view: bool = true) -> void:
	_session_state.death_sequence_running = false
	_session_state.pending_fail_character = null
	if (
		restore_view
		and
		_player_death_sequence_controller
		and _player_death_sequence_controller.has_method("is_running")
		and bool(_player_death_sequence_controller.call("is_running"))
	):
		_player_death_sequence_controller.abort_sequence()
