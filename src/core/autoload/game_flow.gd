## 游戏流程控制器 (Game Flow)
##
## 统一管理全局流程阶段：
## LOGO(预留) -> HOME -> HERO_SELECT -> LEVEL -> RESULT -> HOME
## [br]当前 LOGO 阶段仅保留结构并默认跳过。
extends Node

signal state_changed(new_state: FlowState)

enum FlowState {
	LOGO,
	HOME,
	HERO_SELECT,
	LEVEL,
	RESULT
}

var _current_state: FlowState = FlowState.LOGO


func _ready() -> void:
	call_deferred("_boot_flow")


func _boot_flow() -> void:
	enter_logo_stage()


func enter_logo_stage() -> void:
	_set_state(FlowState.LOGO)
	# Logo 阶段预留：当前版本直接跳过。
	enter_home()


func enter_home() -> void:
	_set_state(FlowState.HOME)
	if not _is_current_home_scene():
		ResourceLocator.go_to_home_scene()


func start_game_flow() -> void:
	_set_state(FlowState.HERO_SELECT)
	if not _is_current_play_scene():
		ResourceLocator.go_to_play_scene()


func on_level_started() -> void:
	_set_state(FlowState.LEVEL)


func on_level_win() -> void:
	if _current_state == FlowState.RESULT:
		return
	_set_state(FlowState.RESULT)
	enter_home()


func on_level_fail() -> void:
	if _current_state == FlowState.RESULT:
		return
	_set_state(FlowState.RESULT)
	enter_home()


func get_current_state() -> FlowState:
	return _current_state


func _set_state(new_state: FlowState) -> void:
	if _current_state == new_state:
		return
	_current_state = new_state
	state_changed.emit(_current_state)


func _is_current_home_scene() -> bool:
	var current_scene: Node = get_tree().current_scene
	if not current_scene:
		return false
	if not ResourceLocator.manifest or not ResourceLocator.manifest.home_scene:
		return false
	return current_scene.scene_file_path == ResourceLocator.manifest.home_scene.resource_path


func _is_current_play_scene() -> bool:
	var current_scene: Node = get_tree().current_scene
	if not current_scene:
		return false
	if not ResourceLocator.manifest or not ResourceLocator.manifest.play_scene:
		return false
	return current_scene.scene_file_path == ResourceLocator.manifest.play_scene.resource_path
