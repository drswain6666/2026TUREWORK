## 刷新坐标求解器 (Spawn Position Solver)
##
## 负责安全区筛选、坐标分配与异常兜底。
class_name SpawnPositionSolver
extends Node

## 安全区半径扩张步长（容量不足时逐步扩张）
const RADIUS_EXPAND_STEP: float = 16.0
const REGION_EDGE_MIDPOINTS: int = 0
const REGION_CORNERS: int = 1
const REGION_EDGE_MIDPOINTS_AND_CORNERS: int = 2
const REGION_TOP_BOTTOM_MIDPOINTS: int = 3
const REGION_LEFT_RIGHT_MIDPOINTS: int = 4

var _map_node: Node2D = null
var _bounds_node: Node2D = null
var _boundary_rect: Rect2 = Rect2(0, 0, 0, 0)
var _has_boundary: bool = false
var _debug_enabled: bool = false
## 开启后强制使用外部指定边界矩形
var _manual_boundary_enabled: bool = false
var _manual_boundary_rect: Rect2 = Rect2(0, 0, 0, 0)
var _max_attempts_per_monster: int = 128
var _max_retries_per_attempt: int = 12


## 初始化求解器上下文（地图节点、边界节点）。
func setup(map_node: Node2D, bounds_node: Node2D = null) -> void:
	_map_node = map_node
	_bounds_node = bounds_node
	_rebuild_boundary_rect()


## 调试日志开关。
func set_debug_enabled(enabled: bool) -> void:
	_debug_enabled = enabled


## 设置手动边界（用于强约束可玩区域）。
func set_manual_boundary(enabled: bool, rect: Rect2) -> void:
	_manual_boundary_enabled = enabled
	_manual_boundary_rect = rect
	_rebuild_boundary_rect()


## 设置求解预算：单怪最大尝试次数、单次尝试内部重试次数。
func set_budget_config(max_attempts_per_monster: int, max_retries_per_attempt: int) -> void:
	_max_attempts_per_monster = maxi(8, max_attempts_per_monster)
	_max_retries_per_attempt = maxi(1, max_retries_per_attempt)


## 获取当前生效边界矩形。
func get_boundary_rect() -> Rect2:
	if not _has_boundary:
		_rebuild_boundary_rect()
	return _boundary_rect


## 兼容函数：根据区域类型生成预设刷怪点。
## [br]当前主流程推荐使用“关卡手动刷怪点”。
func build_spawn_points(region_type: int) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var rect: Rect2 = get_boundary_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return points

	var center: Vector2 = rect.get_center()
	var top_mid: Vector2 = Vector2(center.x, rect.position.y)
	var bottom_mid: Vector2 = Vector2(center.x, rect.position.y + rect.size.y)
	var left_mid: Vector2 = Vector2(rect.position.x, center.y)
	var right_mid: Vector2 = Vector2(rect.position.x + rect.size.x, center.y)
	var top_left: Vector2 = rect.position
	var top_right: Vector2 = Vector2(rect.position.x + rect.size.x, rect.position.y)
	var bottom_left: Vector2 = Vector2(rect.position.x, rect.position.y + rect.size.y)
	var bottom_right: Vector2 = rect.position + rect.size

	match region_type:
		REGION_EDGE_MIDPOINTS:
			points = [top_mid, bottom_mid, left_mid, right_mid]
		REGION_CORNERS:
			points = [top_left, top_right, bottom_left, bottom_right]
		REGION_EDGE_MIDPOINTS_AND_CORNERS:
			points = [top_mid, bottom_mid, left_mid, right_mid, top_left, top_right, bottom_left, bottom_right]
		REGION_TOP_BOTTOM_MIDPOINTS:
			points = [top_mid, bottom_mid]
		REGION_LEFT_RIGHT_MIDPOINTS:
			points = [left_mid, right_mid]
		_:
			points = [top_mid, bottom_mid, left_mid, right_mid, top_left, top_right, bottom_left, bottom_right]

	return points


## 为批次分配刷新坐标（不重叠、不越界、防脸刷、超时放弃）。
func find_spawn_positions(
	spawn_points: Array[Vector2],
	monster_count: int,
	player_position: Vector2,
	min_face_distance: float,
	min_monster_spacing: float,
	safe_zone_radius: float,
	face_adjust_range: float,
	spawn_timeout_seconds: float,
	existing_positions: Array[Vector2] = []
) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if monster_count <= 0 or spawn_points.is_empty():
		return result

	var current_radius: float = maxf(1.0, safe_zone_radius)
	var radius_cap: float = maxf(current_radius, min_face_distance * 0.5)
	var seed_positions: Array[Vector2] = []
	seed_positions.assign(existing_positions)

	while true:
		var valid_zones: Array[Vector2] = _collect_valid_zones(
			spawn_points,
			player_position,
			min_face_distance,
			current_radius,
			face_adjust_range
		)
		if not valid_zones.is_empty():
			result = _allocate_positions(
				valid_zones,
				monster_count,
				player_position,
				min_face_distance,
				min_monster_spacing,
				current_radius,
				spawn_timeout_seconds,
				seed_positions
			)
			if result.size() >= monster_count:
				return result
		if current_radius >= radius_cap:
			if result.is_empty():
				result = _fallback_spawn_positions(
					spawn_points,
					monster_count,
					player_position,
					min_face_distance,
					min_monster_spacing,
					spawn_timeout_seconds,
					seed_positions
				)
			if result.is_empty():
				result = _scatter_spawn_points(
					spawn_points,
					monster_count,
					seed_positions,
					player_position,
					min_face_distance,
					min_monster_spacing
				)
			return result
		current_radius = minf(radius_cap, current_radius + RADIUS_EXPAND_STEP)
	# 解析器无法证明 while 内必 return；逻辑上不应到达此处
	return result


## 主算法无解时的宽松重试（缩短防脸距与间距、缩小安全区采样半径）。
func _fallback_spawn_positions(
	spawn_points: Array[Vector2],
	monster_count: int,
	player_position: Vector2,
	min_face_distance: float,
	min_monster_spacing: float,
	spawn_timeout_seconds: float,
	seed_positions: Array[Vector2]
) -> Array[Vector2]:
	var relaxed_face: float = maxf(4.0, min_face_distance * 0.35)
	var relaxed_spacing: float = maxf(4.0, min_monster_spacing * 0.45)
	var tiny_radius: float = maxf(6.0, min_monster_spacing * 0.2)
	var zones: Array[Vector2] = []
	for raw_point: Vector2 in spawn_points:
		var c: Vector2 = _clamp_center_inside_boundary(raw_point, tiny_radius)
		if _is_inside_map(c):
			zones.append(c)
	if zones.is_empty():
		return []
	return _allocate_positions(
		zones,
		monster_count,
		player_position,
		relaxed_face,
		relaxed_spacing,
		tiny_radius,
		spawn_timeout_seconds * 2.0,
		seed_positions
	)


## 最后兜底：在刷怪点附近抖动采样，尽量满足与 [param seed_positions]（含场上已有怪）的间距与防脸刷；仍失败则退回仅保证在地图内。
func _scatter_spawn_points(
	spawn_points: Array[Vector2],
	monster_count: int,
	seed_positions: Array[Vector2],
	player_position: Vector2,
	min_face_distance: float,
	min_monster_spacing: float
) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if spawn_points.is_empty() or monster_count <= 0:
		return out
	var placed: Array[Vector2] = []
	placed.assign(seed_positions)
	var face_relaxed: float = maxf(72.0, min_face_distance * 0.42)
	var space_relaxed: float = maxf(10.0, min_monster_spacing * 0.55)
	for i: int in range(monster_count):
		var base: Vector2 = spawn_points[i % spawn_points.size()]
		var found: bool = false
		for _attempt: int in range(48):
			var jitter: Vector2 = Vector2(randf_range(-56.0, 56.0), randf_range(-56.0, 56.0))
			var p: Vector2 = base + jitter
			if not _is_inside_map(p):
				p = _clamp_center_inside_boundary(base, 24.0)
			if _is_candidate_valid(p, placed, player_position, face_relaxed, space_relaxed):
				out.append(p)
				placed.append(p)
				found = true
				break
		if not found:
			var p2: Vector2 = _clamp_center_inside_boundary(base, 1.0)
			if _is_inside_map(p2):
				out.append(p2)
				placed.append(p2)
	return out


## 单点合法性检测（地图内 + 防脸刷）。
func is_position_valid(
	position: Vector2,
	player_position: Vector2,
	min_face_distance: float
) -> bool:
	if not _is_inside_map(position):
		return false
	return position.distance_to(player_position) >= min_face_distance


## 生成可用安全区中心列表。
func _collect_valid_zones(
	spawn_points: Array[Vector2],
	player_position: Vector2,
	min_face_distance: float,
	safe_zone_radius: float,
	face_adjust_range: float
) -> Array[Vector2]:
	var zones: Array[Vector2] = []
	for raw_point: Vector2 in spawn_points:
		var center: Vector2 = _clamp_center_inside_boundary(raw_point, safe_zone_radius)
		if not _is_circle_inside_map(center, safe_zone_radius):
			continue
		if center.distance_to(player_position) < (min_face_distance + safe_zone_radius):
			var adjusted: Dictionary = _find_adjusted_center(raw_point, player_position, min_face_distance, safe_zone_radius, face_adjust_range)
			if adjusted.get("ok", false):
				center = adjusted.get("center", center)
			else:
				continue
		if _is_safe_zone_valid(center, player_position, min_face_distance, safe_zone_radius):
			zones.append(center)
	if _debug_enabled:
		print(
			"[SpawnSolver] 候选点=%d, 可用安全区=%d, 安全半径=%.1f, 防脸距离=%.1f" %
			[spawn_points.size(), zones.size(), safe_zone_radius, min_face_distance]
		)
	return zones


## 当原始点不满足防脸刷时，在微调范围内寻找合规中心。
func _find_adjusted_center(
	origin: Vector2,
	player_position: Vector2,
	min_face_distance: float,
	safe_zone_radius: float,
	face_adjust_range: float
) -> Dictionary:
	var attempts: int = 18
	for _i: int in range(attempts):
		var candidate: Vector2 = _clamp_center_inside_boundary(origin + _random_point_in_circle(face_adjust_range), safe_zone_radius)
		if _is_safe_zone_valid(candidate, player_position, min_face_distance, safe_zone_radius):
			return {"ok": true, "center": candidate}
	return {"ok": false}


## 在多个安全区中分配怪物坐标，保证最小间距与单怪超时放弃。
func _allocate_positions(
	valid_zones: Array[Vector2],
	monster_count: int,
	player_position: Vector2,
	min_face_distance: float,
	min_monster_spacing: float,
	safe_zone_radius: float,
	spawn_timeout_seconds: float,
	seed_positions: Array[Vector2]
) -> Array[Vector2]:
	var allocated: Array[Vector2] = []
	var placed_all: Array[Vector2] = []
	placed_all.assign(seed_positions)

	for _index: int in range(monster_count):
		var deadline_msec: int = Time.get_ticks_msec() + int(maxf(0.001, spawn_timeout_seconds) * 1000.0)
		var found: bool = false
		var attempts: int = 0
		while Time.get_ticks_msec() <= deadline_msec and not found and attempts < _max_attempts_per_monster:
			attempts += 1
			var zone_idx: int = randi() % valid_zones.size()
			var zone_center: Vector2 = valid_zones[zone_idx]
			for _retry: int in range(_max_retries_per_attempt):
				var point: Vector2 = zone_center + _random_point_in_circle(safe_zone_radius)
				if _is_candidate_valid(point, placed_all, player_position, min_face_distance, min_monster_spacing):
					allocated.append(point)
					placed_all.append(point)
					found = true
					break
		if not found:
			# 单怪超时，直接放弃，避免流程卡死。
			continue
	return allocated


## 候选坐标合法性：地图边界、防脸刷、与已分配点间距。
func _is_candidate_valid(
	point: Vector2,
	placed_points: Array[Vector2],
	player_position: Vector2,
	min_face_distance: float,
	min_monster_spacing: float
) -> bool:
	if not _is_inside_map(point):
		return false
	if point.distance_to(player_position) < min_face_distance:
		return false
	for placed: Vector2 in placed_points:
		if point.distance_to(placed) < min_monster_spacing:
			return false
	return true


## 安全区合法性：整圆在地图内 + 满足防脸刷要求。
func _is_safe_zone_valid(center: Vector2, player_position: Vector2, min_face_distance: float, safe_zone_radius: float) -> bool:
	if center.distance_to(player_position) < (min_face_distance + safe_zone_radius):
		return false
	return _is_circle_inside_map(center, safe_zone_radius)


## 点是否落在边界矩形内。
func _is_inside_map(point: Vector2) -> bool:
	var rect: Rect2 = get_boundary_rect()
	return rect.size.x > 0.0 and rect.size.y > 0.0 and rect.has_point(point)


## 圆是否完整落在边界矩形内。
func _is_circle_inside_map(center: Vector2, radius: float) -> bool:
	var rect: Rect2 = get_boundary_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return false
	var min_point: Vector2 = center - Vector2(radius, radius)
	var max_point: Vector2 = center + Vector2(radius, radius)
	return rect.has_point(min_point) and rect.has_point(max_point)


## 将安全区中心夹紧到边界矩形内（考虑半径内缩）。
func _clamp_center_inside_boundary(center: Vector2, radius: float) -> Vector2:
	var rect: Rect2 = get_boundary_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return center
	var min_x: float = rect.position.x + radius
	var max_x: float = rect.position.x + rect.size.x - radius
	var min_y: float = rect.position.y + radius
	var max_y: float = rect.position.y + rect.size.y - radius
	if min_x > max_x or min_y > max_y:
		return center
	return Vector2(clampf(center.x, min_x, max_x), clampf(center.y, min_y, max_y))


## 圆内随机采样点（面积均匀分布）。
func _random_point_in_circle(radius: float) -> Vector2:
	var angle: float = randf() * TAU
	var dist: float = sqrt(randf()) * radius
	return Vector2(cos(angle), sin(angle)) * dist


## 重建边界矩形（优先级：手动边界 > MapBounds > 导航/地图推导 > 兜底矩形）。
func _rebuild_boundary_rect() -> void:
	_has_boundary = false
	if _manual_boundary_enabled and _manual_boundary_rect.size.x > 0.0 and _manual_boundary_rect.size.y > 0.0:
		_boundary_rect = _manual_boundary_rect
		_has_boundary = true
		if _debug_enabled:
			print("[SpawnSolver] 边界来源=Manual rect=%s" % [str(_boundary_rect)])
		return
	var points: Array[Vector2] = []
	if _bounds_node:
		_collect_boundary_points_from_bounds(_bounds_node, points)
		if not points.is_empty():
			_boundary_rect = _rect_from_points(points)
			_has_boundary = _boundary_rect.size.x > 0.0 and _boundary_rect.size.y > 0.0
			if _debug_enabled:
				print("[SpawnSolver] 边界来源=MapBounds rect=%s" % [str(_boundary_rect)])
			return
	if _map_node:
		_collect_boundary_points(_map_node, points)
	if points.is_empty() and _map_node:
		var fallback_pos: Vector2 = _map_node.global_position
		_boundary_rect = Rect2(fallback_pos - Vector2(640, 360), Vector2(1280, 720))
		_has_boundary = true
		if _debug_enabled:
			print("[SpawnSolver] 边界来源=Fallback rect=%s" % [str(_boundary_rect)])
		return
	_boundary_rect = _rect_from_points(points)
	_has_boundary = _boundary_rect.size.x > 0.0 and _boundary_rect.size.y > 0.0
	if _debug_enabled:
		print("[SpawnSolver] 边界来源=Map/Navigation rect=%s" % [str(_boundary_rect)])


## 从 MapBounds 的碰撞形状提取边界采样点。
func _collect_boundary_points_from_bounds(node: Node, out_points: Array[Vector2]) -> void:
	if node is CollisionShape2D:
		var cs: CollisionShape2D = node as CollisionShape2D
		if cs.shape is RectangleShape2D:
			var rect_shape: RectangleShape2D = cs.shape as RectangleShape2D
			var half: Vector2 = rect_shape.size * 0.5
			var local_corners: Array[Vector2] = [
				Vector2(-half.x, -half.y),
				Vector2(half.x, -half.y),
				Vector2(-half.x, half.y),
				Vector2(half.x, half.y)
			]
			for p: Vector2 in local_corners:
				out_points.append(cs.global_transform * p)
		elif cs.shape is CircleShape2D:
			var circle_shape: CircleShape2D = cs.shape as CircleShape2D
			var center: Vector2 = cs.global_position
			var radius: float = circle_shape.radius * maxf(absf(cs.global_scale.x), absf(cs.global_scale.y))
			out_points.append(center + Vector2(radius, 0))
			out_points.append(center + Vector2(-radius, 0))
			out_points.append(center + Vector2(0, radius))
			out_points.append(center + Vector2(0, -radius))

	for child: Node in node.get_children():
		_collect_boundary_points_from_bounds(child, out_points)


## 从导航区域或 TileMap 使用区域提取边界采样点。
func _collect_boundary_points(node: Node, out_points: Array[Vector2]) -> void:
	if node is NavigationRegion2D:
		var region: NavigationRegion2D = node as NavigationRegion2D
		var nav_polygon: NavigationPolygon = region.navigation_polygon
		if nav_polygon:
			for outline_idx: int in range(nav_polygon.get_outline_count()):
				var outline: PackedVector2Array = nav_polygon.get_outline(outline_idx)
				for local_point: Vector2 in outline:
					out_points.append(region.to_global(local_point))

	if node is TileMapLayer:
		var tile_map: TileMapLayer = node as TileMapLayer
		var used_rect: Rect2i = tile_map.get_used_rect()
		if not used_rect.has_area():
			pass
		else:
			var corners: Array[Vector2i] = [
				used_rect.position,
				Vector2i(used_rect.position.x + used_rect.size.x, used_rect.position.y),
				Vector2i(used_rect.position.x, used_rect.position.y + used_rect.size.y),
				used_rect.position + used_rect.size
			]
			for corner: Vector2i in corners:
				var local_corner: Vector2 = tile_map.map_to_local(corner)
				out_points.append(tile_map.to_global(local_corner))

	for child: Node in node.get_children():
		_collect_boundary_points(child, out_points)


## 由采样点计算最小包围矩形。
func _rect_from_points(points: Array[Vector2]) -> Rect2:
	if points.is_empty():
		return Rect2(0, 0, 0, 0)
	var min_x: float = points[0].x
	var max_x: float = points[0].x
	var min_y: float = points[0].y
	var max_y: float = points[0].y
	for point: Vector2 in points:
		min_x = minf(min_x, point.x)
		max_x = maxf(max_x, point.x)
		min_y = minf(min_y, point.y)
		max_y = maxf(max_y, point.y)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))
