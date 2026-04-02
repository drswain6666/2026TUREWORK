## Level-session helpers for PlayScene.
##
## Keeps wave flow, result flow, and configured map application outside the
## scene composition root.
class_name PlaySceneLevelSession
extends RefCounted

const PlaySceneFlowRouterScript = preload("res://src/content/scenes/play_scene/play_scene_flow_router.gd")


static func begin_level(scene: PlayScene) -> void:
	scene._level_ended = false
	if scene._level_manager:
		bind_level_manager_signals(scene)
		var started: bool = scene._level_manager.start_level()
		if not started:
			push_warning("[PlayScene] Failed to start level manager")
	else:
		push_warning("[PlayScene] Missing EnemyLevelManager node")
	PlaySceneFlowRouterScript.notify_level_started()


static func handle_level_fail(scene: PlayScene, _character: Entity) -> void:
	scene._level_ended = true
	if scene._battle_hud:
		scene._battle_hud.show_result_text("Defeat")
	var tween: Tween = scene.fade_in_overlay()
	if tween:
		await tween.finished
	notify_level_result(scene, false)


static func handle_level_win(scene: PlayScene) -> void:
	if scene._level_ended:
		return
	scene._level_ended = true
	if scene._battle_hud:
		scene._battle_hud.show_result_text("Victory")
	var tween: Tween = scene.fade_in_overlay()
	if tween:
		await tween.finished
	notify_level_result(scene, true)


static func notify_level_result(_scene: PlayScene, is_win: bool) -> void:
	PlaySceneFlowRouterScript.notify_level_result(is_win)


static func bind_level_manager_signals(scene: PlayScene) -> void:
	if not scene._level_manager:
		return
	if not scene._level_manager.wave_timer_updated.is_connected(scene._on_wave_timer_updated):
		scene._level_manager.wave_timer_updated.connect(scene._on_wave_timer_updated)
	if not scene._level_manager.next_wave_confirmation_requested.is_connected(scene._on_next_wave_confirmation_requested):
		scene._level_manager.next_wave_confirmation_requested.connect(scene._on_next_wave_confirmation_requested)
	if not scene._level_manager.all_waves_finished.is_connected(scene._on_all_waves_finished):
		scene._level_manager.all_waves_finished.connect(scene._on_all_waves_finished)


static func apply_configured_map_scene_if_needed(scene: PlayScene) -> void:
	if not scene._level_manager:
		return
	if not ("level_config" in scene._level_manager):
		return
	var level_cfg: Resource = scene._level_manager.level_config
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
