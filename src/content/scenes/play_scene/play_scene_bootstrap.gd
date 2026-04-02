## Bootstrap helpers for PlayScene.
##
## Keeps node resolution and startup wiring outside the composition root.
class_name PlaySceneBootstrap
extends RefCounted


static func initialize(scene: PlayScene) -> void:
	Engine.max_fps = 60
	if not PlaySceneContentRouter.ensure_runtime_catalogs_ready():
		push_error("[PlayScene] ItemRepository catalog is unavailable; inventory and drops may be inconsistent")

	var hud_node: Node = scene.get_node_or_null("BattleHUD")
	scene._battle_hud = hud_node as BattleHUD
	if scene._battle_hud:
		if scene._battle_hud.screen_transition:
			scene._screen_transition = scene._battle_hud.screen_transition
			scene._screen_transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
			scene._screen_transition.color.a = 1.0
			var enter_tween: Tween = scene.fade_out_overlay()
			if enter_tween:
				enter_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if not scene._battle_hud.next_wave_confirmed.is_connected(scene._on_next_wave_confirmed):
			scene._battle_hud.next_wave_confirmed.connect(scene._on_next_wave_confirmed)

	scene._level_manager = scene.get_node_or_null("EnemyLevelManager")
	scene._apply_configured_map_scene_if_needed()
	scene._entity_layer = scene.get_node_or_null("EntityLayer") as Node2D
	scene._world_items = PlaySceneWorldItems.new()
	scene._world_items.name = "WorldItems"
	scene.add_child(scene._world_items)
	scene._world_items.initialize(scene)
	scene.set_process(false)

	var existing_character: Node = scene.get_tree().get_first_node_in_group("character")
	if existing_character:
		scene._current_character = existing_character
		if scene._current_character.has_signal("died") and not scene._current_character.died.is_connected(scene.handle_game_over):
			scene._current_character.died.connect(scene.handle_game_over)
		scene._begin_level()
	elif scene.hero_select_scene:
		scene._show_hero_select()
	else:
		scene._spawn_hero(scene._default_hero_id_for_direct_start())
