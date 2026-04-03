## Character stats repository.
##
## Loads hero scene mappings from `CharacterStats` resources and gameplay
## constants from `global_gameplay_config.tres`. Runtime callers should read
## these values through `GameData`.
extends Node

const CHARACTERS_STATS_DIR: String = "res://resources/stats/characters"
const GLOBAL_GAMEPLAY_CONFIG_PATH: String = "res://resources/stats/global_gameplay_config.tres"
const _GLOBAL_GAMEPLAY_SCRIPT: Script = preload("res://src/framework/stats/global_gameplay_config.gd")
const _FALLBACK_PICKUP_RANGE: float = 80.0
const _FALLBACK_MOVE_TARGET_TOLERANCE: float = 56.0

## key=lowercase profession_id, value=character_scene_path
var _hero_id_to_scene_path: Dictionary = {}
## Cache PackedScenes so hero selection does not reload them repeatedly.
var _hero_packed_scene_cache: Dictionary = {}
var _gameplay_pickup_range: float = _FALLBACK_PICKUP_RANGE
var _gameplay_move_target_tolerance: float = _FALLBACK_MOVE_TARGET_TOLERANCE


func _ready() -> void:
	reload()


## Gameplay and UI callers should read this via GameData.
func get_gameplay_pickup_range() -> float:
	return _gameplay_pickup_range


## Gameplay callers should read this via GameData.
func get_gameplay_move_target_tolerance() -> float:
	return _gameplay_move_target_tolerance


## Rebuild indexes from character stats and gameplay config resources.
func reload() -> void:
	_hero_id_to_scene_path.clear()
	_hero_packed_scene_cache.clear()
	_gameplay_pickup_range = _FALLBACK_PICKUP_RANGE
	_gameplay_move_target_tolerance = _FALLBACK_MOVE_TARGET_TOLERANCE

	if ResourceLoader.exists(GLOBAL_GAMEPLAY_CONFIG_PATH):
		var cfg_res: Resource = load(GLOBAL_GAMEPLAY_CONFIG_PATH) as Resource
		if cfg_res and cfg_res.get_script() == _GLOBAL_GAMEPLAY_SCRIPT:
			var pr: Variant = cfg_res.get("pickup_range")
			var mt: Variant = cfg_res.get("move_target_tolerance")
			if typeof(pr) in [TYPE_FLOAT, TYPE_INT]:
				_gameplay_pickup_range = float(pr)
			if typeof(mt) in [TYPE_FLOAT, TYPE_INT]:
				_gameplay_move_target_tolerance = float(mt)
		else:
			push_warning("[CharacterRepository] Invalid GlobalGameplayConfig: %s" % GLOBAL_GAMEPLAY_CONFIG_PATH)
	else:
		push_warning("[CharacterRepository] Missing gameplay config: %s" % GLOBAL_GAMEPLAY_CONFIG_PATH)

	_scan_characters_dir(CHARACTERS_STATS_DIR)


func _scan_characters_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_warning("[CharacterRepository] Directory not found: %s" % path)
		return
	dir.list_dir_begin()
	var entry_name := dir.get_next()
	while entry_name != "":
		if not entry_name.begins_with("."):
			var full: String = path.path_join(entry_name)
			if dir.current_is_dir():
				_scan_characters_dir(full)
			elif entry_name.ends_with(".tres"):
				_try_index_character_stats(full)
		entry_name = dir.get_next()
	dir.list_dir_end()


func _try_index_character_stats(res_path: String) -> void:
	var res: Resource = load(res_path)
	var ch: CharacterStats = res as CharacterStats
	if ch == null:
		return
	var pname: String = String(ch.profession_id).strip_edges()
	var scene_path: String = String(ch.character_scene_path).strip_edges()
	if pname.is_empty() or scene_path.is_empty():
		push_warning("[CharacterRepository] CharacterStats missing profession_id or character_scene_path: %s" % res_path)
		return
	var key: String = pname.to_lower()
	if not _hero_id_to_scene_path.has(key):
		_hero_id_to_scene_path[key] = scene_path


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

