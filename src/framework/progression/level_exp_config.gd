## 等级经验配置（独立于基础等级配置）
class_name LevelExpConfig
extends Resource

## key=等级(int), value=该等级升级所需经验(int)
@export var required_exp_by_level: Dictionary = {}

## 默认升级所需经验（当字典未配置该等级时使用）
@export var fallback_required_exp: int = 100


func get_required_exp(level: int) -> int:
	if level <= 0:
		return 0
	if required_exp_by_level.has(level):
		return maxi(0, int(required_exp_by_level[level]))
	return maxi(0, fallback_required_exp)
