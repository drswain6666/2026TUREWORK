## 条件波次：由关卡进度与地图感染度匹配，决定本次刷新使用的怪物池与抽取次数
class_name WaveConditionConfig
extends Resource

@export var wave_id: int = 0
@export var priority: int = 0
@export var progress_min: float = 0.0
@export var progress_max: float = 999999.0
@export var corruption_min: float = 0.0
@export var corruption_max: float = 999999.0
@export var pool: Resource
## 每次关卡刷新计时触发时，从池中抽取的次数
@export var draw_count: int = 1


func matches(progress: float, map_corruption: float) -> bool:
	return progress >= progress_min and progress <= progress_max and map_corruption >= corruption_min and map_corruption <= corruption_max


func is_valid_config() -> bool:
	if wave_id <= 0:
		return false
	if draw_count <= 0:
		return false
	var pc := pool as MonsterPoolConfig
	if pc == null or not pc.is_valid_config():
		return false
	return true
