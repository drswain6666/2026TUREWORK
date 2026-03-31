## 寻路组件：封装 [NavigationAgent2D]；代理挂在 [code]PhysicsCollision[/code] 下与碰撞锚点一致。
## 移动应用 [method Entity.get_physics_position].direction_to(下一路径点)。
class_name PathfindingComponent
extends Node2D

@export_group("Navigation Agent")
## 与实体碰撞半径大致一致；应不大于地图 NavigationPolygon 烘焙时的 agent_radius。
@export var navigation_agent_radius: float = 10.0
## 距当前路径点多远时切换下一段。
@export var path_desired_distance: float = 20.0
## 视为到达终点的距离阈值。
@export var target_desired_distance: float = 12.0

@export_group("Corner Lookahead")
## 敌人建议开启；英雄建议关闭（跟引擎拐点，避免与点击移动打架）。
@export var use_corner_lookahead: bool = true
## 跳过区半径 = path_desired_distance × 本值（越大越早切下一段）。
@export var corner_skip_multiplier: float = 2.0
## 仅 [code]enemy[/code] 组：额外跳过半径（贴导航边时尚未产生滑移时也生效）。
@export var corner_skip_extra_enemy: float = 32.0
## 仅敌人且本帧有滑移：再叠加的半径。
@export var corner_skip_extra_when_sliding: float = 28.0
## 单次 corner 跳过目标距原点上限 = skip_radius × 本值（防跳到终点穿墙）。
@export var corner_skip_max_dist_mult: float = 1.8

@export_group("Debug")
## 运行视口绘制导航路径（需每帧 [method get_next_path_position]）。
@export var debug_draw_navigation_path: bool = false
## 节流打印 [NavCorner]（排障后关闭）。
@export var debug_corner_trace: bool = false
@export var debug_corner_interval_ms: int = 200

## 内部导航代理
var agent: NavigationAgent2D
## 代理世界锚点（[NavigationAgent2D] 为 [Node]，无 [code]global_position[/code]）。
var _nav_origin_node: Node2D
static var _corner_trace_last_ms: Dictionary = {}

func _ready() -> void:
	agent = NavigationAgent2D.new()
	agent.radius = navigation_agent_radius
	agent.path_desired_distance = path_desired_distance
	agent.target_desired_distance = target_desired_distance
	agent.path_max_distance = 64.0
	agent.path_postprocessing = NavigationPathQueryParameters2D.PATH_POSTPROCESSING_CORRIDORFUNNEL
	var anchor: Node2D = null
	var owner_ent: Node = NodeUtils.get_first_parent_of_type(self, Entity)
	if owner_ent:
		var pc: Node = owner_ent.get_node_or_null("PhysicsCollision")
		if pc is CollisionShape2D:
			anchor = pc as Node2D
	if anchor:
		_nav_origin_node = anchor
		anchor.add_child(agent)
	else:
		_nav_origin_node = self
		add_child(agent)
	agent.debug_enabled = debug_draw_navigation_path


## 导航计算用的世界锚点：与代理挂载的 [Node2D] 一致（优先为脚底 [PhysicsCollision]）。
func get_navigation_origin_global() -> Vector2:
	if _nav_origin_node and is_instance_valid(_nav_origin_node):
		return _nav_origin_node.global_position
	return global_position


## 将世界坐标投影到当前 Agent 所用导航图上的最近可走点（点障碍时走到墙边等）。
func snap_target_to_navigation_map(world_pos: Vector2) -> Vector2:
	if not agent:
		return world_pos
	var nav_map: RID = agent.get_navigation_map()
	if not nav_map.is_valid():
		return world_pos
	return NavigationServer2D.map_get_closest_point(nav_map, world_pos)


func set_target_position(target_pos: Vector2) -> void:
	agent.target_position = snap_target_to_navigation_map(target_pos)


## 检查是否已到达目标点
func is_navigation_finished() -> bool:
	if not agent: return true
	return agent.is_navigation_finished()


## 检查目标是否可达
func is_target_reachable() -> bool:
	if not agent: return false
	return agent.is_target_reachable()


func _effective_skip_radius() -> float:
	var r: float = path_desired_distance * corner_skip_multiplier
	var owner_ent: CharacterBody2D = NodeUtils.get_first_parent_of_type(self, Entity) as CharacterBody2D
	if owner_ent and owner_ent.is_in_group("enemy"):
		r += corner_skip_extra_enemy
		if owner_ent.get_slide_collision_count() > 0:
			r += corner_skip_extra_when_sliding
	return r


func _corner_trace_allow() -> bool:
	var ent: Node = NodeUtils.get_first_parent_of_type(self, Entity)
	var key_str: String = String(ent.name) if ent else str(get_instance_id())
	var key: StringName = StringName(key_str)
	var now: int = Time.get_ticks_msec()
	var last: int = int(_corner_trace_last_ms.get(key, 0))
	if now - last < debug_corner_interval_ms:
		return false
	_corner_trace_last_ms[key] = now
	return true


func _corner_trace(reason: String, result: Vector2, extra: String = "", dbg_raw_next: Variant = null) -> void:
	if not debug_corner_trace or not agent:
		return
	if not _corner_trace_allow():
		return
	var owner_ent: CharacterBody2D = NodeUtils.get_first_parent_of_type(self, Entity) as CharacterBody2D
	var vel_len: float = 0.0
	var slide_n: int = 0
	if owner_ent:
		vel_len = owner_ent.velocity.length()
		slide_n = owner_ent.get_slide_collision_count()
	var path: PackedVector2Array = agent.get_current_navigation_path()
	var raw_next: Vector2
	if dbg_raw_next is Vector2:
		raw_next = dbg_raw_next as Vector2
	else:
		raw_next = agent.get_next_path_position()
	var dist_raw: float = get_navigation_origin_global().distance_to(raw_next)
	var skip_r: float = _effective_skip_radius()
	var owner_name: String = String(owner_ent.name) if owner_ent else "?"
	print("[NavCorner] %s | %s | result=%s raw_next=%s dist_raw=%.1f skip_r=%.1f path_sz=%d vel=%.1f slides=%d fin=%s reach=%s %s" % [
		owner_name,
		reason,
		result,
		raw_next,
		dist_raw,
		skip_r,
		path.size(),
		vel_len,
		slide_n,
		agent.is_navigation_finished(),
		agent.is_target_reachable(),
		extra,
	])


func get_next_path_position() -> Vector2:
	var origin: Vector2 = get_navigation_origin_global()
	var dist_to_target: float = origin.distance_to(agent.target_position)
	if dist_to_target < target_desired_distance:
		var r0: Vector2 = agent.target_position
		_corner_trace("near_final_target", r0, "", r0)
		return r0

	if not agent.is_target_reachable():
		if dist_to_target < 100.0:
			var r1: Vector2 = agent.target_position
			_corner_trace("unreachable_short", r1, "dist_tgt=%.1f" % dist_to_target, r1)
			return r1
		var r2: Vector2 = origin
		_corner_trace("unreachable_hold", r2, "dist_tgt=%.1f" % dist_to_target, origin)
		return r2

	var agent_next: Vector2 = agent.get_next_path_position()

	if use_corner_lookahead:
		var _ent_wedge: CharacterBody2D = NodeUtils.get_first_parent_of_type(self, Entity) as CharacterBody2D
		if _ent_wedge and _ent_wedge.get_slide_collision_count() > 1:
			_corner_trace("corner_suppressed_wedge", agent_next, "slides=%d" % _ent_wedge.get_slide_collision_count(), agent_next)
			return agent_next
		var path: PackedVector2Array = agent.get_current_navigation_path()
		if path.size() < 2:
			_corner_trace("agent_raw_next", agent_next, "", agent_next)
			return agent_next
		var raw_next: Vector2 = agent_next
		var skip_radius: float = _effective_skip_radius()
		var next_idx: int = _find_path_index(path, raw_next)
		var in_skip_zone: bool = origin.distance_squared_to(raw_next) < skip_radius * skip_radius
		if not in_skip_zone or next_idx < 0:
			_corner_trace("agent_raw_next", agent_next, "", agent_next)
			return agent_next
		var skip_idx: int = next_idx + 1
		const DUP_EPS2: float = 36.0
		while skip_idx < path.size() and path[skip_idx].distance_squared_to(raw_next) < DUP_EPS2:
			skip_idx += 1
		if skip_idx >= path.size():
			_corner_trace(
				"corner_skip_blocked",
				raw_next,
				"next_idx=%d path_sz=%d (重复点后无更远点)" % [next_idx, path.size()],
				raw_next
			)
			return raw_next
		var r3: Vector2 = path[skip_idx]
		var dist_to_skip: float = origin.distance_to(r3)
		var dist_seg: float = raw_next.distance_to(r3)
		var max_allowed: float = skip_radius * corner_skip_max_dist_mult
		if dist_to_skip > max_allowed or dist_seg > skip_radius:
			_corner_trace(
				"corner_skip_aborted",
				raw_next,
				"next_idx=%d skip_idx=%d dist_to_skip=%.1f max=%.1f dist_seg=%.1f" % [
					next_idx, skip_idx, dist_to_skip, max_allowed, dist_seg],
				raw_next
			)
			return raw_next
		var owner_cb: CharacterBody2D = NodeUtils.get_first_parent_of_type(self, Entity) as CharacterBody2D
		var slid: bool = owner_cb != null and owner_cb.get_slide_collision_count() > 0
		var boosted: bool = slid and owner_cb.is_in_group("enemy")
		_corner_trace(
			"corner_skip",
			r3,
			"next_idx=%d raw_dist=%.1f -> skip_to_idx=%d enemy_slide_extra=%s" % [
				next_idx, origin.distance_to(raw_next), skip_idx, boosted],
			raw_next
		)
		return r3

	_corner_trace("agent_raw_next", agent_next, "", agent_next)
	return agent_next


## 在路径数组里找与目标点最近的索引（用于定位 raw_next 在哪一段）。
func _find_path_index(path: PackedVector2Array, target: Vector2) -> int:
	var best_idx: int = -1
	var best_dsq: float = INF
	for i: int in path.size():
		var d: float = path[i].distance_squared_to(target)
		if d < best_dsq:
			best_dsq = d
			best_idx = i
	return best_idx
