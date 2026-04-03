## Level-session helpers for PlayScene.
##
## Keeps wave flow, result flow, and configured map application outside the
## scene composition root.
class_name PlaySceneLevelSession
extends RefCounted

static func begin_level(scene: PlayScene) -> void:
	scene.set_level_ended(false)
	var progression: LevelProgressionRuntime = LevelProgressionRuntime.new()
	scene.get_session_state().level_progression = progression
	var level_manager: Node = scene.get_level_manager()
	if level_manager:
		if level_manager.has_method("set_level_progression"):
			level_manager.set_level_progression(progression)
		bind_level_manager_signals(scene)
		var started: bool = level_manager.start_level()
		if not started:
			push_warning("[PlayScene] Failed to start level manager")
	else:
		push_warning("[PlayScene] Missing EnemyLevelManager node")
	if is_instance_valid(GameFlow):
		GameFlow.on_level_started()


static func handle_level_fail(scene: PlayScene, _character: Entity) -> void:
	scene.set_level_ended(true)
	var battle_hud: BattleHUD = scene.get_battle_hud()
	if battle_hud:
		battle_hud.show_result_text("Defeat")
	var tween: Tween = scene.fade_in_overlay()
	if tween:
		await tween.finished
	notify_level_result(scene, false)


static func handle_level_win(scene: PlayScene) -> void:
	if scene.is_level_ended():
		return
	scene.set_level_ended(true)
	var battle_hud: BattleHUD = scene.get_battle_hud()
	if battle_hud:
		battle_hud.show_result_text("Victory")
	var tween: Tween = scene.fade_in_overlay()
	if tween:
		await tween.finished
	notify_level_result(scene, true)


static func notify_level_result(_scene: PlayScene, is_win: bool) -> void:
	if not is_instance_valid(GameFlow):
		return
	if is_win:
		GameFlow.on_level_win()
	else:
		GameFlow.on_level_fail()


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
		old_map.queue_free()

	scene.add_child(new_map)
	scene.move_child(new_map, target_index)
