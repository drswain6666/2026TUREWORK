## Player-session helpers for PlayScene.
##
## Keeps hero selection, spawn, and wave reset flow out of the main scene.
class_name PlayScenePlayerSession
extends RefCounted

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const InventoryRuntimeScript = preload("res://src/core/runtime/inventory_runtime.gd")


static func show_hero_select(scene: PlayScene) -> void:
	var hero_select_ui: Control = scene.hero_select_scene.instantiate()
	scene.set_hero_select_ui(hero_select_ui)

	var hud_node: Node = scene.get_node_or_null("BattleHUD")
	if hud_node:
		hud_node.add_child(hero_select_ui)
	else:
		scene.add_child(hero_select_ui)

	if hero_select_ui.has_signal("hero_selected"):
		hero_select_ui.hero_selected.connect(scene.on_hero_selected)

	scene.get_tree().paused = true


static func handle_hero_selected(scene: PlayScene, hero_id: String) -> void:
	var hero_select_ui: Control = scene.get_hero_select_ui()
	if hero_select_ui:
		hero_select_ui.queue_free()
		scene.set_hero_select_ui(null)

	scene.get_tree().paused = false
	spawn_hero(scene, hero_id)


static func spawn_hero(scene: PlayScene, hero_id: String) -> void:
	var hero_scene_to_use: PackedScene = GameDataScript.resolve_hero_scene(
		hero_id,
		scene.get_default_hero_id()
	)
	if hero_scene_to_use == null:
		push_warning("[PlayScene] Failed to resolve hero scene: %s" % hero_id)
		return

	var current_character: Node = hero_scene_to_use.instantiate()
	scene.set_current_character(current_character)
	current_character.name = "character"

	if current_character is Node2D:
		current_character.global_position = scene.character_spawn_position

	scene.add_character_to_scene(current_character)
	InventoryRuntimeScript.set_owner_entity(current_character)

	if current_character is Node2D:
		scene.set_camera_follow_target(current_character as Node2D)

	scene.bind_character_died_signal(current_character)
	scene.begin_level()


static func reset_character_for_new_wave(scene: PlayScene) -> void:
	var current_character: Node = scene.get_current_character()
	if not current_character:
		return
	if current_character is Node2D:
		(current_character as Node2D).global_position = scene.character_spawn_position
	if current_character.has_method("revive"):
		current_character.revive()
