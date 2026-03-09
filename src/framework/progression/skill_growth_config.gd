## 单技能等级成长配置
class_name SkillGrowthConfig
extends Resource

@export var skill_id: StringName = &""
@export var initial_level: int = 1
@export var max_level: int = 5

## key=当前等级(int), value=升到下一级所需点数(int)
@export var upgrade_cost_by_level: Dictionary = {}

## key=等级(int), value=AbilityStats
@export var level_stats: Dictionary = {}


func get_initial_level() -> int:
	return clampi(initial_level, 1, get_max_level())


func get_max_level() -> int:
	return maxi(1, max_level)


func get_upgrade_cost(current_level: int) -> int:
	if upgrade_cost_by_level.has(current_level):
		return maxi(0, int(upgrade_cost_by_level[current_level]))
	return 1


func get_stats_for_level(level: int) -> AbilityStats:
	if level_stats.has(level):
		var stats_variant = level_stats[level]
		if stats_variant is AbilityStats:
			return stats_variant as AbilityStats
	return null
