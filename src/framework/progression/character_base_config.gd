## 角色基础等级配置（不包含经验曲线）
class_name CharacterBaseConfig
extends Resource

## 初始等级（最低 1）
@export var initial_level: int = 1

## 等级上限（至少不小于 initial_level）
@export var max_level: int = 18


func get_initial_level() -> int:
	return maxi(1, initial_level)


func get_max_level() -> int:
	return maxi(get_initial_level(), max_level)
