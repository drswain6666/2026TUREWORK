## Enemy read-model repository.
##
## Runtime authority is the explicit in-memory catalog built from enemy stats
## resources. Gameplay systems should query this repository instead of scanning
## directories at call sites.
extends Node

const ENEMY_STATS_DIR: String = "res://resources/stats/enemies"

var _scene_map: Dictionary = {}
var _stats_map: Dictionary = {}
var _is_ready: bool = false


func _ready() -> void:
	reload()


func ensure_ready() -> bool:
	if _is_ready:
		return true
	reload()
	return _is_ready


func reload() -> void:
	_scene_map.clear()
	_stats_map.clear()
	_is_ready = false

	var dir := DirAccess.open(ENEMY_STATS_DIR)
	if dir == null:
		push_warning("[EnemyRepository] enemy stats dir missing: %s" % ENEMY_STATS_DIR)
		return

	dir.list_dir_begin()
	var entry_name: String = dir.get_next()
	while entry_name != "":
		if entry_name.begins_with(".") or dir.current_is_dir() or not entry_name.ends_with(".tres"):
			entry_name = dir.get_next()
			continue
		_load_enemy_stats_file("%s/%s" % [ENEMY_STATS_DIR, entry_name])
		entry_name = dir.get_next()
	dir.list_dir_end()
	_is_ready = not _scene_map.is_empty()


func has_enemy(monster_id: int) -> bool:
	return _scene_map.has(monster_id)


func get_enemy_scene(monster_id: int, monster_level: int = 1) -> PackedScene:
	var level_map: Dictionary = _scene_map.get(monster_id, {})
	if level_map.is_empty():
		return null
	var resolved_level: int = resolve_available_level(monster_id, monster_level)
	if resolved_level <= 0:
		return null
	return level_map.get(resolved_level, null) as PackedScene


func get_enemy_stats(monster_id: int, monster_level: int = 1) -> EnemyStats:
	var level_map: Dictionary = _stats_map.get(monster_id, {})
	if level_map.is_empty():
		return null
	var resolved_level: int = resolve_available_level(monster_id, monster_level)
	if resolved_level <= 0:
		return null
	return level_map.get(resolved_level, null) as EnemyStats


func resolve_available_level(monster_id: int, requested_level: int = 1) -> int:
	var level_map: Dictionary = _scene_map.get(monster_id, {})
	if level_map.is_empty():
		return 0
	var target: int = maxi(1, requested_level)
	if level_map.has(target):
		return target
	if level_map.has(1):
		return 1
	var best: int = 0
	for lv_var in level_map.keys():
		var lv: int = int(lv_var)
		if lv <= 0:
			continue
		if best == 0:
			best = lv
			continue
		if abs(lv - target) < abs(best - target):
			best = lv
	return best


func get_drop_package_ids(monster_id: int) -> PackedInt32Array:
	if not is_instance_valid(ItemRepository):
		return PackedInt32Array()
	return ItemRepository.get_drop_package_ids_for_monster(monster_id)


func _load_enemy_stats_file(path: String) -> void:
	var resource: Resource = load(path)
	var stats := resource as EnemyStats
	if stats == null:
		return
	if stats.monster_id <= 0:
		return
	if stats.enemy_scene_path.is_empty():
		return
	var enemy_scene := load(stats.enemy_scene_path) as PackedScene
	if enemy_scene == null:
		return
	var monster_level: int = maxi(1, int(stats.monster_level))
	var scene_level_map: Dictionary = _scene_map.get(stats.monster_id, {})
	if not scene_level_map.has(monster_level):
		scene_level_map[monster_level] = enemy_scene
		_scene_map[stats.monster_id] = scene_level_map
	var stats_level_map: Dictionary = _stats_map.get(stats.monster_id, {})
	if not stats_level_map.has(monster_level):
		stats_level_map[monster_level] = stats
		_stats_map[stats.monster_id] = stats_level_map
