## 游戏主场景 (Play Scene)
##
## 游戏的核心运行场景，负责管理游戏流程。
## [br]战斗 UI 由 BattleHUD 场景管理。
class_name PlayScene
extends Node

## 战斗 BGM：音效资源暂缓接入；补充后在此 preload 并恢复 _ready 内 play_bgm 调用。

## 英雄选择界面场景
@export var hero_select_scene: PackedScene

## 角色生成位置
@export var character_spawn_position: Vector2 = Vector2(0, 0)

# ========== 内部变量 ==========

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
	Engine.max_fps = 60
	if not ItemRepository.ensure_items_catalog_ready():
		push_error("[PlayScene] ItemRepository 无法访问物品配置目录，背包与掉落可能异常")
	# AudioController.play_bgm(preload("res://assets/audio/..."), 0.5, true)
	
	# 从 BattleHUD 获取转场遮罩
	var hud_node: Node = get_node_or_null("BattleHUD")
	_battle_hud = hud_node as BattleHUD
	if _battle_hud:
		if _battle_hud.screen_transition:
			_screen_transition = _battle_hud.screen_transition
			_screen_transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_screen_transition.color.a = 1.0
			var enter_tween := fade_out_overlay()
			if enter_tween:
				enter_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if not _battle_hud.next_wave_confirmed.is_connected(_on_next_wave_confirmed):
			_battle_hud.next_wave_confirmed.connect(_on_next_wave_confirmed)

	var level_manager_node: Node = get_node_or_null("EnemyLevelManager")
	_level_manager = level_manager_node
	_apply_configured_map_scene_if_needed()
	_entity_layer = get_node_or_null("EntityLayer") as Node2D
	_world_items = PlaySceneWorldItems.new()
	_world_items.name = "WorldItems"
	add_child(_world_items)
	_world_items.initialize(self)
	set_process(false)
	
	# 检查现有角色（通过 character 组查找，不依赖节点名称）
	var existing_character: Node = get_tree().get_first_node_in_group("character")
	
	if existing_character:
		_current_character = existing_character
		if _current_character.has_signal("died") and not _current_character.died.is_connected(handle_game_over):
			_current_character.died.connect(handle_game_over)
		_begin_level()
	elif hero_select_scene:
		_show_hero_select()
	else:
		_spawn_hero(_default_hero_id_for_direct_start())


func _default_hero_id_for_direct_start() -> String:
	return DEFAULT_HERO_ID


## 供 [PlaySceneWorldItems] 取实体层（勿在其它处滥用）。
func get_entity_layer_for_world_items() -> Node2D:
	return _entity_layer


## 供 [PlaySceneWorldItems] 取当前操控角色。
func get_current_character_for_world_items() -> Node:
	return _current_character


func _show_hero_select() -> void:
	_hero_select_ui = hero_select_scene.instantiate()
	
	# 添加到 BattleHUD 上层
	var hud_node: Node = get_node_or_null("BattleHUD")
	if hud_node:
		hud_node.add_child(_hero_select_ui)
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
	if is_instance_valid(CharacterRepository):
		hero_scene_to_use = CharacterRepository.get_hero_packed_scene(hero_id)
		if hero_scene_to_use == null and hero_id.strip_edges().to_lower() != DEFAULT_HERO_ID:
			hero_scene_to_use = CharacterRepository.get_hero_packed_scene(DEFAULT_HERO_ID)
	if hero_scene_to_use == null:
		push_warning("[PlayScene] 无法从 CharacterRepository 解析英雄场景: %s" % hero_id)
		return
	
	_current_character = hero_scene_to_use.instantiate()
	_current_character.name = "character"
	
	if _current_character is Node2D:
		_current_character.global_position = character_spawn_position
	
	var entity_parent: Node = _get_entity_parent()
	entity_parent.add_child(_current_character)
	
	var camera = get_node_or_null("Camera2D")
	if camera and "follow_target" in camera and _current_character is Node2D:
		camera.follow_target = _current_character
	
	if _current_character.has_signal("died"):
		if not _current_character.died.is_connected(handle_game_over):
			_current_character.died.connect(handle_game_over)
	_begin_level()


func handle_game_over(character: Entity) -> void:
	if _level_ended:
		return
	_handle_level_fail(character)


func _begin_level() -> void:
	_level_ended = false
	if _level_manager:
		_bind_level_manager_signals()
		var started: bool = _level_manager.start_level()
		if not started:
			push_warning("[PlayScene] 波次系统启动失败")
	else:
		push_warning("[PlayScene] 缺少 EnemyLevelManager 节点")
	if is_instance_valid(GameFlow):
		GameFlow.on_level_started()


func _handle_level_fail(_character: Entity) -> void:
	_level_ended = true
	if _battle_hud:
		_battle_hud.show_result_text("Defeat")
	var tween: Tween = fade_in_overlay()
	if tween:
		await tween.finished
	_notify_level_result(false)


func _handle_level_win() -> void:
	if _level_ended:
		return
	_level_ended = true
	if _battle_hud:
		_battle_hud.show_result_text("Victory")
	var tween: Tween = fade_in_overlay()
	if tween:
		await tween.finished
	_notify_level_result(true)


func _notify_level_result(is_win: bool) -> void:
	if is_instance_valid(GameFlow):
		if is_win:
			GameFlow.on_level_win()
		else:
			GameFlow.on_level_fail()
	else:
		ResourceLocator.go_to_home_scene()


func _bind_level_manager_signals() -> void:
	if not _level_manager:
		return
	if not _level_manager.wave_timer_updated.is_connected(_on_wave_timer_updated):
		_level_manager.wave_timer_updated.connect(_on_wave_timer_updated)
	if not _level_manager.next_wave_confirmation_requested.is_connected(_on_next_wave_confirmation_requested):
		_level_manager.next_wave_confirmation_requested.connect(_on_next_wave_confirmation_requested)
	if not _level_manager.all_waves_finished.is_connected(_on_all_waves_finished):
		_level_manager.all_waves_finished.connect(_on_all_waves_finished)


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


## 进入下一波前重置角色状态：
## [br]• 回到初始出生点
## [br]• 恢复到满状态（复活流程）
func _reset_character_for_new_wave() -> void:
	if not _current_character:
		return
	if _current_character is Node2D:
		(_current_character as Node2D).global_position = character_spawn_position
	if _current_character.has_method("revive"):
		_current_character.revive()


func _apply_configured_map_scene_if_needed() -> void:
	if not _level_manager:
		return
	if not ("level_config" in _level_manager):
		return
	var level_cfg: Resource = _level_manager.level_config
	if not level_cfg:
		return
	if not ("map_scene" in level_cfg):
		return
	var configured_map_scene: PackedScene = level_cfg.map_scene as PackedScene
	if not configured_map_scene:
		return

	var old_map: Node = get_node_or_null("Map")
	if old_map and old_map.scene_file_path == configured_map_scene.resource_path:
		return

	var new_map: Node = configured_map_scene.instantiate()
	if not new_map:
		push_warning("[PlayScene] 配置地图实例化失败")
		return
	new_map.name = "Map"
	if new_map is CanvasItem:
		(new_map as CanvasItem).z_index = -100

	var target_index: int = 0
	if old_map:
		target_index = old_map.get_index()
		remove_child(old_map)
		old_map.queue_free()

	add_child(new_map)
	move_child(new_map, target_index)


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
