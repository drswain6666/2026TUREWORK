## 游戏主场景 (Play Scene)
##
## 游戏的核心运行场景，负责管理游戏流程。
## [br]战斗 UI 由 BattleHUD 场景管理。
class_name PlayScene
extends Node

## 英雄选择界面场景
@export var hero_select_scene: PackedScene

@export_group("英雄场景配置")
@export var garen_scene: PackedScene
@export var vayne_scene: PackedScene

## 角色生成位置
@export var character_spawn_position: Vector2 = Vector2(0, 0)

# ========== 内部变量 ==========

var _current_character: Node = null
var _hero_select_ui: Control = null
var _screen_transition: ColorRect = null


func _ready() -> void:
	Engine.max_fps = 60
	
	# 从 BattleHUD 获取转场遮罩
	var battle_hud = get_node_or_null("BattleHUD")
	if battle_hud and battle_hud.screen_transition:
		_screen_transition = battle_hud.screen_transition
		_screen_transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	# 检查现有角色（通过 character 组查找，不依赖节点名称）
	var existing_character = get_tree().get_first_node_in_group("character")
	
	if existing_character:
		_current_character = existing_character
		_current_character.died.connect(handle_game_over)
	elif hero_select_scene:
		_show_hero_select()
	else:
		_spawn_hero("garen")


func _show_hero_select() -> void:
	_hero_select_ui = hero_select_scene.instantiate()
	
	# 添加到 BattleHUD 上层
	var battle_hud = get_node_or_null("BattleHUD")
	if battle_hud:
		battle_hud.add_child(_hero_select_ui)
	else:
		add_child(_hero_select_ui)
	
	if _hero_select_ui.has_signal("hero_selected"):
		_hero_select_ui.hero_selected.connect(_on_hero_selected)
	
	get_tree().paused = true


func _on_hero_selected(hero_id: String) -> void:
	if _hero_select_ui:
		_hero_select_ui.queue_free()
		_hero_select_ui = null
	
	get_tree().paused = false
	_spawn_hero(hero_id)


func _spawn_hero(hero_id: String) -> void:
	var hero_scene_to_use: PackedScene = null
	
	match hero_id:
		"garen":
			hero_scene_to_use = garen_scene
		"vayne":
			hero_scene_to_use = vayne_scene
		_:
			hero_scene_to_use = garen_scene
	
	if not hero_scene_to_use:
		push_warning("[PlayScene] 未配置英雄场景: %s" % hero_id)
		return
	
	_current_character = hero_scene_to_use.instantiate()
	_current_character.name = "character"
	
	if _current_character is Node2D:
		_current_character.global_position = character_spawn_position
	
	add_child(_current_character)
	
	var camera = get_node_or_null("Camera2D")
	if camera and "follow_target" in camera and _current_character is Node2D:
		camera.follow_target = _current_character
	
	if _current_character.has_signal("died"):
		_current_character.died.connect(handle_game_over)


func handle_game_over(character: Entity) -> void:
	var tween = fade_in_overlay()
	if tween:
		await tween.finished
	character.position = character.spawn_location if "spawn_location" in character else Vector2.ZERO

	tween = fade_out_overlay()
	if tween:
		await tween.finished
	character.revive()


func fade_out_overlay() -> Tween:
	if not _screen_transition:
		return null
	var tween = create_tween()
	tween.tween_property(_screen_transition, "color:a", 0.0, 1.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	return tween


func fade_in_overlay() -> Tween:
	if not _screen_transition:
		return null
	var tween = create_tween()
	tween.tween_property(_screen_transition, "color:a", 1.0, 1.0).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN)
	return tween
