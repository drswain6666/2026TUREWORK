## 技能数据仓库（SkillRepository）
##
## 运行时权威：扫 [AbilityStats] .tres + [SkillRuntimeCatalog]（[member SKILL_CATALOG_PATH]）。
## [br]提供技能元数据、英雄槽位绑定、成长常量；**不读** skill_db.json。
extends Node

const SKILL_CATALOG_PATH: String = "res://resources/stats/abilities/skill_runtime_catalog.tres"
const ABILITIES_ROOT: String = "res://resources/stats/abilities"
const _CATALOG_SCRIPT: Script = preload("res://src/framework/stats/skill_runtime_catalog.gd")
const _BINDING_SCRIPT: Script = preload("res://src/framework/stats/skill_slot_binding_entry.gd")

## key=skill_id，value=技能行 Dictionary（兼容旧 get_skill_row 形态）
var _skill_rows: Dictionary = {}
## 绑定表数组：[{owner_id, slot_name, skill_id, ...}, ...]
var _bindings: Array = []
var _catalog: Resource = null


func _ready() -> void:
	reload()


## 从磁盘重载目录与技能索引。
func reload() -> void:
	_skill_rows.clear()
	_bindings.clear()
	_catalog = null

	if ResourceLoader.exists(SKILL_CATALOG_PATH):
		var cat_res: Resource = load(SKILL_CATALOG_PATH) as Resource
		if cat_res and cat_res.get_script() == _CATALOG_SCRIPT:
			_catalog = cat_res
			var raw_bindings: Variant = _catalog.get("slot_bindings")
			if raw_bindings is Array:
				for entry in raw_bindings as Array:
					if entry == null or not (entry is Resource):
						continue
					var er: Resource = entry as Resource
					if er.get_script() != _BINDING_SCRIPT:
						continue
					_bindings.append(
						{
							"owner_id": String(er.get("owner_id")),
							"slot_name": String(er.get("slot_name")),
							"skill_id": String(er.get("skill_id")),
							"skill_scene_path": String(er.get("skill_scene_path")),
							"owner_scene_path": String(er.get("owner_scene_path")),
						}
					)
		else:
			push_warning("[SkillRepository] 非 SkillRuntimeCatalog: %s" % SKILL_CATALOG_PATH)
	else:
		push_warning("[SkillRepository] 未找到技能目录: %s" % SKILL_CATALOG_PATH)

	_scan_abilities_dir(ABILITIES_ROOT)


func _scan_abilities_dir(root_path: String) -> void:
	var dir := DirAccess.open(root_path)
	if dir == null:
		push_warning("[SkillRepository] 无法打开目录: %s" % root_path)
		return
	dir.list_dir_begin()
	var entry_name := dir.get_next()
	while entry_name != "":
		if not entry_name.begins_with("."):
			var full: String = root_path.path_join(entry_name)
			if dir.current_is_dir():
				_scan_abilities_dir(full)
			elif entry_name.ends_with(".tres") and entry_name != "skill_runtime_catalog.tres":
				if not full.contains("/levels/"):
					_try_index_ability_stats(full)
		entry_name = dir.get_next()
	dir.list_dir_end()


func _try_index_ability_stats(path: String) -> void:
	var res: Resource = load(path)
	var stats: AbilityStats = res as AbilityStats
	if stats == null:
		return
	var sid: StringName = stats.skill_id
	if sid == &"":
		push_warning("[SkillRepository] AbilityStats 缺少 skill_id: %s" % path)
		return
	if _skill_rows.has(sid):
		return
	_skill_rows[sid] = _ability_stats_to_row(stats)


func _ability_stats_to_row(stats: AbilityStats) -> Dictionary:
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
	}


## 是否存在指定技能ID。
func has_skill(skill_id: StringName) -> bool:
	return _skill_rows.has(skill_id)


## 获取技能原始配置行；不存在时返回空字典。
func get_skill_row(skill_id: StringName) -> Dictionary:
	var row_variant: Variant = _skill_rows.get(skill_id, null)
	if row_variant == null or typeof(row_variant) != TYPE_DICTIONARY:
		return {}
	return row_variant


## 技能图标路径（外部 Texture 的 resource_path）；内嵌子资源时为空，由 AbilityStats.icon 兜底。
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


## 是否属于被动类技能（含 passive_ability / hero_passive_skill / passive_skill）。
func is_passive_skill_type(skill_id: StringName) -> bool:
	var t: StringName = get_skill_type(skill_id)
	return t == &"passive_ability" or t == &"hero_passive_skill" or t == &"passive_skill"


## 是否为持续开关类技能（sustained_skill）。
func is_sustained_skill_type(skill_id: StringName) -> bool:
	return get_skill_type(skill_id) == &"sustained_skill"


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
	if _catalog and _catalog.get_script() == _CATALOG_SCRIPT:
		return maxi(0, int(_catalog.get("initial_skill_points")))
	return 0


## 获取每次升级奖励技能点。
func get_skill_points_per_level() -> int:
	if _catalog and _catalog.get_script() == _CATALOG_SCRIPT:
		return maxi(0, int(_catalog.get("skill_points_per_level")))
	return 0


## 获取单次技能升级消耗（常量）。
func get_upgrade_cost_constant() -> int:
	if _catalog and _catalog.get_script() == _CATALOG_SCRIPT:
		return maxi(0, int(_catalog.get("upgrade_cost_constant")))
	return 1
