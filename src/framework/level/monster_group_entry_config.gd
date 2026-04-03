## 怪物组内单条条目：类型 + 等级 + 数量
class_name MonsterGroupEntryConfig
extends Resource

@export var monster_type_id: int = 1
@export var monster_level: int = 1
@export var spawn_count: int = 1


func is_valid_config() -> bool:
	return monster_type_id > 0 and monster_level > 0 and spawn_count > 0
