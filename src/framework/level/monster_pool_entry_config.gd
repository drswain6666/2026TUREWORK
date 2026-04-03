## 怪物池条目：权重 + 指向的怪物组
class_name MonsterPoolEntryConfig
extends Resource

@export var weight: int = 1
@export var monster_group: Resource


func is_valid_config() -> bool:
	var g := monster_group as MonsterGroupConfig
	return weight > 0 and g != null and g.is_valid_config()
