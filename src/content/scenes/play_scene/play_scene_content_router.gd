## Content-routing helpers for PlayScene.
##
## Keeps scene/session helpers from depending on repository autoloads directly.
class_name PlaySceneContentRouter
extends RefCounted

const CharacterCatalogScript = preload("res://src/core/character_catalog.gd")
const ItemCatalogScript = preload("res://src/core/item_catalog.gd")


static func ensure_runtime_catalogs_ready() -> bool:
	return ItemCatalogScript.ensure_items_catalog_ready()


static func resolve_hero_scene(hero_id: String, default_hero_id: String) -> PackedScene:
	var requested_hero_id: String = hero_id.strip_edges()
	var fallback_hero_id: String = default_hero_id.strip_edges()
	var hero_scene: PackedScene = CharacterCatalogScript.get_hero_packed_scene(requested_hero_id)
	if hero_scene == null and requested_hero_id.to_lower() != fallback_hero_id.to_lower():
		hero_scene = CharacterCatalogScript.get_hero_packed_scene(fallback_hero_id)
	return hero_scene
