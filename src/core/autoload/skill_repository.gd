extends Node

const SKILL_DB_PATH: String = "res://resources/config/skill_db.json"

var _skill_rows: Dictionary = {}
var _bindings: Array = []


func _ready() -> void:
	reload()


func reload() -> void:
	_skill_rows.clear()
	_bindings.clear()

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


func has_skill(skill_id: StringName) -> bool:
	return _skill_rows.has(skill_id)


func get_skill_row(skill_id: StringName) -> Dictionary:
	var row_variant = _skill_rows.get(skill_id, null)
	if row_variant == null or typeof(row_variant) != TYPE_DICTIONARY:
		return {}
	return row_variant


func get_binding(owner_id: String, slot_name: String) -> Dictionary:
	for item in _bindings:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = item
		if String(row.get("owner_id", "")) == owner_id and String(row.get("slot_name", "")) == slot_name:
			return row
	return {}
