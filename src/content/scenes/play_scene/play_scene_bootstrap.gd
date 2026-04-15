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
const VisionSystemScript = preload("res://src/content/scenes/play_scene/vision/vision_system.gd")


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
	var vision_system: Node = scene.get_node_or_null("VisionSystem")
	if vision_system == null:
		vision_system = VisionSystemScript.new()
		vision_system.name = "VisionSystem"
		scene.add_child(vision_system)
	scene.set_vision_system(vision_system)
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

	if battle_hud:
		var on_task_hint := Callable(battle_hud, "set_current_task_hint")
		var on_task_clear := Callable(battle_hud, "clear_current_task_hint")
		var on_task_guides := Callable(battle_hud, "set_task_guide_markers")
		if is_instance_valid(LevelEventBus):
			if not LevelEventBus.task_hint_updated.is_connected(on_task_hint):
				LevelEventBus.task_hint_updated.connect(on_task_hint)
			if not LevelEventBus.task_hint_cleared.is_connected(on_task_clear):
				LevelEventBus.task_hint_cleared.connect(on_task_clear)
			if not LevelEventBus.task_guide_markers_changed.is_connected(on_task_guides):
				LevelEventBus.task_guide_markers_changed.connect(on_task_guides)

	var reach_viz: Node = scene.get_node_or_null("ReachTaskZoneVisuals")
	if reach_viz and reach_viz.has_method("set_zone_states"):
		var on_reach_zones := Callable(reach_viz, "set_zone_states")
		if is_instance_valid(LevelEventBus):
			if not LevelEventBus.reach_zone_visuals_updated.is_connected(on_reach_zones):
				LevelEventBus.reach_zone_visuals_updated.connect(on_reach_zones)

	var existing_character: Node = scene.get_tree().get_first_node_in_group("character")
	if existing_character:
		scene.set_current_character(existing_character)
		scene.bind_character_died_signal(existing_character)
		scene.begin_level()
	elif scene.hero_select_scene:
		scene.show_hero_select()
	else:
		scene.spawn_hero(scene.default_hero_id_for_direct_start())
