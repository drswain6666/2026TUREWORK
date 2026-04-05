## 敌人关卡管理器：按关卡间隔刷新，据进度与感染度选条件波次，从怪物池抽取并刷怪。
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
@export_group("性能")
@export var max_alive_enemies: int = 100
@export var spawn_add_child_per_frame: int = 4
@export var spawn_solver_max_attempts_per_monster: int = 128
@export var spawn_solver_max_retries_per_attempt: int = 12

const ENEMY_STATS_DIR: String = "res://resources/stats/enemies"

var _state: ManagerState = ManagerState.IDLE
var _enemy_scene_map: Dictionary = {}
var _spawn_serial_counter: int = 0
var _last_spawn_position: Vector2 = Vector2.INF
var _spawn_solver: SpawnPositionSolver = null
var _warning_renderer: SpawnWarningRenderer = null
var _alive_enemy_cache: Array[Node] = []
var _spawn_timer: Timer = null
var _map_corruption: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _level_progression: LevelProgressionRuntime = null
var _current_wave_id: int = 0
var _level_elapsed: float = 0.0
var _auto_complete_triggered: bool = false


func _ready() -> void:
	_rng.randomize()
	_spawn_solver = SpawnPositionSolver.new()
	_spawn_solver.name = "SpawnPositionSolver"
	add_child(_spawn_solver)
	_spawn_solver.set_debug_enabled(debug_spawn_logs)
	_spawn_solver.set_budget_config(spawn_solver_max_attempts_per_monster, spawn_solver_max_retries_per_attempt)

	_warning_renderer = SpawnWarningRenderer.new()
	_warning_renderer.name = "SpawnWarningRenderer"
	_warning_renderer.top_level = true
	add_child(_warning_renderer)

	_spawn_timer = Timer.new()
	_spawn_timer.name = "SpawnIntervalTimer"
	_spawn_timer.one_shot = false
	_spawn_timer.timeout.connect(_on_spawn_timer_timeout)
	add_child(_spawn_timer)


func _process(delta: float) -> void:
	if _state != ManagerState.RUNNING or _spawn_timer == null:
		return
	var remaining: float = _spawn_timer.time_left
	wave_timer_updated.emit(_current_wave_id, remaining)
	if level_config and level_config.auto_complete_after_seconds > 0.0 and not _auto_complete_triggered:
		_level_elapsed += delta
		if _level_elapsed >= level_config.auto_complete_after_seconds:
			_complete_level_by_timeout()


func _complete_level_by_timeout() -> void:
	if _state != ManagerState.RUNNING:
		return
	_auto_complete_triggered = true
	_state = ManagerState.FINISHED
	if _spawn_timer:
		_spawn_timer.stop()
	_clear_all_enemies()
	all_waves_finished.emit()


## 注入关卡进度（可选；未注入时使用内部默认实例）
func set_level_progression(progression: LevelProgressionRuntime) -> void:
	if progression:
		_level_progression = progression


func get_map_corruption() -> float:
	return _map_corruption


func start_level() -> bool:
	_reload_level_config_if_needed()
	if not _prepare_runtime():
		return false
	_state = ManagerState.IDLE
	_spawn_serial_counter = 0
	_last_spawn_position = Vector2.INF
	_alive_enemy_cache.clear()
	_map_corruption = 0.0
	_emit_map_corruption()
	_current_wave_id = 0
	_level_elapsed = 0.0
	_auto_complete_triggered = false

	if _level_progression == null:
		_level_progression = LevelProgressionRuntime.new()

	if auto_start_first_wave:
		return _begin_spawning()
	return true


func _begin_spawning() -> bool:
	if not level_config:
		return false
	_spawn_timer.wait_time = maxf(0.05, level_config.spawn_interval_seconds)
	_spawn_timer.start()
	_state = ManagerState.RUNNING
	wave_timer_updated.emit(0, _spawn_timer.wait_time)
	return true


func _reload_level_config_if_needed() -> void:
	if not reload_level_config_on_start:
		return
	if not level_config or level_config.resource_path.is_empty():
		return
	var refreshed := ResourceLoader.load(
		level_config.resource_path,
		"",
		ResourceLoader.CACHE_MODE_REPLACE
	) as LevelConfig
	if refreshed:
		level_config = refreshed


func confirm_start_next_wave() -> void:
	pass


func get_state() -> ManagerState:
	return _state


func get_current_wave_index() -> int:
	return _current_wave_id


func get_spawn_timer_time_left() -> float:
	if _spawn_timer == null or _state != ManagerState.RUNNING:
		return 0.0
	return _spawn_timer.time_left


func _prepare_runtime() -> bool:
	if not level_config:
		push_warning("[EnemyLevelManager] 缺少 level_config")
		return false
	if not level_config.is_valid_config():
		push_warning("[EnemyLevelManager] level_config 非法")
		return false
	_enemy_scene_map = _build_enemy_scene_map_from_monster_table()
	if _enemy_scene_map.is_empty():
		push_warning("[EnemyLevelManager] 怪物表映射为空")
		return false

	var play_scene: Node = get_parent()
	if not play_scene:
		push_warning("[EnemyLevelManager] 管理器必须挂在 PlayScene 下")
		return false

	var map_node: Node2D = play_scene.get_node_or_null("Map") as Node2D
	if not map_node:
		push_warning("[EnemyLevelManager] 未找到 Map 节点")
		return false
	var bounds_node: Node2D = play_scene.get_node_or_null("MapBounds") as Node2D
	_spawn_solver.setup(map_node, bounds_node)
	_spawn_solver.set_manual_boundary(true, level_config.get_playable_area_rect())
	return true


func _build_enemy_scene_map_from_monster_table() -> Dictionary:
	var map: Dictionary = {}
	var dir := DirAccess.open(ENEMY_STATS_DIR)
	if dir == null:
		push_warning("[EnemyLevelManager] 敌人 stats 目录不存在: %s" % ENEMY_STATS_DIR)
		return map

	dir.list_dir_begin()
	var entry_name := dir.get_next()
	while entry_name != "":
		if entry_name.begins_with(".") or dir.current_is_dir() or not entry_name.ends_with(".tres"):
			entry_name = dir.get_next()
			continue
		var full_path := "%s/%s" % [ENEMY_STATS_DIR, entry_name]
		var resource := load(full_path)
		var stats := resource as EnemyStats
		if stats == null:
			entry_name = dir.get_next()
			continue
		if stats.monster_id <= 0:
			entry_name = dir.get_next()
			continue
		if stats.enemy_scene_path.is_empty():
			entry_name = dir.get_next()
			continue
		var enemy_scene := load(stats.enemy_scene_path) as PackedScene
		if enemy_scene == null:
			entry_name = dir.get_next()
			continue
		var monster_level: int = maxi(1, int(stats.monster_level))
		if not map.has(stats.monster_id):
			map[stats.monster_id] = {}
		var level_map: Dictionary = map[stats.monster_id]
		if level_map.has(monster_level):
			entry_name = dir.get_next()
			continue
		level_map[monster_level] = enemy_scene
		map[stats.monster_id] = level_map
		entry_name = dir.get_next()
	dir.list_dir_end()
	return map


func _on_spawn_timer_timeout() -> void:
	if _state != ManagerState.RUNNING:
		return
	if not level_config or _level_progression == null:
		return
	if _has_reached_alive_enemy_cap():
		return

	var progress: float = _level_progression.get_progress()
	var wave: WaveConditionConfig = level_config.select_matching_wave(progress, _map_corruption)
	if wave == null:
		if debug_spawn_logs:
			push_warning("[EnemyLevelManager] 无匹配条件波次 progress=%s corruption=%s" % [str(progress), str(_map_corruption)])
		return

	_current_wave_id = wave.wave_id
	wave_started.emit(_current_wave_id)

	var monster_spawn_queue: Array[Dictionary] = []
	var pool_cfg := wave.pool as MonsterPoolConfig
	if pool_cfg == null:
		return
	for _d: int in range(maxi(1, wave.draw_count)):
		var grp: MonsterGroupConfig = pool_cfg.draw_monster_group(_rng)
		if grp == null:
			continue
		for er: Resource in grp.entries:
			var entry := er as MonsterGroupEntryConfig
			if entry == null:
				continue
			for _i: int in range(maxi(0, entry.spawn_count)):
				monster_spawn_queue.append({
					"monster_type_id": entry.monster_type_id,
					"monster_level": entry.monster_level,
				})

	monster_spawn_queue = _clamp_spawn_queue_to_alive_cap(monster_spawn_queue)

	if monster_spawn_queue.is_empty():
		wave_ended.emit(_current_wave_id)
		return

	await _execute_spawn_queue(monster_spawn_queue)
	wave_ended.emit(_current_wave_id)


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
	for i: int in range(remaining_capacity):
		trimmed.append(monster_spawn_queue[i])
	return trimmed


func _get_max_alive_enemy_limit() -> int:
	if level_config != null and level_config.has_method("resolve_max_alive_enemies"):
		return int(level_config.resolve_max_alive_enemies())
	return max_alive_enemies


func _execute_spawn_queue(monster_spawn_queue: Array[Dictionary]) -> void:
	var min_face_distance: float = level_config.resolve_min_face_distance(null)
	var min_spacing: float = level_config.resolve_min_monster_spacing(null, null)
	var safe_radius: float = level_config.resolve_safe_zone_radius(null, null)
	var adjust_range: float = level_config.resolve_face_adjust_range(null, null)
	var warning_seconds: float = level_config.global_spawn_warning_seconds
	var timeout_seconds: float = level_config.global_spawn_timeout_seconds

	var player: Node2D = get_tree().get_first_node_in_group("character") as Node2D
	if not player:
		push_warning("[EnemyLevelManager] 未找到玩家，跳过刷新")
		return

	var spawn_points: Array[Vector2] = level_config.get_all_spawn_points()
	if spawn_points.is_empty():
		push_warning("[EnemyLevelManager] 未配置手动刷怪点")
		return

	var existing_world: Array[Vector2] = _collect_alive_enemy_world_positions()

	var positions: Array[Vector2] = _spawn_solver.find_spawn_positions(
		spawn_points,
		monster_spawn_queue.size(),
		player.global_position,
		min_face_distance,
		min_spacing,
		safe_radius,
		adjust_range,
		timeout_seconds,
		existing_world
	)
	if positions.is_empty():
		if debug_spawn_logs:
			push_warning("[EnemyLevelManager] 无可用坐标")
		return

	if positions.size() < monster_spawn_queue.size():
		monster_spawn_queue.resize(positions.size())

	var final_positions: Array[Vector2] = _avoid_repeat_with_last_position(
		positions,
		spawn_points,
		player.global_position,
		min_face_distance,
		min_spacing,
		safe_radius,
		adjust_range,
		timeout_seconds
	)
	if final_positions.size() < monster_spawn_queue.size():
		monster_spawn_queue.resize(final_positions.size())
	if final_positions.is_empty():
		return

	var resolved_positions: Array[Vector2] = []
	resolved_positions.assign(final_positions)

	await _warning_renderer.show_warning(resolved_positions, warning_seconds)
	if _state != ManagerState.RUNNING:
		return

	for i: int in range(monster_spawn_queue.size()):
		var spawn_data: Dictionary = monster_spawn_queue[i]
		var monster_type_id: int = int(spawn_data.get("monster_type_id", 0))
		var monster_level: int = int(spawn_data.get("monster_level", 1))
		_spawn_enemy(monster_type_id, resolved_positions[i], monster_level)
		if spawn_add_child_per_frame > 0:
			var done: int = i + 1
			if done % spawn_add_child_per_frame == 0 and done < monster_spawn_queue.size():
				await get_tree().process_frame
				if _state != ManagerState.RUNNING:
					return

	if debug_spawn_logs:
		print("[EnemyLevelManager][Spawn] wave_id=%d 生成=%d" % [_current_wave_id, monster_spawn_queue.size()])


func _spawn_enemy(enemy_type_id: int, spawn_position: Vector2, monster_level: int = 1) -> Node:
	var scene: PackedScene = null
	var level_map_variant = _enemy_scene_map.get(enemy_type_id, {})
	if typeof(level_map_variant) == TYPE_DICTIONARY:
		var level_map: Dictionary = level_map_variant
		scene = level_map.get(monster_level, null) as PackedScene
		if scene == null:
			scene = level_map.get(1, null) as PackedScene
	if not scene:
		push_warning("[EnemyLevelManager] missing monster scene for id+level: %d:%d" % [enemy_type_id, monster_level])
		return null
	var instance: Node = scene.instantiate()
	if not instance:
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

	if instance is Node2D:
		var node2d := instance as Node2D
		node2d.global_position = spawn_position
		_last_spawn_position = node2d.global_position
	return instance


## Scripted spawn entry for task runtime: spawns one enemy at world position.
func spawn_scripted_enemy(
	monster_type_id: int,
	world_position: Vector2,
	monster_level: int = 1,
	metadata: Dictionary = {}
) -> Node:
	var spawned: Node = _spawn_enemy(monster_type_id, world_position, monster_level)
	if spawned == null:
		return null
	for key_variant in metadata.keys():
		var key: String = str(key_variant)
		spawned.set_meta(key, metadata[key_variant])
	return spawned


## Scripted cleanup entry for task runtime.
func despawn_enemy(enemy_node: Node) -> void:
	if enemy_node == null or not is_instance_valid(enemy_node):
		return
	var c: float = _read_corruption_from_enemy_node(enemy_node)
	if c > 0.0:
		_map_corruption = maxf(0.0, _map_corruption - c)
		_emit_map_corruption()
	_remove_from_alive_cache(enemy_node)
	enemy_node.queue_free()


func _read_corruption_from_enemy_node(node: Node) -> float:
	if node is Enemy:
		var es: EnemyStats = (node as Enemy).enemy_stats
		if es:
			return maxf(0.0, es.corruption_value)
	return 0.0


func _on_enemy_died(entity: Node) -> void:
	if not is_instance_valid(entity):
		return
	enemy_defeated.emit(entity)
	var c: float = _read_corruption_from_enemy_node(entity)
	if c > 0.0:
		_map_corruption = maxf(0.0, _map_corruption - c)
		_emit_map_corruption()
	_remove_from_alive_cache(entity)


func _remove_from_alive_cache(entity: Node) -> void:
	var idx: int = _alive_enemy_cache.find(entity)
	if idx >= 0:
		_alive_enemy_cache.remove_at(idx)


func _emit_map_corruption() -> void:
	ProgressionEventBus.emit_map_corruption_changed(_map_corruption)


func _enforce_screen_limit_before_spawn(pending_spawn_count: int) -> void:
	var limit: int = level_config.resolve_wave_screen_limit(null)
	var alive_enemies: Array[Node] = _get_alive_enemies_sorted()
	var current_count: int = alive_enemies.size()
	var need_destroy: int = current_count + pending_spawn_count - limit
	if need_destroy <= 0:
		return
	need_destroy = mini(need_destroy, alive_enemies.size())
	for i: int in range(need_destroy):
		var enemy: Node = alive_enemies[i]
		if is_instance_valid(enemy):
			var c: float = _read_corruption_from_enemy_node(enemy)
			if c > 0.0:
				_map_corruption = maxf(0.0, _map_corruption - c)
			enemy.queue_free()
		if not _alive_enemy_cache.is_empty():
			_alive_enemy_cache.remove_at(0)
	if need_destroy > 0:
		_emit_map_corruption()


func _get_alive_enemies_sorted() -> Array[Node]:
	_prune_alive_enemy_cache()
	if _alive_enemy_cache.is_empty():
		_rebuild_alive_enemy_cache_from_group()
	return _alive_enemy_cache


func _collect_alive_enemy_world_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for node: Node in _get_alive_enemies_sorted():
		if node is Node2D:
			out.append((node as Node2D).global_position)
	return out


func _get_alive_enemy_count() -> int:
	return _get_alive_enemies_sorted().size()


func _sort_enemy_by_spawn_serial(a: Node, b: Node) -> bool:
	var a_serial: int = int(a.get_meta("wave_spawn_serial", -1))
	var b_serial: int = int(b.get_meta("wave_spawn_serial", -1))
	if a_serial == b_serial:
		return a.get_instance_id() < b.get_instance_id()
	return a_serial < b_serial


func _clear_all_enemies() -> void:
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(node):
			var c: float = _read_corruption_from_enemy_node(node)
			if c > 0.0:
				_map_corruption = maxf(0.0, _map_corruption - c)
			node.queue_free()
	_alive_enemy_cache.clear()
	_emit_map_corruption()


func _finish_all_waves() -> void:
	_state = ManagerState.FINISHED
	if _spawn_timer:
		_spawn_timer.stop()
	all_waves_finished.emit()


func _avoid_repeat_with_last_position(
	positions: Array[Vector2],
	spawn_points: Array[Vector2],
	player_position: Vector2,
	min_face_distance: float,
	min_spacing: float,
	safe_radius: float,
	adjust_range: float,
	timeout_seconds: float
) -> Array[Vector2]:
	if positions.is_empty():
		return positions
	if not _last_spawn_position.is_finite():
		return positions

	var result: Array[Vector2] = []
	for pos: Vector2 in positions:
		result.append(pos)

	var first_pos: Vector2 = result[0]
	if first_pos.distance_to(_last_spawn_position) >= maxf(1.0, min_spacing):
		return result

	var existing_points: Array[Vector2] = _collect_alive_enemy_world_positions()
	existing_points.append(_last_spawn_position)
	for i: int in range(1, result.size()):
		existing_points.append(result[i])

	var replacement: Array[Vector2] = _spawn_solver.find_spawn_positions(
		spawn_points,
		1,
		player_position,
		min_face_distance,
		min_spacing,
		safe_radius,
		adjust_range,
		timeout_seconds,
		existing_points
	)
	if not replacement.is_empty():
		result[0] = replacement[0]
	return result


func _get_spawn_root() -> Node:
	var parent_node: Node = get_parent()
	if not parent_node:
		return self
	var entity_layer: Node = parent_node.get_node_or_null("EntityLayer")
	if entity_layer:
		return entity_layer
	return parent_node


func _prune_alive_enemy_cache() -> void:
	var kept: Array[Node] = []
	for node: Node in _alive_enemy_cache:
		if not is_instance_valid(node):
			continue
		if "is_dead" in node and node.is_dead:
			continue
		kept.append(node)
	_alive_enemy_cache = kept


func _rebuild_alive_enemy_cache_from_group() -> void:
	var enemies: Array[Node] = []
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(node):
			continue
		if "is_dead" in node and node.is_dead:
			continue
		enemies.append(node)
	enemies.sort_custom(_sort_enemy_by_spawn_serial)
	_alive_enemy_cache = enemies


## 调试：直接设地图感染度并广播（不重算场上怪，用于快速验证条件波次区间）
func debug_set_map_corruption(value: float) -> void:
	_map_corruption = maxf(0.0, value)
	_emit_map_corruption()


## 调试：立即执行一轮与刷怪间隔 Timer 相同的逻辑（不等倒计时）
func debug_force_spawn_tick() -> void:
	_on_spawn_timer_timeout()
