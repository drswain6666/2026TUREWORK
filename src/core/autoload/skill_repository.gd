## Skill data repository.
##
## Runtime authority is the explicit SkillRuntimeCatalog plus the referenced
## AbilityStats `.tres` resources. The repository no longer scans directories.
extends Node

const SKILL_CATALOG_PATH: String = "res://resources/stats/abilities/skill_runtime_catalog.tres"
const _CATALOG_SCRIPT: Script = preload("res://src/framework/stats/skill_runtime_catalog.gd")
const _ENTRY_SCRIPT: Script = preload("res://src/framework/stats/skill_runtime_entry.gd")
const _BINDING_SCRIPT: Script = preload("res://src/framework/stats/skill_slot_binding_entry.gd")

var _skill_rows: Dictionary = {}
var _bindings: Array = []
var _catalog: Resource = null


func _ready() -> void:
	reload()


func get_catalog_resource() -> Resource:
	return _catalog


func reload() -> void:
	_skill_rows.clear()
	_bindings.clear()
	_catalog = null

	if not ResourceLoader.exists(SKILL_CATALOG_PATH):
		push_warning("[SkillRepository] Missing SkillRuntimeCatalog: %s" % SKILL_CATALOG_PATH)
		return

	var cat_res: Resource = load(SKILL_CATALOG_PATH) as Resource
	if cat_res == null or cat_res.get_script() != _CATALOG_SCRIPT:
		push_warning("[SkillRepository] Invalid SkillRuntimeCatalog: %s" % SKILL_CATALOG_PATH)
		return

	_catalog = cat_res
	_load_catalog_skill_entries()
	_load_catalog_bindings()


func _load_catalog_skill_entries() -> void:
	var raw_entries: Variant = _catalog.get("skill_entries")
	if not (raw_entries is Array):
		return

	for entry in raw_entries as Array:
		if entry == null or not (entry is Resource):
			continue
		var er: Resource = entry as Resource
		if er.get_script() != _ENTRY_SCRIPT:
			continue

		var declared_skill_id: StringName = StringName(String(er.get("skill_id")).strip_edges())
		var stats_path: String = String(er.get("stats_path")).strip_edges()
		if stats_path.is_empty():
			push_warning("[SkillRepository] SkillRuntimeEntry missing stats_path")
			continue
		if not ResourceLoader.exists(stats_path):
			push_warning("[SkillRepository] Missing AbilityStats resource: %s" % stats_path)
			continue

		var stats: AbilityStats = load(stats_path) as AbilityStats
		if stats == null:
			push_warning("[SkillRepository] Expected AbilityStats: %s" % stats_path)
			continue

		var resolved_skill_id: StringName = stats.skill_id
		if resolved_skill_id == &"":
			resolved_skill_id = declared_skill_id
		if resolved_skill_id == &"":
			push_warning("[SkillRepository] SkillRuntimeEntry missing skill_id: %s" % stats_path)
			continue
		if declared_skill_id != &"" and declared_skill_id != resolved_skill_id:
			push_warning(
				"[SkillRepository] Catalog skill_id mismatch: catalog=%s stats=%s path=%s"
				% [String(declared_skill_id), String(resolved_skill_id), stats_path]
			)
		if _skill_rows.has(resolved_skill_id):
			push_warning("[SkillRepository] Duplicate skill_id in catalog: %s" % String(resolved_skill_id))
			continue

		_skill_rows[resolved_skill_id] = _ability_stats_to_row(stats, stats_path)


func _load_catalog_bindings() -> void:
	var raw_bindings: Variant = _catalog.get("slot_bindings")
	if not (raw_bindings is Array):
		return

	for entry in raw_bindings as Array:
		if entry == null or not (entry is Resource):
			continue
		var er: Resource = entry as Resource
		if er.get_script() != _BINDING_SCRIPT:
			continue
		var mln: Variant = er.get("min_learn_level")
		var mln_i: int = 0
		if mln != null:
			mln_i = int(mln)
		var dgl: Variant = er.get("default_granted_level")
		var dgl_i: int = 0
		if dgl != null:
			dgl_i = int(dgl)
		_bindings.append(
			{
				"owner_id": String(er.get("owner_id")),
				"skill_id": String(er.get("skill_id")),
				"skill_name": String(er.get("skill_name")),
				"min_learn_level": maxi(0, mln_i),
				"default_granted_level": maxi(0, dgl_i),
			}
		)


func _ability_stats_to_row(stats: AbilityStats, stats_path: String) -> Dictionary:
	var icon_path: String = ""
	if stats.icon:
		var rp: String = stats.icon.resource_path
		if not rp.is_empty():
			icon_path = rp
	return {
		"skill_type": String(stats.skill_type),
		"initial_level": stats.initial_level,
		"max_level": stats.max_level,
		"icon_path": icon_path,
		"stats_path": stats_path,
	}


func has_skill(skill_id: StringName) -> bool:
	return _skill_rows.has(skill_id)


func get_skill_row(skill_id: StringName) -> Dictionary:
	var row_variant: Variant = _skill_rows.get(skill_id, null)
	if row_variant == null or typeof(row_variant) != TYPE_DICTIONARY:
		return {}
	return row_variant


func get_skill_icon_path(skill_id: StringName) -> String:
	var row: Dictionary = get_skill_row(skill_id)
	return String(row.get("icon_path", ""))


func get_skill_type(skill_id: StringName) -> StringName:
	var row: Dictionary = get_skill_row(skill_id)
	var value: String = String(row.get("skill_type", "active_skill"))
	if value.is_empty():
		return &"active_skill"
	return StringName(value)


func is_passive_skill_type(skill_id: StringName) -> bool:
	var t: StringName = get_skill_type(skill_id)
	return t == &"passive_ability" or t == &"hero_passive_skill" or t == &"passive_skill"


func is_sustained_skill_type(skill_id: StringName) -> bool:
	return get_skill_type(skill_id) == &"sustained_skill"


func has_skill_binding(owner_id: String, skill_id: StringName) -> bool:
	var oid: String = owner_id.strip_edges()
	var sid: String = String(skill_id)
	for item in _bindings:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = item
		if String(row.get("owner_id", "")) != oid:
			continue
		if String(row.get("skill_id", "")) != sid:
			continue
		return true
	return false


func get_binding_for_skill(owner_id: String, skill_id: StringName) -> Dictionary:
	var oid: String = owner_id.strip_edges()
	var sid: String = String(skill_id)
	for item in _bindings:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = item
		if String(row.get("owner_id", "")) != oid:
			continue
		if String(row.get("skill_id", "")) != sid:
			continue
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
	if _catalog and _catalog.get_script() == _CATALOG_SCRIPT:
		return maxi(0, int(_catalog.get("initial_skill_points")))
	return 0


func get_skill_points_per_level() -> int:
	if _catalog and _catalog.get_script() == _CATALOG_SCRIPT:
		return maxi(0, int(_catalog.get("skill_points_per_level")))
	return 0


func get_upgrade_cost_constant() -> int:
	if _catalog and _catalog.get_script() == _CATALOG_SCRIPT:
		return maxi(0, int(_catalog.get("upgrade_cost_constant")))
	return 1


func get_attribute_select_unlock_level() -> int:
	if _catalog and _catalog.get_script() == _CATALOG_SCRIPT:
		var v: Variant = _catalog.get("attribute_select_unlock_level")
		if v == null:
			return 0
		return maxi(0, int(v))
	return 0


func get_skill_min_learn_level(owner_id: String, skill_id: StringName) -> int:
	var oid: String = owner_id.strip_edges()
	var sid: String = String(skill_id)
	var best: int = 0
	for item in _bindings:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = item
		if String(row.get("owner_id", "")) != oid:
			continue
		if String(row.get("skill_id", "")) != sid:
			continue
		best = maxi(best, int(row.get("min_learn_level", 0)))
	return best


func get_skill_default_granted_level(owner_id: String, skill_id: StringName) -> int:
	var oid: String = owner_id.strip_edges()
	var sid: String = String(skill_id)
	var best: int = 0
	for item in _bindings:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = item
		if String(row.get("owner_id", "")) != oid:
			continue
		if String(row.get("skill_id", "")) != sid:
			continue
		best = maxi(best, int(row.get("default_granted_level", 0)))
	return best

