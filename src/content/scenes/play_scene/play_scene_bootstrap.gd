## Bootstrap helpers for PlayScene.
##
## Keeps node resolution and startup wiring outside the composition root.
class_name PlaySceneBootstrap
extends RefCounted

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")
const PlayerInventoryRuntimeScript = preload("res://src/core/runtime/player_inventory_runtime.gd")
const ChestLevelManagerScript = preload("res://src/content/scenes/play_scene/levels/chest_level_manager.gd")
const EnemyDropHandlerScript = preload("res://src/content/scenes/play_scene/levels/enemy_drop_handler.gd")


static func initialize(scene: PlayScene) -> void:
	Engine.max_fps = 120
	if not GameDataScript.ensure_items_catalog_ready():
		push_error("[PlayScene] ItemRepository catalog is unavailable; inventory and drops may be inconsistent")

	var hud_node: Node = scene.get_node_or_null("BattleHUD")
	var battle_hud: BattleHUD = hud_node as BattleHUD
	scene.set_battle_hud(battle_hud)
	if battle_hud:
		if battle_hud.screen_transition:
			var screen_transition: ColorRect = battle_hud.screen_transition
			scene.set_screen_transition(screen_transition)
			screen_transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
			screen_transition.color.a = 1.0
			var enter_tween: Tween = scene.fade_out_overlay()
			if enter_tween:
				enter_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if not battle_hud.next_wave_confirmed.is_connected(scene.on_next_wave_confirmed):
			battle_hud.next_wave_confirmed.connect(scene.on_next_wave_confirmed)

	scene.set_level_manager(scene.get_node_or_null("EnemyLevelManager"))
	scene.set_task_manager(scene.get_node_or_null("LevelTaskManager"))
	scene.apply_configured_map_scene_if_needed()
	scene.set_entity_layer(scene.get_node_or_null("EntityLayer") as Node2D)
	var inventory_runtime: Node = PlayerInventoryRuntimeScript.new()
	inventory_runtime.name = "PlayerInventoryRuntime"
	scene.add_child(inventory_runtime)
	InventoryRuntimeScript.bind_runtime(inventory_runtime)
	var world_items: PlaySceneWorldItems = PlaySceneWorldItems.new()
	scene.set_world_items(world_items)
	world_items.name = "WorldItems"
	scene.add_child(world_items)
	world_items.initialize(scene)
	scene.set_process(false)

	var chest_mgr: Node = ChestLevelManagerScript.new() as Node
	chest_mgr.name = "ChestLevelManager"
	scene.add_child(chest_mgr)
	scene.set_chest_level_manager(chest_mgr)

	var drop_handler: Node = EnemyDropHandlerScript.new() as Node
	drop_handler.name = "EnemyDropHandler"
	scene.add_child(drop_handler)
	if drop_handler.has_method("bind"):
		drop_handler.call("bind", scene, scene.get_level_manager())

	var task_manager: Node = scene.get_task_manager()
	if battle_hud and task_manager:
		var on_task_hint := Callable(battle_hud, "set_current_task_hint")
		var on_task_clear := Callable(battle_hud, "clear_current_task_hint")
		var on_task_guides := Callable(battle_hud, "set_task_guide_markers")
		if task_manager.has_signal("task_hint_updated") and not task_manager.is_connected("task_hint_updated", on_task_hint):
			task_manager.connect("task_hint_updated", on_task_hint)
		if task_manager.has_signal("task_hint_cleared") and not task_manager.is_connected("task_hint_cleared", on_task_clear):
			task_manager.connect("task_hint_cleared", on_task_clear)
		if task_manager.has_signal("task_guide_markers_changed") and not task_manager.is_connected("task_guide_markers_changed", on_task_guides):
			task_manager.connect("task_guide_markers_changed", on_task_guides)

	var reach_viz: Node = scene.get_node_or_null("ReachTaskZoneVisuals")
	if reach_viz and task_manager.has_signal("reach_zone_visuals_updated") and reach_viz.has_method("set_zone_states"):
		var on_reach_zones := Callable(reach_viz, "set_zone_states")
		if not task_manager.is_connected("reach_zone_visuals_updated", on_reach_zones):
			task_manager.connect("reach_zone_visuals_updated", on_reach_zones)

	var existing_character: Node = scene.get_tree().get_first_node_in_group("character")
	if existing_character:
		InventoryRuntimeScript.set_owner_entity(existing_character)
		scene.set_current_character(existing_character)
		scene.bind_character_died_signal(existing_character)
		scene.begin_level()
	elif scene.hero_select_scene:
		scene.show_hero_select()
	else:
		scene.spawn_hero(scene.default_hero_id_for_direct_start())
