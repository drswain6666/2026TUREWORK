extends Node

const SKILL_DB_PATH: String = "res://resources/config/skill_db.json"

var _skill_rows: Dictionary = {}
var _bindings: Array = []
var _progression_constants: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	_skill_rows.clear()
	_bindings.clear()
	_progression_constants.clear()

	if not FileAccess.file_exists(SKILL_DB_PATH):
		push_warning("[SkillRepository] skill_db.json not found: %s" % SKILL_DB_PATH)
		return

	var json_text := FileAccess.get_file_as_string(SKILL_DB_PATH)
	var parsed = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("[SkillRepository] invalid root structure")
		return

	var root: Dictionary = parsed
	var skills_variant = root.get("skills", {})
	if typeof(skills_variant) == TYPE_DICTIONARY:
		var skills: Dictionary = skills_variant
		for raw_key in skills.keys():
			var row_variant = skills[raw_key]
			if typeof(row_variant) == TYPE_DICTIONARY:
				_skill_rows[StringName(String(raw_key))] = row_variant

	var bindings_variant = root.get("bindings", [])
	if typeof(bindings_variant) == TYPE_ARRAY:
		_bindings = bindings_variant
	var constants_variant = root.get("progression_constants", {})
	if typeof(constants_variant) == TYPE_DICTIONARY:
		_progression_constants = constants_variant


func has_skill(skill_id: StringName) -> bool:
	return _skill_rows.has(skill_id)


func get_skill_row(skill_id: StringName) -> Dictionary:
	var row_variant = _skill_rows.get(skill_id, null)
	if row_variant == null or typeof(row_variant) != TYPE_DICTIONARY:
		return {}
	return row_variant


func get_skill_type(skill_id: StringName) -> StringName:
	var row: Dictionary = get_skill_row(skill_id)
	var value: String = String(row.get("skill_type", "active_skill"))
	if value.is_empty():
		return &"active_skill"
	return StringName(value)


func is_passive_skill_type(skill_id: StringName) -> bool:
	var t: StringName = get_skill_type(skill_id)
	return t == &"passive_ability" or t == &"passive_skill"


func get_binding(owner_id: String, slot_name: String) -> Dictionary:
	for item in _bindings:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = item
		if String(row.get("owner_id", "")) == owner_id and String(row.get("slot_name", "")) == slot_name:
			return row
	return {}


func get_skill_initial_level(skill_id: StringName) -> int:
	var row: Dictionary = get_skill_row(skill_id)
	return maxi(1, int(row.get("initial_level", 1)))


func get_skill_max_level(skill_id: StringName) -> int:
	var row: Dictionary = get_skill_row(skill_id)
	var initial_level: int = get_skill_initial_level(skill_id)
	var max_level: int = int(row.get("max_level", initial_level))
	return maxi(initial_level, max_level)


func get_initial_skill_points() -> int:
	return maxi(0, int(_progression_constants.get("initial_skill_points", 0)))


func get_skill_points_per_level() -> int:
	return maxi(0, int(_progression_constants.get("skill_points_per_level", 0)))


func get_upgrade_cost_constant() -> int:
	return maxi(0, int(_progression_constants.get("upgrade_cost_constant", 1)))
