## 关卡波次配置 (Level Wave Config)
##
## 全局配置入口，提供：
## [br]1) 关卡基础信息（名称、地图、总波数）
## [br]2) 全局刷新约束（防脸刷、同屏上限、安全区半径）
## [br]3) 波次顺序列表
## [br]4) 手动刷怪点总表
class_name LevelWaveConfig
extends Resource

## 关卡唯一标识
@export var level_name: String = "demo_level"
## 总波数
@export var total_waves: int = 10
## 关卡地图场景（支持未来切换多地图）
@export var map_scene: PackedScene
## 关卡可玩区域左边界（世界坐标）
@export var x_min: float = -500.0
## 关卡可玩区域右边界（世界坐标）
@export var x_max: float = 500.0
## 关卡可玩区域上边界（世界坐标）
@export var y_min: float = -500.0
## 关卡可玩区域下边界（世界坐标）
@export var y_max: float = 500.0

@export_group("全局通用配置")
## 全局同屏怪物硬上限（最高优先级上限）
@export var global_screen_hard_limit: int = 80
## 全局刷新预警时长（秒）
@export var global_spawn_warning_seconds: float = 1.5
## 全局防脸刷最小距离
@export var global_min_face_distance: float = 320.0
## 全局怪物最小间距
@export var global_min_monster_spacing: float = 50.0
## 全局单刷新点安全区半径
@export var global_safe_zone_radius: float = 120.0
## 全局防脸刷微调范围
@export var global_face_adjust_range: float = 180.0
## 全局超时放弃时长（单怪坐标寻找上限）
@export var global_spawn_timeout_seconds: float = 0.08

@export_group("波次列表")
## 必须按 wave_index 从小到大配置
@export var waves: Array[Resource] = []
## 手动刷怪点总表（按 point_id 供波次引用）
@export var configured_spawn_points: Array[Resource] = []


## 根据波次序号获取对应配置。
## [br]若不存在，返回 null。
func get_wave_by_index(target_wave_index: int) -> Resource:
	for wave_config: Resource in waves:
		if wave_config and "wave_index" in wave_config and wave_config.wave_index == target_wave_index:
			return wave_config
	return null


## 根据一组点位ID，从关卡总表里提取对应坐标。
## [br]该方法不会做排序，返回顺序取决于 configured_spawn_points 的定义顺序。
func get_spawn_points_by_ids(point_ids: PackedStringArray) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if point_ids.is_empty():
		return result
	var id_set: Dictionary = {}
	for pid: String in point_ids:
		id_set[pid] = true
	for point_config: Resource in configured_spawn_points:
		if not point_config or not point_config.has_method("is_valid_config") or not point_config.is_valid_config():
			continue
		if "point_id" in point_config and "position" in point_config and id_set.has(point_config.point_id):
			result.append(point_config.position)
	return result


## 获取关卡总表里的全部手动刷怪点坐标。
func get_all_spawn_points() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for point_config: Resource in configured_spawn_points:
		if not point_config or not point_config.has_method("is_valid_config") or not point_config.is_valid_config():
			continue
		if "position" in point_config:
			result.append(point_config.position)
	return result


## 将边界最小/最大值转换为 Rect2（position + size）供运行时使用。
func get_playable_area_rect() -> Rect2:
	var min_x: float = minf(x_min, x_max)
	var max_x: float = maxf(x_min, x_max)
	var min_y: float = minf(y_min, y_max)
	var max_y: float = maxf(y_min, y_max)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))


## 解析防脸刷最小距离（当前统一使用全局值）。
func resolve_min_face_distance(_wave_config: Resource) -> float:
	return global_min_face_distance


## 解析怪物最小间距（当前统一使用全局值）。
func resolve_min_monster_spacing(_wave_config: Resource, _batch_config: Resource = null) -> float:
	return global_min_monster_spacing


## 解析安全区半径（当前统一使用全局值）。
func resolve_safe_zone_radius(_wave_config: Resource, _batch_config: Resource = null) -> float:
	return global_safe_zone_radius


## 解析防脸刷微调范围（当前统一使用全局值）。
func resolve_face_adjust_range(_wave_config: Resource, _batch_config: Resource = null) -> float:
	return global_face_adjust_range


## 解析同屏上限（统一使用全局硬上限）。
func resolve_wave_screen_limit(_wave_config: Resource) -> int:
	return global_screen_hard_limit


## 配置合法性校验：
## [br]• 基础字段有效
## [br]• 波次数量和序号严格连续
## [br]• 刷怪点配置可用
func is_valid_config() -> bool:
	if level_name.is_empty():
		return false
	if total_waves <= 0:
		return false
	if x_max <= x_min or y_max <= y_min:
		return false
	if global_screen_hard_limit <= 0:
		return false
	if global_spawn_warning_seconds < 0.0:
		return false
	if global_min_face_distance < 0.0:
		return false
	if global_min_monster_spacing < 0.0:
		return false
	if global_safe_zone_radius <= 0.0:
		return false
	if global_face_adjust_range < 0.0:
		return false
	if global_spawn_timeout_seconds <= 0.0:
		return false
	if waves.size() != total_waves:
		return false
	if configured_spawn_points.is_empty():
		return false
	for point_config: Resource in configured_spawn_points:
		if not point_config or not point_config.has_method("is_valid_config") or not point_config.is_valid_config():
			return false

	var expected_index: int = 1
	for wave_config: Resource in waves:
		if not wave_config or not wave_config.is_valid_config():
			return false
		if wave_config.wave_index != expected_index:
			return false
		expected_index += 1
	return true
