## Level-session helpers for PlayScene.
##
## Keeps wave flow, result flow, and configured map application outside the
## scene composition root.
class_name PlaySceneLevelSession
extends RefCounted

static func begin_level(scene: PlayScene) -> void:
	scene.set_level_ended(false)
	if not is_instance_valid(LevelGateway):
		push_warning("[PlayScene] LevelGateway unavailable")
		return
	var session_result: Dictionary = LevelGateway.begin_level_session()
	var progression: LevelProgressionRuntime = session_result.get("progression", null) as LevelProgressionRuntime
	if progression == null:
		push_warning("[PlayScene] Failed to start level session via LevelGateway")
		return
	scene.get_session_state().level_progression = progression
	var level_manager: Node = scene.get_level_manager()
	if level_manager:
		var lc: Resource = level_manager.level_config if "level_config" in level_manager else null
		## 关卡 50001：测试用离散进度 1→2→3 与感染度分带；与 tables/levels 中 wave 区间一致
		if lc != null and str(lc.resource_path).ends_with("50001.tres"):
			if not LevelGateway.request_set_level_progress(1.0):
				push_warning("[PlayScene] Failed to set level progress through LevelGateway")
		bind_level_manager_signals(scene)
		var started: bool = false
		if lc is LevelConfig:
			started = LevelGateway.request_start_level_enemy_runtime(level_manager, lc as LevelConfig)
		if not started:
			push_warning("[PlayScene] Failed to start level manager")
		var chest_mgr: Node = scene.get_chest_level_manager()
		var entity_layer: Node2D = scene.get_entity_layer_for_world_items()
		if chest_mgr and entity_layer and chest_mgr.has_method("start_for_level") and lc != null:
			if lc is LevelConfig:
				if not LevelGateway.request_start_chest_runtime(chest_mgr, lc as LevelConfig, entity_layer):
					push_warning("[PlayScene] Failed to start chest runtime through LevelGateway")
		var task_mgr: Node = scene.get_task_manager()
		if task_mgr and task_mgr.has_method("start_for_level") and lc is LevelConfig:
			if not LevelGateway.request_start_task_runtime(
				task_mgr,
				lc as LevelConfig,
				level_manager,
				scene.get_current_character()
			):
				push_warning("[PlayScene] Failed to start task runtime through LevelGateway")
	else:
		push_warning("[PlayScene] Missing EnemyLevelManager node")
	if is_instance_valid(GameFlow):
		GameFlow.on_level_started()


static func handle_level_fail(scene: PlayScene, _character: Entity) -> void:
	if not is_instance_valid(LevelGateway):
		push_warning("[PlayScene] LevelGateway unavailable during level fail")
		return
	var task_mgr: Node = scene.get_task_manager()
	if task_mgr and task_mgr.has_method("stop"):
		if not LevelGateway.request_stop_task_runtime(task_mgr):
			push_warning("[PlayScene] Failed to stop task runtime through LevelGateway")
	var level_manager: Node = scene.get_level_manager()
	if level_manager and level_manager.has_method("stop_level"):
		if not LevelGateway.request_stop_level_enemy_runtime(level_manager):
			push_warning("[PlayScene] Failed to stop level runtime through LevelGateway")
	var ch: Node = scene.get_chest_level_manager()
	if ch and ch.has_method("stop"):
		if not LevelGateway.request_stop_chest_runtime(ch):
			push_warning("[PlayScene] Failed to stop chest runtime through LevelGateway")
	scene.cleanup_runtime_nodes_for_fail_transition(_character)
	scene.set_level_ended(true)
	var battle_hud: BattleHUD = scene.get_battle_hud()
	if battle_hud:
		battle_hud.show_result_text("Defeat")
	if battle_hud == null or not battle_hud.visible:
		notify_level_result(scene, false)
		return
	var tween: Tween = scene.fade_in_overlay()
	if tween:
		await tween.finished
	notify_level_result(scene, false)


static func handle_level_win(scene: PlayScene) -> void:
	if scene.is_level_ended():
		return
	if not is_instance_valid(LevelGateway):
		push_warning("[PlayScene] LevelGateway unavailable during level win")
		return
	var task_mgr: Node = scene.get_task_manager()
	if task_mgr and task_mgr.has_method("stop"):
		if not LevelGateway.request_stop_task_runtime(task_mgr):
			push_warning("[PlayScene] Failed to stop task runtime through LevelGateway")
	var level_manager: Node = scene.get_level_manager()
	if level_manager and level_manager.has_method("stop_level"):
		if not LevelGateway.request_stop_level_enemy_runtime(level_manager):
			push_warning("[PlayScene] Failed to stop level runtime through LevelGateway")
	var ch2: Node = scene.get_chest_level_manager()
	if ch2 and ch2.has_method("stop"):
		if not LevelGateway.request_stop_chest_runtime(ch2):
			push_warning("[PlayScene] Failed to stop chest runtime through LevelGateway")
	scene.set_level_ended(true)
	var battle_hud: BattleHUD = scene.get_battle_hud()
	if battle_hud:
		battle_hud.show_result_text("Victory")
	var tween: Tween = scene.fade_in_overlay()
	if tween:
		await tween.finished
	notify_level_result(scene, true)


static func notify_level_result(_scene: PlayScene, is_win: bool) -> void:
	if is_instance_valid(FloatText) and FloatText.has_method("clear_all"):
		FloatText.clear_all()
	if not is_instance_valid(GameFlow):
		return
	if is_win:
		GameFlow.on_level_win()
	else:
		GameFlow.on_level_fail()


## [PlayScene]（[Node] 根）下与 [Map] 同级的 [MapBounds] 空气墙：换图只替换 [Map] 时若不更新此处，旧碰撞仍会挡角色。
## 按 [LevelConfig] 的 x_min/x_max/y_min/y_max 重建四向围边（与刷怪边界一致）。
## 地图根节点可设元数据 [code]suppress_play_scene_map_bounds = true[/code]：关闭此外圈（仅用地图内瓦片/自建碰撞），避免与关卡表大矩形叠加成「看不见的外墙」。
const _MAP_BOUNDS_WALL_THICKNESS: float = 36.0
const META_SUPPRESS_PLAY_SCENE_MAP_BOUNDS: StringName = &"suppress_play_scene_map_bounds"


static func _apply_play_scene_map_bounds(scene: Node, level_cfg: LevelConfig, map_root_node: Node) -> void:
	var bounds_root: Node = scene.get_node_or_null("MapBounds")
	if bounds_root == null or level_cfg == null:
		return
	var suppress: bool = false
	if map_root_node != null and map_root_node.has_meta(META_SUPPRESS_PLAY_SCENE_MAP_BOUNDS):
		suppress = bool(map_root_node.get_meta(META_SUPPRESS_PLAY_SCENE_MAP_BOUNDS, false))
	var body_2d: CollisionObject2D = bounds_root as CollisionObject2D
	if suppress:
		if body_2d != null:
			body_2d.collision_layer = 0
			body_2d.collision_mask = 0
		return
	var rect: Rect2 = level_cfg.get_playable_area_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	if body_2d != null:
		body_2d.collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_WORLD)
		body_2d.collision_mask = 0
	if bounds_root is Node2D:
		(bounds_root as Node2D).scale = Vector2.ONE
	var thickness: float = _MAP_BOUNDS_WALL_THICKNESS
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var w: float = rect.size.x
	var h: float = rect.size.y
	var cx: float = x0 + w * 0.5
	var cy: float = y0 + h * 0.5
	var wall_specs: Dictionary = {
		&"up":
		{"pos": Vector2(cx, y0 - thickness * 0.5), "size": Vector2(w + 2.0 * thickness, thickness)},
		&"down":
		{
			"pos": Vector2(cx, y0 + h + thickness * 0.5),
			"size": Vector2(w + 2.0 * thickness, thickness),
		},
		&"left":
		{"pos": Vector2(x0 - thickness * 0.5, cy), "size": Vector2(thickness, h + 2.0 * thickness)},
		&"right":
		{"pos": Vector2(x0 + w + thickness * 0.5, cy), "size": Vector2(thickness, h + 2.0 * thickness)},
	}
	for child: Node in bounds_root.get_children():
		if not (child is CollisionShape2D):
			continue
		var nm: StringName = child.name
		if not wall_specs.has(nm):
			continue
		var spec: Dictionary = wall_specs[nm]
		var cs: CollisionShape2D = child as CollisionShape2D
		cs.disabled = false
		cs.position = spec["pos"] as Vector2
		cs.rotation = 0.0
		cs.scale = Vector2.ONE
		# Do not reuse the scene-authored SubResource rectangle among multiple walls.
		# Each wall must own an independent shape instance, otherwise later size writes
		# will overwrite earlier walls and create a stray "middle" wall.
		var rs: RectangleShape2D = RectangleShape2D.new()
		cs.shape = rs
		rs.size = spec["size"] as Vector2


static func bind_level_manager_signals(scene: PlayScene) -> void:
	var level_manager: Node = scene.get_level_manager()
	if not level_manager:
		return
	if not level_manager.wave_timer_updated.is_connected(scene.on_wave_timer_updated):
		level_manager.wave_timer_updated.connect(scene.on_wave_timer_updated)
	if not level_manager.next_wave_confirmation_requested.is_connected(scene.on_next_wave_confirmation_requested):
		level_manager.next_wave_confirmation_requested.connect(scene.on_next_wave_confirmation_requested)
	if not level_manager.all_waves_finished.is_connected(scene.on_all_waves_finished):
		level_manager.all_waves_finished.connect(scene.on_all_waves_finished)


static func apply_configured_map_scene_if_needed(scene: PlayScene) -> void:
	var level_manager: Node = scene.get_level_manager()
	if not level_manager:
		return
	if not ("level_config" in level_manager):
		return
	var level_cfg: Resource = level_manager.level_config
	if not level_cfg:
		return
	if not ("map_scene" in level_cfg):
		return
	var configured_map_scene: PackedScene = level_cfg.map_scene as PackedScene
	if not configured_map_scene:
		return

	var old_map: Node = scene.get_node_or_null("Map")
	if old_map and old_map.scene_file_path == configured_map_scene.resource_path:
		if level_cfg is LevelConfig:
			_apply_play_scene_map_bounds(scene, level_cfg as LevelConfig, old_map)
		return

	var new_map: Node = configured_map_scene.instantiate()
	if not new_map:
		push_warning("[PlayScene] Failed to instantiate configured map scene")
		return
	new_map.name = "Map"
	if new_map is CanvasItem:
		(new_map as CanvasItem).z_index = -100

	var target_index: int = 0
	if old_map:
		target_index = old_map.get_index()
		scene.remove_child(old_map)
		old_map.free()

	scene.add_child(new_map)
	scene.move_child(new_map, target_index)
	if level_cfg is LevelConfig:
		_apply_play_scene_map_bounds(scene, level_cfg as LevelConfig, new_map)
