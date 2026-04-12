## Level enemy runtime adapter.
##
## Main-chain ownership is LevelGateway/LevelArbiter/LevelCommandExecutor.
## This manager executes spawn/despawn commands and bridges scene nodes/signals.
class_name EnemyLevelManager
extends Node

signal wave_started(wave_index: int)
signal wave_ended(wave_index: int)
signal wave_timer_updated(wave_index: int, remaining_seconds: float)
signal enemy_defeated(entity: Node)
@warning_ignore("unused_signal")
signal next_wave_confirmation_requested(next_wave_index: int)
signal all_waves_finished()

enum ManagerState {
	IDLE,
	RUNNING,
	FINISHED,
}

@export var level_config: LevelConfig
@export var auto_start_first_wave: bool = true
@export var debug_spawn_logs: bool = false
@export var reload_level_config_on_start: bool = true
@export_group("Performance")
@export var max_alive_enemies: int = 100
@export var spawn_add_child_per_frame: int = 4
@export var spawn_solver_max_attempts_per_monster: int = 128
@export var spawn_solver_max_retries_per_attempt: int = 12

var _state: ManagerState = ManagerState.IDLE
var _spawn_timer: Timer = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _alive_enemy_cache: Array[Node] = []
## 与 [PlaySceneLevelSession] 中地图根节点元数据一致：为 true 时不按 [LevelConfig] 大矩形裁剪刷怪候选点（与关闭 [MapBounds] 外圈一致）。
const _META_SUPPRESS_PLAY_SCENE_MAP_BOUNDS: StringName = &"suppress_play_scene_map_bounds"
var _spawn_serial_counter: int = 0
var _current_wave_id: int = 0
var _level_elapsed: float = 0.0
var _auto_complete_triggered: bool = false
var _map_corruption: float = 0.0
var _last_spawn_position: Vector2 = Vector2.INF


func _ready() -> void:
	_rng.randomize()
	_spawn_timer = Timer.new()
	_spawn_timer.name = "SpawnIntervalTimer"
	_spawn_timer.one_shot = false
	_spawn_timer.timeout.connect(_on_spawn_timer_timeout)
	add_child(_spawn_timer)


func _process(delta: float) -> void:
	if _state != ManagerState.RUNNING or _spawn_timer == null:
		return
	wave_timer_updated.emit(_current_wave_id, _spawn_timer.time_left)
	if level_config and level_config.auto_complete_after_seconds > 0.0 and not _auto_complete_triggered:
		_level_elapsed += delta
		if _level_elapsed >= level_config.auto_complete_after_seconds:
			_complete_level_by_timeout()


func start_level() -> bool:
	_reload_level_config_if_needed()
	if not _prepare_runtime():
		return false
	_state = ManagerState.IDLE
	_spawn_serial_counter = 0
	_current_wave_id = 0
	_level_elapsed = 0.0
	_auto_complete_triggered = false
	_map_corruption = 0.0
	_alive_enemy_cache.clear()
	_last_spawn_position = Vector2.INF
	_emit_map_corruption()

	if _resolve_level_progression_runtime() == null:
		push_warning("[EnemyLevelManager] missing level progression runtime")
		return false

	if auto_start_first_wave:
		return _begin_spawning()
	return true


func stop_level() -> void:
	_state = ManagerState.FINISHED
	if _spawn_timer:
		_spawn_timer.stop()
	_clear_all_enemies()


## 与 [method _on_spawn_timer_timeout] 一致：下一波由 [LevelArbiter] 在 tick 中解析，经 [LevelGateway] 执行。
func confirm_start_next_wave() -> void:
	if _state != ManagerState.RUNNING:
		return
	if is_instance_valid(LevelGateway):
		if not LevelGateway.request_tick_level_enemy_runtime(self) and debug_spawn_logs:
			push_warning("[EnemyLevelManager] confirm_start_next_wave: tick not applied (rejected or failed)")
	else:
		push_warning("[EnemyLevelManager] confirm_start_next_wave: LevelGateway unavailable")


func get_state() -> ManagerState:
	return _state


func get_current_wave_index() -> int:
	return _current_wave_id


func get_spawn_timer_time_left() -> float:
	if _spawn_timer == null or _state != ManagerState.RUNNING:
		return 0.0
	return _spawn_timer.time_left


func get_map_corruption() -> float:
	return _map_corruption


func set_map_corruption_from_gateway(value: float) -> void:
	_map_corruption = maxf(0.0, value)


func get_alive_enemy_count_for_gateway() -> int:
	return _get_alive_enemy_count()


func get_max_alive_enemy_limit_for_gateway() -> int:
	return _get_max_alive_enemy_limit()


func execute_spawn_plan_from_gateway(wave_id: int, monster_spawn_queue: Array) -> Dictionary:
	if _state != ManagerState.RUNNING:
		return {"ok": false}
	if level_config == null:
		return {"ok": false}
	var normalized_queue: Array[Dictionary] = []
	for entry in monster_spawn_queue:
		if entry is Dictionary:
			normalized_queue.append(entry as Dictionary)
	normalized_queue = _clamp_spawn_queue_to_alive_cap(normalized_queue)
	_current_wave_id = wave_id
	wave_started.emit(_current_wave_id)
	if normalized_queue.is_empty():
		wave_ended.emit(_current_wave_id)
		return {"ok": true, "wave_id": _current_wave_id, "spawned_count": 0, "spawned_enemy_ids": []}

	var spawned_ids: Array[int] = _execute_spawn_queue_immediate(normalized_queue)
	wave_ended.emit(_current_wave_id)
	return {
		"ok": true,
		"wave_id": _current_wave_id,
		"spawned_count": spawned_ids.size(),
		"spawned_enemy_ids": spawned_ids,
	}


func execute_spawn_tick_from_gateway() -> Dictionary:
	# Compatibility entry for debug paths. Main chain computes plan in LevelArbiter.
	if is_instance_valid(LevelGateway):
		var ok: bool = LevelGateway.request_tick_level_enemy_runtime(self)
		return {"ok": ok, "wave_id": _current_wave_id, "spawned_count": 0, "spawned_enemy_ids": []}
	return {"ok": false}


func spawn_scripted_enemy(
	monster_type_id: int,
	world_position: Vector2,
	monster_level: int = 1,
	metadata: Dictionary = {}
) -> Node:
	var player: Node2D = get_tree().get_first_node_in_group("character") as Node2D
	var existing: Array[Vector2] = _collect_alive_enemy_world_positions()
	var min_face: float = 0.0
	var min_sp: float = 0.0
	if level_config != null:
		min_face = level_config.resolve_min_face_distance(null)
		min_sp = level_config.resolve_min_monster_spacing(null, null)
	else:
		min_face = 320.0
		min_sp = 80.0
	var resolved: Vector2 = _resolve_spawn_near(world_position, existing, player, min_face, min_sp)
	if not resolved.is_finite():
		if debug_spawn_logs:
			push_warning("[EnemyLevelManager] scripted spawn: no free slot near (%.1f, %.1f)" % [world_position.x, world_position.y])
		return null
	var spawned: Node = _spawn_enemy(monster_type_id, resolved, monster_level)
	if spawned == null:
		return null
	for key_variant in metadata.keys():
		spawned.set_meta(str(key_variant), metadata[key_variant])
	return spawned


func despawn_enemy(enemy_node: Node) -> void:
	if enemy_node == null or not is_instance_valid(enemy_node):
		return
	var c: float = _read_corruption_from_enemy_node(enemy_node)
	if c > 0.0:
		_map_corruption = maxf(0.0, _map_corruption - c)
		_emit_map_corruption()
	_remove_from_alive_cache(enemy_node)
	enemy_node.queue_free()


func handle_enemy_died_via_gateway(enemy_node: Node) -> bool:
	return _apply_enemy_died_state(enemy_node)


func clear_all_enemies_from_gateway() -> void:
	_clear_all_enemies()


func debug_set_map_corruption(value: float) -> void:
	_map_corruption = maxf(0.0, value)
	# Intentional debug bypass: must notify UI even when main chain normally emits via Gateway.
	if is_instance_valid(LevelEventBus):
		LevelEventBus.emit_map_corruption_changed(_map_corruption)


func debug_force_spawn_tick() -> void:
	_on_spawn_timer_timeout()


func _begin_spawning() -> bool:
	if level_config == null:
		return false
	_spawn_timer.wait_time = maxf(0.05, level_config.spawn_interval_seconds)
	_spawn_timer.start()
	_state = ManagerState.RUNNING
	wave_timer_updated.emit(0, _spawn_timer.wait_time)
	return true


func _reload_level_config_if_needed() -> void:
	if not reload_level_config_on_start:
		return
	if level_config == null or level_config.resource_path.is_empty():
		return
	var refreshed := ResourceLoader.load(level_config.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE) as LevelConfig
	if refreshed:
		level_config = refreshed


func _prepare_runtime() -> bool:
	if level_config == null:
		push_warning("[EnemyLevelManager] missing level config")
		return false
	if not level_config.is_valid_config():
		push_warning("[EnemyLevelManager] invalid level config")
		return false
	if not is_instance_valid(EnemyRepository) or not EnemyRepository.ensure_ready():
		push_warning("[EnemyLevelManager] EnemyRepository not ready")
		return false
	var play_scene: Node = get_parent()
	if play_scene == null:
		push_warning("[EnemyLevelManager] manager must be under PlayScene")
		return false
	return true


func _on_spawn_timer_timeout() -> void:
	if is_instance_valid(LevelGateway):
		if LevelGateway.request_tick_level_enemy_runtime(self):
			return
	if debug_spawn_logs:
		push_warning("[EnemyLevelManager] tick dropped: LevelGateway unavailable")


func _execute_spawn_queue_immediate(monster_spawn_queue: Array[Dictionary]) -> Array[int]:
	var spawned_ids: Array[int] = []
	var player: Node2D = get_tree().get_first_node_in_group("character") as Node2D
	if player == null:
		push_warning("[EnemyLevelManager] missing player node")
		return spawned_ids
	var spawn_points: Array[Vector2] = level_config.get_all_spawn_points()
	if spawn_points.is_empty():
		push_warning("[EnemyLevelManager] no spawn points in level config")
		return spawned_ids
	var existing_world: Array[Vector2] = _collect_alive_enemy_world_positions()
	var min_face_distance: float = level_config.resolve_min_face_distance(null)
	var min_spacing: float = level_config.resolve_min_monster_spacing(null, null)

	for spawn_data in monster_spawn_queue:
		var monster_type_id: int = int(spawn_data.get("monster_type_id", 0))
		var monster_level: int = int(spawn_data.get("monster_level", 1))
		var position: Vector2 = _pick_spawn_position(spawn_points, existing_world, player, min_face_distance, min_spacing)
		if not position.is_finite():
			continue
		var spawned: Node = _spawn_enemy(monster_type_id, position, monster_level)
		if spawned == null:
			continue
		spawned_ids.append(spawned.get_instance_id())
		existing_world.append(position)

	if debug_spawn_logs:
		print("[EnemyLevelManager][Spawn] wave_id=%d spawned=%d" % [_current_wave_id, spawned_ids.size()])
	return spawned_ids


func _spawn_player_probe(player: Node2D) -> Vector2:
	if player == null:
		return Vector2.ZERO
	if player is Entity:
		return (player as Entity).get_physics_position()
	return player.global_position


func _get_spawn_space_state() -> PhysicsDirectSpaceState2D:
	var p: Node = get_parent()
	while p != null:
		if p is Node2D:
			return (p as Node2D).get_world_2d().direct_space_state
		p = p.get_parent()
	return null


func _spawn_shape_query_radius(min_spacing: float) -> float:
	## 近似脚底碰撞占用；略小于半间距，便于在 min_spacing 约束下通过物理查询。
	return maxf(18.0, min_spacing * 0.48)


func _is_spawn_shape_clear(pos: Vector2, space: PhysicsDirectSpaceState2D, shape_radius: float) -> bool:
	if space == null:
		return true
	var circle := CircleShape2D.new()
	circle.radius = shape_radius
	var qp := PhysicsShapeQueryParameters2D.new()
	qp.shape = circle
	qp.transform = Transform2D(0.0, pos)
	qp.collision_mask = CollisionConfig.mask([
		CollisionConfig.LAYER_WORLD,
		CollisionConfig.LAYER_ENEMY,
		CollisionConfig.LAYER_FLYING,
		CollisionConfig.LAYER_CHARACTER,
	])
	qp.collide_with_bodies = true
	qp.collide_with_areas = false
	var hits: Array = space.intersect_shape(qp, 16)
	return hits.is_empty()


func _map_suppresses_play_scene_playable_rect() -> bool:
	var play_root: Node = get_parent()
	if play_root == null:
		return false
	var map_n: Node = play_root.get_node_or_null("Map")
	if map_n == null:
		return false
	return map_n.has_meta(_META_SUPPRESS_PLAY_SCENE_MAP_BOUNDS) and bool(
		map_n.get_meta(_META_SUPPRESS_PLAY_SCENE_MAP_BOUNDS, false)
	)


func _is_spawn_position_acceptable(
	pos: Vector2,
	existing_world: Array[Vector2],
	player: Node2D,
	min_face_distance: float,
	min_spacing: float,
	space: PhysicsDirectSpaceState2D,
	shape_radius: float
) -> bool:
	var face_d: float = maxf(0.0, min_face_distance)
	var sp: float = maxf(0.0, min_spacing)
	if player != null and pos.distance_to(_spawn_player_probe(player)) < face_d:
		return false
	for p in existing_world:
		if pos.distance_to(p) < sp:
			return false
	if _last_spawn_position.is_finite() and _last_spawn_position.distance_to(pos) < maxf(1.0, sp):
		return false
	if not _is_spawn_shape_clear(pos, space, shape_radius):
		return false
	if level_config != null and not _map_suppresses_play_scene_playable_rect():
		var rect: Rect2 = level_config.get_playable_area_rect()
		if rect.size.x > 1.0 and rect.size.y > 1.0:
			var margin: float = minf(shape_radius, 0.24 * minf(rect.size.x, rect.size.y))
			var inner: Rect2 = rect.grow(-margin)
			if inner.size.x > 0.0 and inner.size.y > 0.0 and not inner.has_point(pos):
				return false
	return true


func _spiral_offsets(ring_stride: float, max_rings: int, angles_per_ring: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for ring: int in range(1, max_rings + 1):
		var r: float = ring_stride * float(ring)
		for a: int in range(angles_per_ring):
			var ang: float = (TAU / float(angles_per_ring)) * float(a)
			out.append(Vector2(cos(ang), sin(ang)) * r)
	return out


func _pick_spawn_position(
	spawn_points: Array[Vector2],
	existing_world: Array[Vector2],
	player: Node2D,
	min_face_distance: float,
	min_spacing: float
) -> Vector2:
	if spawn_points.is_empty():
		return Vector2.INF
	var space: PhysicsDirectSpaceState2D = _get_spawn_space_state()
	var shape_r: float = _spawn_shape_query_radius(min_spacing)
	var face_d: float = maxf(0.0, min_face_distance)
	var sp: float = maxf(0.0, min_spacing)
	var ring_stride: float = maxf(6.0, sp * 0.35)
	var angles_per_ring: int = 12
	var spiral: Array[Vector2] = _spiral_offsets(ring_stride, spawn_solver_max_retries_per_attempt, angles_per_ring)

	var random_tries: int = maxi(8, spawn_solver_max_attempts_per_monster >> 1)
	for _t in range(random_tries):
		var idx: int = _rng.randi_range(0, spawn_points.size() - 1)
		var base: Vector2 = spawn_points[idx]
		if _is_spawn_position_acceptable(base, existing_world, player, face_d, sp, space, shape_r):
			return base
		var jitter: Vector2 = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
		if jitter.length_squared() < 0.0001:
			jitter = Vector2.RIGHT
		var pos_j: Vector2 = base + jitter.normalized() * _rng.randf_range(ring_stride * 0.25, ring_stride * 2.5)
		if _is_spawn_position_acceptable(pos_j, existing_world, player, face_d, sp, space, shape_r):
			return pos_j

	var order: Array[int] = []
	for i: int in range(spawn_points.size()):
		order.append(i)
	for i: int in range(order.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp

	var budget: int = maxi(0, spawn_solver_max_attempts_per_monster)
	for si in range(order.size()):
		if budget <= 0:
			break
		var base: Vector2 = spawn_points[order[si]]
		if _is_spawn_position_acceptable(base, existing_world, player, face_d, sp, space, shape_r):
			return base
		budget -= 1
		for off: Vector2 in spiral:
			if budget <= 0:
				break
			budget -= 1
			var pos_s: Vector2 = base + off
			if _is_spawn_position_acceptable(pos_s, existing_world, player, face_d, sp, space, shape_r):
				return pos_s

	if debug_spawn_logs:
		push_warning("[EnemyLevelManager] no spawn slot found (wave_id=%d)" % _current_wave_id)
	return Vector2.INF


func _resolve_spawn_near(
	desired: Vector2,
	existing_world: Array[Vector2],
	player: Node2D,
	min_face_distance: float,
	min_spacing: float
) -> Vector2:
	var space: PhysicsDirectSpaceState2D = _get_spawn_space_state()
	var shape_r: float = _spawn_shape_query_radius(min_spacing)
	var face_d: float = maxf(0.0, min_face_distance)
	var sp: float = maxf(0.0, min_spacing)
	var ring_stride: float = maxf(6.0, sp * 0.35)
	var spiral: Array[Vector2] = _spiral_offsets(ring_stride, spawn_solver_max_retries_per_attempt, 16)

	if _is_spawn_position_acceptable(desired, existing_world, player, face_d, sp, space, shape_r):
		return desired

	var budget: int = maxi(spiral.size(), spawn_solver_max_attempts_per_monster)
	for off: Vector2 in spiral:
		if budget <= 0:
			break
		budget -= 1
		var pos: Vector2 = desired + off
		if _is_spawn_position_acceptable(pos, existing_world, player, face_d, sp, space, shape_r):
			return pos

	for _t in range(maxi(16, spawn_solver_max_attempts_per_monster >> 1)):
		var ang: float = _rng.randf() * TAU
		var dist: float = _rng.randf_range(ring_stride * 0.5, ring_stride * float(spawn_solver_max_retries_per_attempt + 2))
		var pos_r: Vector2 = desired + Vector2(cos(ang), sin(ang)) * dist
		if _is_spawn_position_acceptable(pos_r, existing_world, player, face_d, sp, space, shape_r):
			return pos_r

	return Vector2.INF


func _spawn_enemy(enemy_type_id: int, spawn_position: Vector2, monster_level: int = 1) -> Node:
	var scene: PackedScene = null
	if is_instance_valid(EnemyRepository):
		scene = EnemyRepository.get_enemy_scene(enemy_type_id, monster_level)
	if scene == null:
		push_warning("[EnemyLevelManager] missing monster scene for id+level: %d:%d" % [enemy_type_id, monster_level])
		return null

	var instance: Node = scene.instantiate()
	if instance == null:
		return null

	var spawn_root: Node = _get_spawn_root()
	if instance is Node2D and spawn_root is Node2D:
		var node2d := instance as Node2D
		var root2d := spawn_root as Node2D
		node2d.position = root2d.to_local(spawn_position)

	instance.set_meta("wave_spawn_serial", _spawn_serial_counter)
	_spawn_serial_counter += 1
	if monster_level > 0:
		instance.set_meta("spawn_level_override", monster_level)
	spawn_root.add_child(instance)
	_alive_enemy_cache.append(instance)

	var corruption: float = _read_corruption_from_enemy_node(instance)
	if corruption > 0.0:
		_map_corruption += corruption
		_emit_map_corruption()

	if instance is Entity:
		var ent := instance as Entity
		if not ent.died.is_connected(_on_enemy_died):
			ent.died.connect(_on_enemy_died)
		ent.velocity = Vector2.ZERO
		ent.knockback_velocity = Vector2.ZERO
	if instance is Node2D:
		var node2d_inst := instance as Node2D
		node2d_inst.global_position = spawn_position
		_last_spawn_position = spawn_position
	return instance


func _on_enemy_died(entity: Node) -> void:
	if entity == null or not is_instance_valid(entity):
		return
	if is_instance_valid(LevelGateway):
		var accepted: bool = LevelGateway.report_level_enemy_died(self, entity)
		if accepted:
			return
		push_warning(
			"[EnemyLevelManager] LevelGateway rejected enemy death report; local death/corruption state not applied."
		)
		return
	_apply_enemy_died_state(entity)


func _apply_enemy_died_state(entity: Node) -> bool:
	if entity == null or not is_instance_valid(entity):
		return false
	enemy_defeated.emit(entity)
	var c: float = _read_corruption_from_enemy_node(entity)
	if c > 0.0:
		_map_corruption = maxf(0.0, _map_corruption - c)
		_emit_map_corruption()
	_remove_from_alive_cache(entity)
	return true


func _read_corruption_from_enemy_node(node: Node) -> float:
	if node is Enemy:
		var stats: EnemyStats = (node as Enemy).enemy_stats
		if stats != null:
			return maxf(0.0, stats.corruption_value)
	return 0.0


func _remove_from_alive_cache(entity: Node) -> void:
	var idx: int = _alive_enemy_cache.find(entity)
	if idx >= 0:
		_alive_enemy_cache.remove_at(idx)


func _emit_map_corruption() -> void:
	# When LevelGateway is active, facts are emitted from LevelGateway._submit_intent after commands.
	if is_instance_valid(LevelGateway):
		return
	if is_instance_valid(LevelEventBus):
		LevelEventBus.emit_map_corruption_changed(_map_corruption)


func _has_reached_alive_enemy_cap() -> bool:
	var alive_cap: int = _get_max_alive_enemy_limit()
	if alive_cap <= 0:
		return false
	return _get_alive_enemy_count() >= alive_cap


func _clamp_spawn_queue_to_alive_cap(monster_spawn_queue: Array[Dictionary]) -> Array[Dictionary]:
	var alive_cap: int = _get_max_alive_enemy_limit()
	if alive_cap <= 0 or monster_spawn_queue.is_empty():
		return monster_spawn_queue
	var remaining_capacity: int = alive_cap - _get_alive_enemy_count()
	if remaining_capacity <= 0:
		return []
	if monster_spawn_queue.size() <= remaining_capacity:
		return monster_spawn_queue
	var trimmed: Array[Dictionary] = []
	for i in range(remaining_capacity):
		trimmed.append(monster_spawn_queue[i])
	return trimmed


func _get_max_alive_enemy_limit() -> int:
	if level_config != null and level_config.has_method("resolve_max_alive_enemies"):
		return int(level_config.resolve_max_alive_enemies())
	return max_alive_enemies


func _get_alive_enemy_count() -> int:
	return _get_alive_enemies_sorted().size()


func _get_alive_enemies_sorted() -> Array[Node]:
	_prune_alive_enemy_cache()
	if _alive_enemy_cache.is_empty():
		_rebuild_alive_enemy_cache_from_group()
	return _alive_enemy_cache


func _collect_alive_enemy_world_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for node in _get_alive_enemies_sorted():
		if node is Node2D:
			out.append((node as Node2D).global_position)
	return out


func _prune_alive_enemy_cache() -> void:
	var kept: Array[Node] = []
	for node in _alive_enemy_cache:
		if not is_instance_valid(node):
			continue
		if "is_dead" in node and node.is_dead:
			continue
		kept.append(node)
	_alive_enemy_cache = kept


func _rebuild_alive_enemy_cache_from_group() -> void:
	var enemies: Array[Node] = []
	for node in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(node):
			continue
		if "is_dead" in node and node.is_dead:
			continue
		enemies.append(node)
	enemies.sort_custom(_sort_enemy_by_spawn_serial)
	_alive_enemy_cache = enemies


func _sort_enemy_by_spawn_serial(a: Node, b: Node) -> bool:
	var a_serial: int = int(a.get_meta("wave_spawn_serial", -1))
	var b_serial: int = int(b.get_meta("wave_spawn_serial", -1))
	if a_serial == b_serial:
		return a.get_instance_id() < b.get_instance_id()
	return a_serial < b_serial


func _clear_all_enemies() -> void:
	for node in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(node):
			continue
		var c: float = _read_corruption_from_enemy_node(node)
		if c > 0.0:
			_map_corruption = maxf(0.0, _map_corruption - c)
		node.queue_free()
	_alive_enemy_cache.clear()
	_emit_map_corruption()


func _complete_level_by_timeout() -> void:
	if _state != ManagerState.RUNNING:
		return
	_auto_complete_triggered = true
	_state = ManagerState.FINISHED
	if _spawn_timer:
		_spawn_timer.stop()
	if is_instance_valid(LevelGateway):
		if not LevelGateway.request_clear_level_enemies(self):
			push_warning(
				"[EnemyLevelManager] auto-complete: LevelGateway.request_clear_level_enemies rejected; enemies may remain."
			)
	else:
		_clear_all_enemies()
	all_waves_finished.emit()


func _get_spawn_root() -> Node:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return self
	var entity_layer: Node = parent_node.get_node_or_null("EntityLayer")
	if entity_layer != null:
		return entity_layer
	return parent_node


func _resolve_level_progression_runtime() -> LevelProgressionRuntime:
	if not is_instance_valid(LevelGateway):
		return null
	return LevelGateway.get_level_progression()
