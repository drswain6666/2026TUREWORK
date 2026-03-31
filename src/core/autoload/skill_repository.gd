## 技能数据仓库（SkillRepository）
##
## 负责从 `skill_db.json` 加载技能元数据，并提供只读查询接口：
## - 技能行（skill_type / 初始等级 / 最大等级）
## - 英雄槽位绑定（bindings）
## - 成长常量（初始技能点、每级技能点、升级消耗）
extends Node

const SKILL_DB_PATH: String = "res://resources/luban_json/skill_db.json"

## key=skill_id，value=技能行 Dictionary
var _skill_rows: Dictionary = {}
## 绑定表数组：[{owner_id, slot_name, skill_id}, ...]
var _bindings: Array = []
## 成长常量字典：progression_constants
var _progression_constants: Dictionary = {}


func _ready() -> void:
	reload()


## 从磁盘重载 skill_db，并重建内存索引。
func reload() -> void:
	_skill_rows.clear()
	_bindings.clear()
	_progression_constants.clear()

	if not FileAccess.file_exists(SKILL_DB_PATH):
		push_warning("[SkillRepository] skill_db.json not found: %s" % SKILL_DB_PATH)
		return

	var json_text := FileAccess.get_file_as_string(SKILL_DB_PATH)
	var parsed: Variant = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("[SkillRepository] invalid root structure")
		return

	var root: Dictionary = parsed
	var skills_variant: Variant = root.get("skills", {})
	if typeof(skills_variant) == TYPE_DICTIONARY:
		var skills: Dictionary = skills_variant
		for raw_key in skills.keys():
			var row_variant: Variant = skills[raw_key]
			if typeof(row_variant) == TYPE_DICTIONARY:
				_skill_rows[StringName(String(raw_key))] = row_variant

	var bindings_variant: Variant = root.get("bindings", [])
	if typeof(bindings_variant) == TYPE_ARRAY:
		_bindings = bindings_variant
	var constants_variant: Variant = root.get("progression_constants", {})
	if typeof(constants_variant) == TYPE_DICTIONARY:
		_progression_constants = constants_variant


## 是否存在指定技能ID。
func has_skill(skill_id: StringName) -> bool:
	return _skill_rows.has(skill_id)


## 获取技能原始配置行；不存在时返回空字典。
func get_skill_row(skill_id: StringName) -> Dictionary:
	var row_variant: Variant = _skill_rows.get(skill_id, null)
	if row_variant == null or typeof(row_variant) != TYPE_DICTIONARY:
		return {}
	return row_variant


## 技能表中的图标路径（`skill_db.icon_path`）；HUD 可在 AbilityStats 未嵌图标时回退加载。
func get_skill_icon_path(skill_id: StringName) -> String:
	var row: Dictionary = get_skill_row(skill_id)
	return String(row.get("icon_path", ""))


## 获取技能类型，默认 active_skill。
func get_skill_type(skill_id: StringName) -> StringName:
	var row: Dictionary = get_skill_row(skill_id)
	var value: String = String(row.get("skill_type", "active_skill"))
	if value.is_empty():
		return &"active_skill"
	return StringName(value)


## 是否属于被动类技能（含 passive_ability / passive_skill）。
func is_passive_skill_type(skill_id: StringName) -> bool:
	var t: StringName = get_skill_type(skill_id)
	return t == &"passive_ability" or t == &"passive_skill"


## 按英雄 owner_id + 槽位名 查询绑定信息。
func get_binding(owner_id: String, slot_name: String) -> Dictionary:
	for item in _bindings:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = item
		if String(row.get("owner_id", "")) == owner_id and String(row.get("slot_name", "")) == slot_name:
			return row
	return {}


## 获取技能初始等级（下限 1）。
func get_skill_initial_level(skill_id: StringName) -> int:
	var row: Dictionary = get_skill_row(skill_id)
	return maxi(1, int(row.get("initial_level", 1)))


## 获取技能最大等级（至少不小于初始等级）。
func get_skill_max_level(skill_id: StringName) -> int:
	var row: Dictionary = get_skill_row(skill_id)
	var initial_level: int = get_skill_initial_level(skill_id)
	var max_level: int = int(row.get("max_level", initial_level))
	return maxi(initial_level, max_level)


## 获取开局可用技能点。
func get_initial_skill_points() -> int:
	return maxi(0, int(_progression_constants.get("initial_skill_points", 0)))


## 获取每次升级奖励技能点。
func get_skill_points_per_level() -> int:
	return maxi(0, int(_progression_constants.get("skill_points_per_level", 0)))


## 获取单次技能升级消耗（常量）。
func get_upgrade_cost_constant() -> int:
	return maxi(0, int(_progression_constants.get("upgrade_cost_constant", 1)))
