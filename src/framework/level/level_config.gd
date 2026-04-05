## 关卡配置：全局刷怪间隔、条件波次列表、手动刷怪点
class_name LevelConfig
extends Resource

@export var level_name: String = "demo_level"
@export var map_scene: PackedScene
@export var x_min: float = -500.0
@export var x_max: float = 500.0
@export var y_min: float = -500.0
@export var y_max: float = 500.0

@export_group("全局通用配置")
@export var spawn_interval_seconds: float = 5.0
## 大于 0 时，开局后经过该秒数自动视为关卡完成并发出 all_waves_finished（无限刷怪模式下用于结算）
@export var auto_complete_after_seconds: float = 0.0
@export var global_screen_hard_limit: int = 80
@export var global_spawn_warning_seconds: float = 1.5
@export var global_min_face_distance: float = 320.0
@export var global_min_monster_spacing: float = 80.0
@export var global_safe_zone_radius: float = 120.0
@export var global_face_adjust_range: float = 180.0
@export var global_spawn_timeout_seconds: float = 0.08

## 与 `tables/levels/level_performance_defaults.xlsx` 导表同步；字段含义与运行时行为见 `tables/levels/README.md` 中「level_performance_defaults」一节。
@export_group("Performance Budget")
@export var max_alive_enemies: int = 100
@export var max_active_enemies: int = 60
@export var inactive_enemy_interval: int = 24
@export var enemy_near_radius: float = 500.0
@export var enemy_medium_radius: float = 1200.0
@export var enemy_near_interval: int = 1
@export var enemy_medium_interval: int = 4
@export var enemy_far_interval: int = 16
@export var enemy_crowd_collision_radius: float = 260.0
@export var enemy_visual_range_margin: float = 320.0
@export var enemy_full_detail_radius: float = 200.0
@export var enemy_max_full_detail_visible: int = 12
@export var enemy_max_medium_detail_visible: int = 24
@export var enemy_max_collision_visible: int = 8
@export var enemy_visual_medium_interval: int = 2
@export var enemy_visual_crowd_interval: int = 6
@export var freeze_inactive_enemy_motion: bool = true
@export var disable_inactive_enemy_sensor: bool = true

@export_group("条件波次")
@export var waves: Array[WaveConditionConfig] = []
@export var configured_spawn_points: Array[Resource] = []

@export_group("宝箱刷新")
@export var configured_chest_spawn_points: Array[Resource] = []
@export var chest_schedules: Array[Resource] = []


func select_matching_wave(progress: float, map_corruption: float) -> WaveConditionConfig:
	var best: WaveConditionConfig = null
	var best_prio: int = -999999999
	for wave: WaveConditionConfig in waves:
		if wave == null or not wave.is_valid_config():
			continue
		if wave.matches(progress, map_corruption):
			if wave.priority > best_prio:
				best_prio = wave.priority
				best = wave
	return best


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


func get_all_spawn_points() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for point_config: Resource in configured_spawn_points:
		if not point_config or not point_config.has_method("is_valid_config") or not point_config.is_valid_config():
			continue
		if "position" in point_config:
			result.append(point_config.position)
	return result


func get_chest_spawn_points_by_ids(point_ids: PackedStringArray) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if point_ids.is_empty():
		return result
	var id_set: Dictionary = {}
	for pid: String in point_ids:
		id_set[pid] = true
	for point_config: Resource in configured_chest_spawn_points:
		if not point_config or not point_config.has_method("is_valid_config") or not point_config.is_valid_config():
			continue
		if "point_id" in point_config and "position" in point_config and id_set.has(point_config.point_id):
			result.append(point_config.position)
	return result


func get_playable_area_rect() -> Rect2:
	var min_x: float = minf(x_min, x_max)
	var max_x: float = maxf(x_min, x_max)
	var min_y: float = minf(y_min, y_max)
	var max_y: float = maxf(y_min, y_max)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))


func resolve_min_face_distance(_wave: Resource = null) -> float:
	return global_min_face_distance


func resolve_min_monster_spacing(_wave: Resource = null, _batch: Resource = null) -> float:
	return global_min_monster_spacing


func resolve_safe_zone_radius(_wave: Resource = null, _batch: Resource = null) -> float:
	return global_safe_zone_radius


func resolve_face_adjust_range(_wave: Resource = null, _batch: Resource = null) -> float:
	return global_face_adjust_range


func resolve_wave_screen_limit(_wave: Resource = null) -> int:
	return global_screen_hard_limit


func resolve_max_alive_enemies() -> int:
	return max_alive_enemies


func resolve_max_active_enemies() -> int:
	return max_active_enemies


func resolve_inactive_enemy_interval() -> int:
	return inactive_enemy_interval


func is_valid_config() -> bool:
	if level_name.is_empty():
		return false
	if spawn_interval_seconds <= 0.0:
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
	if max_alive_enemies <= 0:
		return false
	if max_active_enemies <= 0:
		return false
	if inactive_enemy_interval <= 0:
		return false
	if enemy_near_radius < 0.0 or enemy_medium_radius < enemy_near_radius:
		return false
	if enemy_near_interval <= 0 or enemy_medium_interval <= 0 or enemy_far_interval <= 0:
		return false
	if enemy_crowd_collision_radius < 0.0:
		return false
	if enemy_visual_range_margin < 0.0:
		return false
	if enemy_full_detail_radius < 0.0:
		return false
	if enemy_max_full_detail_visible < 0 or enemy_max_medium_detail_visible < 0 or enemy_max_collision_visible < 0:
		return false
	if enemy_visual_medium_interval <= 0 or enemy_visual_crowd_interval <= 0:
		return false
	if waves.is_empty():
		return false
	for w: WaveConditionConfig in waves:
		if w == null or not w.is_valid_config():
			return false
	if configured_spawn_points.is_empty():
		return false
	for point_config: Resource in configured_spawn_points:
		if not point_config or not point_config.has_method("is_valid_config") or not point_config.is_valid_config():
			return false
	return true
