## 怪物组配置 (Monster Group Config)
##
## 系统最小数据单元：怪物类型 ID + 刷新数量。
## [br]该资源仅描述“刷什么、刷多少”，不包含行为参数。
class_name MonsterGroupConfig
extends Resource

## 怪物类型唯一数字 ID（映射到 EnemyCatalog）
@export var monster_type_id: int = 1

## 刷新数量（必须为正整数）
@export var spawn_count: int = 1
## 怪物等级（与 monster_id 组成联合索引）
@export var monster_level: int = 1


## 怪物组配置合法性校验。
func is_valid_config() -> bool:
	return monster_type_id > 0 and monster_level > 0 and spawn_count > 0
