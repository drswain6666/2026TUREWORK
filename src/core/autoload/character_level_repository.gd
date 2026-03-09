extends Node

const CHAR_DB_PATH: String = "res://resources/config/characters_db.json"

var _level_constants_by_id: Dictionary = {}
var _level_constants_by_name: Dictionary = {}
var _required_exp_by_id: Dictionary = {}
var _required_exp_by_name: Dictionary = {}
var _base_stats_by_id: Dictionary = {}
var _base_stats_by_name: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	_level_constants_by_id.clear()
	_level_constants_by_name.clear()
	_required_exp_by_id.clear()
	_required_exp_by_name.clear()
	_base_stats_by_id.clear()
	_base_stats_by_name.clear()

	if not FileAccess.file_exists(CHAR_DB_PATH):
		push_warning("[CharacterLevelRepository] missing: %s" % CHAR_DB_PATH)
		return

	var text := FileAccess.get_file_as_string(CHAR_DB_PATH)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("[CharacterLevelRepository] invalid characters_db.json")
		return
	var root: Dictionary = parsed

	var level_constants = root.get("level_constants", {})
	if typeof(level_constants) == TYPE_DICTIONARY:
		for key in level_constants.keys():
			var row = level_constants[key]
			if typeof(row) != TYPE_DICTIONARY:
				continue
			_level_constants_by_id[str(key)] = row
			var profession_name: String = str(row.get("profession_name", "")).strip_edges()
			if profession_name != "":
				_level_constants_by_name[profession_name] = row

	var level_exp_rows = root.get("level_exp_relations", [])
	if typeof(level_exp_rows) == TYPE_ARRAY:
		for row_variant in level_exp_rows:
			if typeof(row_variant) != TYPE_DICTIONARY:
				continue
			var row: Dictionary = row_variant
			var level: int = int(row.get("level", 0))
			if level <= 0:
				continue
			var required_exp: int = maxi(0, int(row.get("required_exp", 0)))
			var id_key: String = str(row.get("profession_id", ""))
			if id_key != "":
				if not _required_exp_by_id.has(id_key):
					_required_exp_by_id[id_key] = {}
				_required_exp_by_id[id_key][level] = required_exp
			var name_key: String = str(row.get("profession_name", "")).strip_edges()
			if name_key != "":
				if not _required_exp_by_name.has(name_key):
					_required_exp_by_name[name_key] = {}
				_required_exp_by_name[name_key][level] = required_exp

	var prof_by_level = root.get("professions_by_level", {})
	if typeof(prof_by_level) == TYPE_DICTIONARY:
		for key in prof_by_level.keys():
			var row_variant = prof_by_level[key]
			if typeof(row_variant) != TYPE_DICTIONARY:
				continue
			var row: Dictionary = row_variant
			var level: int = int(row.get("level", 0))
			if level <= 0:
				continue
			var id_key: String = str(row.get("profession_id", ""))
			if id_key != "":
				if not _base_stats_by_id.has(id_key):
					_base_stats_by_id[id_key] = {}
				_base_stats_by_id[id_key][level] = row
			var name_key: String = str(row.get("profession_name", "")).strip_edges()
			if name_key != "":
				if not _base_stats_by_name.has(name_key):
					_base_stats_by_name[name_key] = {}
				_base_stats_by_name[name_key][level] = row


func get_initial_level(profession_key: StringName) -> int:
	var row = _get_level_const_row(profession_key)
	if row.is_empty():
		return 1
	return maxi(1, int(row.get("initial_level", 1)))


func get_max_level(profession_key: StringName) -> int:
	var row = _get_level_const_row(profession_key)
	if row.is_empty():
		return 1
	return maxi(get_initial_level(profession_key), int(row.get("max_level", 1)))


func get_required_exp(profession_key: StringName, level: int) -> int:
	if level <= 0:
		return 0
	var key_text: String = str(profession_key)
	var id_map = _required_exp_by_id.get(key_text, {})
	if typeof(id_map) == TYPE_DICTIONARY and id_map.has(level):
		return maxi(0, int(id_map[level]))
	var name_map = _required_exp_by_name.get(key_text, {})
	if typeof(name_map) == TYPE_DICTIONARY and name_map.has(level):
		return maxi(0, int(name_map[level]))
	return 0


func get_base_stats_row(profession_key: StringName, level: int) -> Dictionary:
	var key_text: String = str(profession_key)
	var row = _pick_best_level_row(_base_stats_by_id.get(key_text, {}), level)
	if not row.is_empty():
		return row
	return _pick_best_level_row(_base_stats_by_name.get(key_text, {}), level)


func _get_level_const_row(profession_key: StringName) -> Dictionary:
	var key_text: String = str(profession_key)
	var by_id = _level_constants_by_id.get(key_text, {})
	if typeof(by_id) == TYPE_DICTIONARY and not by_id.is_empty():
		return by_id
	var by_name = _level_constants_by_name.get(key_text, {})
	if typeof(by_name) == TYPE_DICTIONARY:
		return by_name
	return {}


func _pick_best_level_row(level_map_variant, level: int) -> Dictionary:
	if typeof(level_map_variant) != TYPE_DICTIONARY:
		return {}
	var level_map: Dictionary = level_map_variant
	if level_map.has(level):
		return level_map[level]
	var best_level: int = -1
	for lv_variant in level_map.keys():
		var lv: int = int(lv_variant)
		if lv <= level and lv > best_level:
			best_level = lv
	if best_level > 0 and level_map.has(best_level):
		return level_map[best_level]
	return {}
