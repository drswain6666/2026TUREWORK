## 从 attribute_pool_db.json 加载属性随机池（由导表 merge 产出）
extends Node

const _ENTRY_SCRIPT: Script = preload("res://src/framework/stats/attribute/attribute_pool_entry.gd")
const _CATALOG_SCRIPT: Script = preload("res://src/framework/stats/skill_runtime_catalog.gd")
const _POOL_ENTRY_RES: Script = preload("res://src/framework/stats/attribute/attribute_pool_entry.gd")

var _entries: Array = []
var _db_path: String = "res://resources/luban_json/attribute_pool_db.json"


func _ready() -> void:
	reload()


func reload() -> void:
	_entries.clear()
	_db_path = _resolve_db_path()
	if not FileAccess.file_exists(_db_path):
		push_warning("[AttributePoolRepository] missing pool db: %s" % _db_path)
		return
	var f := FileAccess.open(_db_path, FileAccess.READ)
	if f == null:
		push_warning("[AttributePoolRepository] cannot read: %s" % _db_path)
		return
	var text: String = f.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("[AttributePoolRepository] invalid JSON root")
		return
	var raw_entries: Variant = (parsed as Dictionary).get("entries", [])
	if raw_entries is Array:
		for item in raw_entries as Array:
			if item is Dictionary:
				var e: Resource = _entry_from_dict(item as Dictionary)
				if e:
					_entries.append(e)


func get_entries() -> Array:
	return _entries.duplicate()


func _resolve_db_path() -> String:
	if not is_instance_valid(SkillRepository):
		return _db_path
	var cat: Resource = SkillRepository.get_catalog_resource()
	if cat != null and cat.get_script() == _CATALOG_SCRIPT:
		var p: String = String(cat.get("attribute_pool_db_path")).strip_edges()
		if p.begins_with("res://"):
			return p
	return _db_path


func _entry_from_dict(d: Dictionary) -> Resource:
	var e = _POOL_ENTRY_RES.new()
	e.entry_id = StringName(str(d.get("entry_id", "")))
	e.character_id = StringName(str(d.get("character_id", "")))
	e.level_range_min = int(d.get("level_range_min", 1))
	e.level_range_max = int(d.get("level_range_max", -1))
	e.stat_type = _parse_stat_type(str(d.get("stat_type", "")))
	e.modify_layer = _parse_modify_layer(str(d.get("modify_layer", "FLAT_ADD")))
	e.quality = _parse_quality(str(d.get("quality", "COMMON")))
	e.value = float(d.get("value", 0.0))
	e.weight = int(d.get("weight", 1))
	if String(e.entry_id).is_empty():
		return null
	return e


func _parse_quality(s: String) -> int:
	match s.strip_edges().to_upper():
		"RARE":
			return 1
		"EPIC":
			return 2
		"LEGENDARY":
			return 3
		_:
			return 0


func _parse_stat_type(s: String) -> StatType.Type:
	match s.strip_edges().to_upper():
		"MAX_HEALTH":
			return StatType.Type.MAX_HEALTH
		"CURRENT_HEALTH":
			return StatType.Type.CURRENT_HEALTH
		"MAX_ENERGY":
			return StatType.Type.MAX_ENERGY
		"CURRENT_ENERGY":
			return StatType.Type.CURRENT_ENERGY
		"MOVE_SPEED":
			return StatType.Type.MOVE_SPEED
		"ATTACK_POWER":
			return StatType.Type.ATTACK_POWER
		"ATTACK_SPEED":
			return StatType.Type.ATTACK_SPEED
		"DEFENSE":
			return StatType.Type.DEFENSE
		"CRIT_RATE":
			return StatType.Type.CRIT_RATE
		"CRIT_DAMAGE":
			return StatType.Type.CRIT_DAMAGE
		"ENERGY_REGEN":
			return StatType.Type.ENERGY_REGEN
		"ABILITY_RANGE_BONUS":
			return StatType.Type.ABILITY_RANGE_BONUS
		"HEALTH_REGEN":
			return StatType.Type.HEALTH_REGEN
		"ATTACK_RANGE_POINTS":
			return StatType.Type.ATTACK_RANGE_POINTS
		"MAGAZINE_MAX":
			return StatType.Type.MAGAZINE_MAX
		"RESERVE_AMMO_MAX":
			return StatType.Type.RESERVE_AMMO_MAX
		"RELOAD_TIME_SECONDS":
			return StatType.Type.RELOAD_TIME_SECONDS
		"JAM_CHANCE":
			return StatType.Type.JAM_CHANCE
		"JAM_AUTO_RELOAD_DELAY_SECONDS":
			return StatType.Type.JAM_AUTO_RELOAD_DELAY_SECONDS
		_:
			return StatType.Type.MAX_HEALTH


func _parse_modify_layer(s: String) -> StatModifier.ModifyLayer:
	match s.strip_edges().to_upper():
		"PERCENT_ADD":
			return StatModifier.ModifyLayer.PERCENT_ADD
		"PERCENT_MULT":
			return StatModifier.ModifyLayer.PERCENT_MULT
		"FINAL_ADD":
			return StatModifier.ModifyLayer.FINAL_ADD
		_:
			return StatModifier.ModifyLayer.FLAT_ADD
