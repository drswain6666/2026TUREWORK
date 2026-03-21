## 怪物目录项 (Enemy Catalog Entry)
##
## 定义一个怪物类型 ID 对应的预制体。
class_name EnemyCatalogEntry
extends Resource

## 怪物类型 ID（唯一）
@export var enemy_type_id: int = 1

## 对应敌人场景
@export var enemy_scene: PackedScene


## 目录项合法性校验。
func is_valid_entry() -> bool:
	return enemy_type_id > 0 and enemy_scene != null
