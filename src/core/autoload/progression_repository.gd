extends Node

const PROFILE_DIR: String = "res://resources/progression/profiles"

var _profiles: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	_profiles.clear()
	var dir := DirAccess.open(PROFILE_DIR)
	if dir == null:
		push_warning("[ProgressionRepository] profile dir not found: %s" % PROFILE_DIR)
		return

	dir.list_dir_begin()
	var entry_name := dir.get_next()
	while entry_name != "":
		if not dir.current_is_dir() and entry_name.ends_with(".tres"):
			var full_path := "%s/%s" % [PROFILE_DIR, entry_name]
			var loaded = load(full_path)
			var profile := loaded as Resource
			if profile == null:
				entry_name = dir.get_next()
				continue
			if not ("profession_id" in profile):
				entry_name = dir.get_next()
				continue
			var profession_id: StringName = profile.profession_id
			if profession_id.is_empty():
				push_warning("[ProgressionRepository] profile missing profession_id: %s" % full_path)
				entry_name = dir.get_next()
				continue
			_profiles[profession_id] = profile
		entry_name = dir.get_next()
	dir.list_dir_end()


func has_profile(profession_id: StringName) -> bool:
	return _profiles.has(profession_id)


func get_profile(profession_id: StringName) -> Resource:
	var variant = _profiles.get(profession_id, null)
	return variant as Resource
