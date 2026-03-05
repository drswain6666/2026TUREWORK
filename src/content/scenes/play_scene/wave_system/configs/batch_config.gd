## 批次配置 (Batch Config)
##
## 刷新动作最小执行单元。
## [br]一个批次可以包含多个怪物组，最终会在同一生成时点统一刷出。
class_name BatchConfig
extends Resource

## 自定义时间轴模式下：波次开始后的刷新秒数
@export var trigger_time_seconds: float = 0.0

## 本批次怪物组列表
@export var monster_groups: Array[MonsterGroupConfig] = []


## 统计本批次请求生成的怪物总数量。
func get_total_monster_count() -> int:
	var total: int = 0
	for group_config: MonsterGroupConfig in monster_groups:
		if group_config:
			total += maxi(0, group_config.spawn_count)
	return total


## 批次配置合法性校验。
func is_valid_config() -> bool:
	if trigger_time_seconds < 0.0:
		return false
	if monster_groups.is_empty():
		return false
	for group_config: MonsterGroupConfig in monster_groups:
		if not group_config or not group_config.is_valid_config():
			return false
	return true
