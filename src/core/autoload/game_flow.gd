## 游戏流程控制器 (Game Flow)
##
## 统一管理全局流程阶段：
## LOGO(预留) -> HOME -> HERO_SELECT -> LEVEL -> RESULT -> HOME
## [br]当前 LOGO 阶段仅保留结构并默认跳过。
extends Node

signal state_changed(new_state: FlowState)

const MANIFEST_PATH: String = "res://resources/system/game_manifest.tres"
const PLAY_SCENE_GROUP: StringName = &"play_scene_root"

enum FlowState {
	LOGO,
	HOME,
	HERO_SELECT,
	LEVEL,
	RESULT
}

var manifest: GameManifest
var _current_state: FlowState = FlowState.LOGO
var _play_scene: PlayScene = null


## 启动入口：延迟一帧执行，确保 Autoload/场景树就绪。
func _ready() -> void:
	_ensure_manifest_loaded()
	call_deferred("_boot_flow")


## 引导流程启动（当前先进入 Logo 阶段占位）。
func _boot_flow() -> void:
	enter_logo_stage()


## Logo 阶段（预留），目前直接切回主页。
func enter_logo_stage() -> void:
	_set_state(FlowState.LOGO)
	# Logo 阶段预留：当前版本直接跳过。
	enter_home()


## 进入主页状态并确保当前场景为 Home。
func enter_home() -> void:
	_set_state(FlowState.HOME)
	if not _is_current_home_scene():
		go_to_home_scene()


## 开始对局流程：切到选人状态并进入 Play 场景。
func start_game_flow() -> void:
	_set_state(FlowState.HERO_SELECT)
	if not _is_current_play_scene():
		go_to_play_scene()


## 关卡正式开始（供外部系统回调）。
func on_level_started() -> void:
	_set_state(FlowState.LEVEL)


## 关卡胜利：进入结果态后统一回到主页。
func on_level_win() -> void:
	if _current_state == FlowState.RESULT:
		return
	_set_state(FlowState.RESULT)
	enter_home()


## 关卡失败：进入结果态后统一回到主页。
func on_level_fail() -> void:
	if _current_state == FlowState.RESULT:
		return
	_set_state(FlowState.RESULT)
	enter_home()


## 获取当前全局流程状态。
func get_current_state() -> FlowState:
	return _current_state


## 内部状态切换：变更时发出 state_changed。
func _set_state(new_state: FlowState) -> void:
	if _current_state == new_state:
		return
	_current_state = new_state
	state_changed.emit(_current_state)


## 当前场景是否已是 Home（避免重复切场）。
func _is_current_home_scene() -> bool:
	var current_scene: Node = get_tree().current_scene
	if not current_scene:
		return false
	_ensure_manifest_loaded()
	if not manifest or not manifest.home_scene:
		return false
	return current_scene.scene_file_path == manifest.home_scene.resource_path


## 当前场景是否已是 Play（避免重复切场）。
func _is_current_play_scene() -> bool:
	var current_scene: Node = get_tree().current_scene
	if not current_scene:
		return false
	_ensure_manifest_loaded()
	if not manifest or not manifest.play_scene:
		return false
	return current_scene.scene_file_path == manifest.play_scene.resource_path


func get_play_scene() -> PlayScene:
	if _play_scene != null and is_instance_valid(_play_scene):
		return _play_scene
	_play_scene = _resolve_play_scene()
	return _play_scene


func go_to_play_scene() -> void:
	_ensure_manifest_loaded()
	if manifest and manifest.play_scene:
		_play_scene = null
		get_tree().change_scene_to_packed(manifest.play_scene)
	else:
		push_error("Manifest or PlayScene missed!")


func go_to_home_scene() -> void:
	_ensure_manifest_loaded()
	if manifest and manifest.home_scene:
		_play_scene = null
		get_tree().change_scene_to_packed(manifest.home_scene)
	else:
		push_error("Manifest or HomeScene missed!")


func _ensure_manifest_loaded() -> void:
	if manifest == null and FileAccess.file_exists(MANIFEST_PATH):
		manifest = load(MANIFEST_PATH) as GameManifest


func _resolve_play_scene() -> PlayScene:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var current: Node = tree.current_scene
	if current is PlayScene:
		return current as PlayScene
	var from_group: Node = tree.get_first_node_in_group(PLAY_SCENE_GROUP)
	if from_group is PlayScene:
		return from_group as PlayScene
	var legacy: Node = tree.get_root().get_node_or_null("PlayScene")
	if legacy is PlayScene:
		return legacy as PlayScene
	return null
