## Player-session helpers for PlayScene.
##
## Keeps hero selection, spawn, and wave reset flow out of the main scene.
class_name PlayScenePlayerSession
extends RefCounted


static func show_hero_select(scene: PlayScene) -> void:
	scene._hero_select_ui = scene.hero_select_scene.instantiate()

	var hud_node: Node = scene.get_node_or_null("BattleHUD")
	if hud_node:
		hud_node.add_child(scene._hero_select_ui)
	else:
		scene.add_child(scene._hero_select_ui)

	if scene._hero_select_ui.has_signal("hero_selected"):
		scene._hero_select_ui.hero_selected.connect(scene._on_hero_selected)

	scene.get_tree().paused = true


static func handle_hero_selected(scene: PlayScene, hero_id: String) -> void:
	if scene._hero_select_ui:
		scene._hero_select_ui.queue_free()
		scene._hero_select_ui = null

	scene.get_tree().paused = false
	spawn_hero(scene, hero_id)


static func spawn_hero(scene: PlayScene, hero_id: String) -> void:
	var hero_scene_to_use: PackedScene = null
	if is_instance_valid(CharacterRepository):
		hero_scene_to_use = CharacterRepository.get_hero_packed_scene(hero_id)
		if hero_scene_to_use == null and hero_id.strip_edges().to_lower() != scene.DEFAULT_HERO_ID:
			hero_scene_to_use = CharacterRepository.get_hero_packed_scene(scene.DEFAULT_HERO_ID)
	if hero_scene_to_use == null:
		push_warning("[PlayScene] Failed to resolve hero scene: %s" % hero_id)
		return

	scene._current_character = hero_scene_to_use.instantiate()
	scene._current_character.name = "character"

	if scene._current_character is Node2D:
		scene._current_character.global_position = scene.character_spawn_position

	var entity_parent: Node = scene._get_entity_parent()
	entity_parent.add_child(scene._current_character)

	var camera: Node = scene.get_node_or_null("Camera2D")
	if camera and "follow_target" in camera and scene._current_character is Node2D:
		camera.follow_target = scene._current_character

	if scene._current_character.has_signal("died"):
		if not scene._current_character.died.is_connected(scene.handle_game_over):
			scene._current_character.died.connect(scene.handle_game_over)
	scene._begin_level()


static func reset_character_for_new_wave(scene: PlayScene) -> void:
	if not scene._current_character:
		return
	if scene._current_character is Node2D:
		(scene._current_character as Node2D).global_position = scene.character_spawn_position
	if scene._current_character.has_method("revive"):
		scene._current_character.revive()
