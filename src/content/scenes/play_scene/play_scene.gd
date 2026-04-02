## Main gameplay scene composition root.
##
## Runtime details are delegated to bootstrap/session helpers so this node
## only owns scene-level state and wiring.
class_name PlayScene
extends Node

const PlayScenePlayerSessionScript = preload("res://src/content/scenes/play_scene/play_scene_player_session.gd")
const PlaySceneLevelSessionScript = preload("res://src/content/scenes/play_scene/play_scene_level_session.gd")
const PlaySceneBootstrapScript = preload("res://src/content/scenes/play_scene/play_scene_bootstrap.gd")

@export var hero_select_scene: PackedScene
@export var character_spawn_position: Vector2 = Vector2.ZERO

var _current_character: Node = null
var _hero_select_ui: Control = null
var _screen_transition: ColorRect = null
var _battle_hud: BattleHUD = null
var _level_manager: Node = null
var _entity_layer: Node2D = null
var _level_ended: bool = false
var _world_items: PlaySceneWorldItems = null

const DEFAULT_HERO_ID: String = "garen"


func _ready() -> void:
	PlaySceneBootstrapScript.initialize(self)


func _static_analysis_anchor() -> void:
	var _hero_select_ref: Control = _hero_select_ui
	var _world_items_ref: PlaySceneWorldItems = _world_items


func _default_hero_id_for_direct_start() -> String:
	return DEFAULT_HERO_ID


func get_entity_layer_for_world_items() -> Node2D:
	return _entity_layer


func get_current_character_for_world_items() -> Node:
	return _current_character


func _show_hero_select() -> void:
	PlayScenePlayerSessionScript.show_hero_select(self)


func _on_hero_selected(hero_id: String) -> void:
	PlayScenePlayerSessionScript.handle_hero_selected(self, hero_id)


func _spawn_hero(hero_id: String) -> void:
	PlayScenePlayerSessionScript.spawn_hero(self, hero_id)


func handle_game_over(character: Entity) -> void:
	if _level_ended:
		return
	_handle_level_fail(character)


func _begin_level() -> void:
	PlaySceneLevelSessionScript.begin_level(self)


func _handle_level_fail(character: Entity) -> void:
	await PlaySceneLevelSessionScript.handle_level_fail(self, character)


func _handle_level_win() -> void:
	await PlaySceneLevelSessionScript.handle_level_win(self)


func _notify_level_result(is_win: bool) -> void:
	PlaySceneLevelSessionScript.notify_level_result(self, is_win)


func _bind_level_manager_signals() -> void:
	PlaySceneLevelSessionScript.bind_level_manager_signals(self)


func _on_wave_timer_updated(_wave_index: int, remaining_seconds: float) -> void:
	if _battle_hud:
		_battle_hud.set_level_time_remaining(remaining_seconds)


func _on_next_wave_confirmation_requested(next_wave_index: int) -> void:
	if _battle_hud:
		_battle_hud.show_next_wave_confirm(next_wave_index)


func _on_next_wave_confirmed() -> void:
	_reset_character_for_new_wave()
	if _level_manager and _level_manager.get_state() == EnemyLevelManager.ManagerState.WAITING_CONFIRM:
		_level_manager.confirm_start_next_wave()


func _on_all_waves_finished() -> void:
	_handle_level_win()


func _get_entity_parent() -> Node:
	if _entity_layer:
		return _entity_layer
	return self


func _reset_character_for_new_wave() -> void:
	PlayScenePlayerSessionScript.reset_character_for_new_wave(self)


func _apply_configured_map_scene_if_needed() -> void:
	PlaySceneLevelSessionScript.apply_configured_map_scene_if_needed(self)


func fade_out_overlay() -> Tween:
	if not _screen_transition:
		return null
	var tween: Tween = create_tween()
	tween.tween_property(_screen_transition, "color:a", 0.0, 1.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	return tween


func fade_in_overlay() -> Tween:
	if not _screen_transition:
		return null
	var tween: Tween = create_tween()
	tween.tween_property(_screen_transition, "color:a", 1.0, 1.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN)
	return tween
