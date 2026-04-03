## Character stats repository.
##
## Runtime authority is the explicit CharacterRuntimeCatalog plus the
## referenced CharacterStats resources and gameplay config.
extends Node

const CHARACTER_CATALOG_PATH: String = "res://resources/stats/characters/character_runtime_catalog.tres"
const GLOBAL_GAMEPLAY_CONFIG_PATH: String = "res://resources/stats/global_gameplay_config.tres"
const _CHARACTER_CATALOG_SCRIPT: Script = preload("res://src/framework/stats/character_runtime_catalog.gd")
const _CHARACTER_ENTRY_SCRIPT: Script = preload("res://src/framework/stats/character_runtime_entry.gd")
const _GLOBAL_GAMEPLAY_SCRIPT: Script = preload("res://src/framework/stats/global_gameplay_config.gd")
const _FALLBACK_PICKUP_RANGE: float = 80.0
const _FALLBACK_MOVE_TARGET_TOLERANCE: float = 56.0

var _hero_id_to_scene_path: Dictionary = {}
var _hero_packed_scene_cache: Dictionary = {}
var _gameplay_pickup_range: float = _FALLBACK_PICKUP_RANGE
var _gameplay_move_target_tolerance: float = _FALLBACK_MOVE_TARGET_TOLERANCE


func _ready() -> void:
	reload()


func get_gameplay_pickup_range() -> float:
	return _gameplay_pickup_range


func get_gameplay_move_target_tolerance() -> float:
	return _gameplay_move_target_tolerance


func reload() -> void:
	_hero_id_to_scene_path.clear()
	_hero_packed_scene_cache.clear()
	_gameplay_pickup_range = _FALLBACK_PICKUP_RANGE
	_gameplay_move_target_tolerance = _FALLBACK_MOVE_TARGET_TOLERANCE

	if not ResourceLoader.exists(CHARACTER_CATALOG_PATH):
		push_warning("[CharacterRepository] Missing CharacterRuntimeCatalog: %s" % CHARACTER_CATALOG_PATH)
		_load_global_gameplay_config(GLOBAL_GAMEPLAY_CONFIG_PATH)
		return

	var catalog: Resource = load(CHARACTER_CATALOG_PATH) as Resource
	if catalog == null or catalog.get_script() != _CHARACTER_CATALOG_SCRIPT:
		push_warning("[CharacterRepository] Invalid CharacterRuntimeCatalog: %s" % CHARACTER_CATALOG_PATH)
		_load_global_gameplay_config(GLOBAL_GAMEPLAY_CONFIG_PATH)
		return

	var gameplay_config_path: String = String(catalog.get("global_gameplay_config_path")).strip_edges()
	if gameplay_config_path.is_empty():
		gameplay_config_path = GLOBAL_GAMEPLAY_CONFIG_PATH
	_load_global_gameplay_config(gameplay_config_path)
	_load_hero_entries(catalog.get("hero_entries"))


func has_hero(hero_id: String) -> bool:
	return _hero_id_to_scene_path.has(hero_id.strip_edges().to_lower())


func get_hero_scene_path(hero_id: String) -> String:
	var key: String = hero_id.strip_edges().to_lower()
	var path_variant: Variant = _hero_id_to_scene_path.get(key, "")
	return String(path_variant)


func get_hero_packed_scene(hero_id: String) -> PackedScene:
	var key: String = hero_id.strip_edges().to_lower()
	if _hero_packed_scene_cache.has(key):
		return _hero_packed_scene_cache[key] as PackedScene

	var path: String = get_hero_scene_path(hero_id)
	if path.is_empty():
		return null
	if not ResourceLoader.exists(path):
		push_warning("[CharacterRepository] Scene path does not exist: %s (hero=%s)" % [path, hero_id])
		return null

	var res: Resource = load(path)
	var scene := res as PackedScene
	if scene == null:
		push_warning("[CharacterRepository] Expected PackedScene: %s" % path)
		return null

	_hero_packed_scene_cache[key] = scene
	return scene


func _load_global_gameplay_config(config_path: String) -> void:
	if config_path.is_empty() or not ResourceLoader.exists(config_path):
		push_warning("[CharacterRepository] Missing gameplay config: %s" % config_path)
		return

	var cfg_res: Resource = load(config_path) as Resource
	if cfg_res == null or cfg_res.get_script() != _GLOBAL_GAMEPLAY_SCRIPT:
		push_warning("[CharacterRepository] Invalid GlobalGameplayConfig: %s" % config_path)
		return

	var pickup_range: Variant = cfg_res.get("pickup_range")
	var move_target_tolerance: Variant = cfg_res.get("move_target_tolerance")
	if typeof(pickup_range) in [TYPE_FLOAT, TYPE_INT]:
		_gameplay_pickup_range = float(pickup_range)
	if typeof(move_target_tolerance) in [TYPE_FLOAT, TYPE_INT]:
		_gameplay_move_target_tolerance = float(move_target_tolerance)


func _load_hero_entries(raw_entries: Variant) -> void:
	if not (raw_entries is Array):
		return

	for entry in raw_entries as Array:
		if entry == null or not (entry is Resource):
			continue
		var er: Resource = entry as Resource
		if er.get_script() != _CHARACTER_ENTRY_SCRIPT:
			continue

		var declared_hero_id: String = String(er.get("hero_id")).strip_edges()
		var stats_path: String = String(er.get("stats_path")).strip_edges()
		if declared_hero_id.is_empty() or stats_path.is_empty():
			push_warning("[CharacterRepository] CharacterRuntimeEntry missing hero_id/stats_path")
			continue
		if not ResourceLoader.exists(stats_path):
			push_warning("[CharacterRepository] Missing CharacterStats resource: %s" % stats_path)
			continue

		var stats: CharacterStats = load(stats_path) as CharacterStats
		if stats == null:
			push_warning("[CharacterRepository] Expected CharacterStats: %s" % stats_path)
			continue

		var resolved_hero_id: String = String(stats.profession_id).strip_edges()
		var scene_path: String = String(stats.character_scene_path).strip_edges()
		if resolved_hero_id.is_empty() or scene_path.is_empty():
			push_warning("[CharacterRepository] CharacterStats missing profession_id or character_scene_path: %s" % stats_path)
			continue
		if declared_hero_id.to_lower() != resolved_hero_id.to_lower():
			push_warning(
				"[CharacterRepository] Hero catalog mismatch: catalog=%s stats=%s path=%s"
				% [declared_hero_id, resolved_hero_id, stats_path]
			)

		var key: String = resolved_hero_id.to_lower()
		if _hero_id_to_scene_path.has(key):
			push_warning("[CharacterRepository] Duplicate hero_id in catalog: %s" % resolved_hero_id)
			continue

		_hero_id_to_scene_path[key] = scene_path

