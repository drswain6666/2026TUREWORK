## 怪物组：多种怪物类型及各自数量
class_name MonsterGroupConfig
extends Resource

@export var group_id: int = 0
@export var entries: Array[Resource] = []


func get_total_spawn_count() -> int:
	var total: int = 0
	for e: Resource in entries:
		var ge := e as MonsterGroupEntryConfig
		if ge:
			total += maxi(0, ge.spawn_count)
	return total


func is_valid_config() -> bool:
	if entries.is_empty():
		return false
	for e: Resource in entries:
		var ge := e as MonsterGroupEntryConfig
		if ge == null or not ge.is_valid_config():
			return false
	return true
