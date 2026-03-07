## 怪物目录 (Enemy Catalog)
##
## 维护怪物类型 ID 到怪物场景的映射。
class_name EnemyCatalog
extends Resource

## 目录项列表（每项为“类型ID -> 场景”）
@export var entries: Array[EnemyCatalogEntry] = []


## 构建运行时映射字典。
## [br]重复ID会被忽略并输出告警，保留首次出现的映射。
func build_scene_map() -> Dictionary:
	var result: Dictionary = {}
	for entry: EnemyCatalogEntry in entries:
		if not entry or not entry.is_valid_entry():
			continue
		if result.has(entry.enemy_type_id):
			push_warning("[EnemyCatalog] 重复怪物ID: %d" % entry.enemy_type_id)
			continue
		result[entry.enemy_type_id] = entry.enemy_scene
	return result


## 根据怪物类型ID获取对应场景。
func get_scene_by_type_id(enemy_type_id: int) -> PackedScene:
	for entry: EnemyCatalogEntry in entries:
		if entry and entry.enemy_type_id == enemy_type_id and entry.enemy_scene:
			return entry.enemy_scene
	return null


## 目录合法性校验（非空、ID唯一、场景可用）。
func is_valid_catalog() -> bool:
	if entries.is_empty():
		return false
	var id_set: Dictionary = {}
	for entry: EnemyCatalogEntry in entries:
		if not entry or not entry.is_valid_entry():
			return false
		if id_set.has(entry.enemy_type_id):
			return false
		id_set[entry.enemy_type_id] = true
	return true
