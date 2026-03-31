## 敌人波次管理器 (Enemy Wave Manager)
##
## 负责关卡波次状态机、批次调度、同屏上限与同步刷怪流程。
class_name EnemyLevelManager
extends Node

signal wave_started(wave_index: int)
signal wave_ended(wave_index: int)
signal wave_timer_updated(wave_index: int, remaining_seconds: float)
signal next_wave_confirmation_requested(next_wave_index: int)
signal all_waves_finished()

## 波次管理器运行状态
enum ManagerState {
	## 空闲：尚未开始波次调度。
	IDLE,
	## 运行中：当前波次计时与批次刷新正在执行。
	RUNNING_WAVE,
	## 等待确认：当前波次结束，等待玩家手动开始下一波。
	WAITING_CONFIRM,
	## 完成：全部波次结束，不再刷新。
	FINISHED
}

## 关卡波次配置资源（总入口）
@export var level_config: LevelConfig
## 是否在对局开始后自动启动第1波
@export var auto_start_first_wave: bool = true
## 是否输出刷怪调试日志
@export var debug_spawn_logs: bool = false
## 开始关卡前是否强制从磁盘重载关卡配置（避免编辑器资源缓存导致改表不生效）
@export var reload_level_config_on_start: bool = true
@export_group("性能")
## 单批次内每帧最多 [code]add_child[/code] 几只怪；大批次（如 stress 关卡每 0.1s 刷 10 只）可摊薄尖峰。[br]设为 [code]0[/code] 表示单帧刷完（旧行为，便于压测单帧极限）。
@export var spawn_add_child_per_frame: int = 4
## 刷怪求解：单怪最大尝试次数（用于限制尖峰）
@export var spawn_solver_max_attempts_per_monster: int = 128
## 刷怪求解：单次尝试内部重试次数
@export var spawn_solver_max_retries_per_attempt: int = 12

const ENEMY_STATS_DIR: String = "res://resources/stats/enemies"

var _state: ManagerState = ManagerState.IDLE
var _enemy_scene_map: Dictionary = {}
var _current_wave_index: int = 0
var _current_wave_config: WaveConfig = null
var _wave_time_remaining: float = 0.0
var _wave_is_running: bool = false
var _last_timer_emit_second: int = -1
var _batch_loop_token: int = 0
var _spawn_serial_counter: int = 0
var _last_spawn_position: Vector2 = Vector2.INF

var _spawn_solver: SpawnPositionSolver = null
var _warning_renderer: SpawnWarningRenderer = null
var _alive_enemy_cache: Array[Node] = []


func _ready() -> void:
	randomize()
	_spawn_solver = SpawnPositionSolver.new()
	_spawn_solver.name = "SpawnPositionSolver"
	add_child(_spawn_solver)
	_spawn_solver.set_debug_enabled(debug_spawn_logs)
	_spawn_solver.set_budget_config(spawn_solver_max_attempts_per_monster, spawn_solver_max_retries_per_attempt)

	_warning_renderer = SpawnWarningRenderer.new()
	_warning_renderer.name = "SpawnWarningRenderer"
	# 使用全局坐标绘制预警，避免父节点变换导致预警点偏移。
	_warning_renderer.top_level = true
	add_child(_warning_renderer)


## 波次运行计时器：仅在 Running 状态递减当前波剩余时间。
func _process(delta: float) -> void:
	if not _wave_is_running:
		return
	_wave_time_remaining = maxf(0.0, _wave_time_remaining - delta)
	var current_second: int = maxi(0, ceili(_wave_time_remaining))
	if _last_timer_emit_second != current_second:
		_last_timer_emit_second = current_second
		wave_timer_updated.emit(_current_wave_index, _wave_time_remaining)
	if _wave_time_remaining <= 0.0:
		_end_current_wave_by_timeout()


## 启动整关流程（校验配置 -> 重置状态 -> 启动首波）。
func start_level() -> bool:
	_reload_level_config_if_needed()
	if not _prepare_runtime():
		return false
	_state = ManagerState.IDLE
	_current_wave_index = 0
	_wave_is_running = false
	_last_timer_emit_second = -1
	_batch_loop_token = 0
	_spawn_serial_counter = 0
	_last_spawn_position = Vector2.INF
	_alive_enemy_cache.clear()

	if auto_start_first_wave:
		return _start_wave(1)
	return true


func _reload_level_config_if_needed() -> void:
	if not reload_level_config_on_start:
		return
	if not level_config:
		return
	if level_config.resource_path.is_empty():
		return
	var refreshed := ResourceLoader.load(
		level_config.resource_path,
		"",
		ResourceLoader.CACHE_MODE_REPLACE
	) as LevelConfig
	if refreshed:
		level_config = refreshed


## 玩家点击“确认开始下一波”时调用。
func confirm_start_next_wave() -> void:
	if _state != ManagerState.WAITING_CONFIRM:
		return
	var next_wave_index: int = _current_wave_index + 1
	if next_wave_index > level_config.total_waves:
		_finish_all_waves()
		return
	_start_wave(next_wave_index)


func get_state() -> ManagerState:
	return _state


func get_current_wave_index() -> int:
	return _current_wave_index


## 运行前准备：
## [br]• 校验关卡/目录配置
## [br]• 初始化怪物场景映射
## [br]• 注入地图边界约束
func _prepare_runtime() -> bool:
	if not level_config:
		push_warning("[EnemyLevelManager] 缺少 level_config")
		return false
	if not level_config.is_valid_config():
		push_warning("[EnemyLevelManager] level_config 非法（请检查：总波数、波次列表、可玩区边界、手动刷怪点是否至少配置1个且有效）")
		return false
	_enemy_scene_map = _build_enemy_scene_map_from_monster_table()
	if _enemy_scene_map.is_empty():
		push_warning("[EnemyLevelManager] 怪物表映射为空，请检查 monster_base 与 enemy stats 同步")
		return false

	var play_scene: Node = get_parent()
	if not play_scene:
		push_warning("[EnemyLevelManager] 管理器必须挂在 PlayScene 下")
		return false

	var map_node: Node2D = play_scene.get_node_or_null("Map") as Node2D
	if not map_node:
		push_warning("[EnemyLevelManager] 未找到 Map 节点，无法建立刷新边界")
		return false
	var bounds_node: Node2D = play_scene.get_node_or_null("MapBounds") as Node2D
	_spawn_solver.setup(map_node, bounds_node)
	# 可玩区域边界默认强制生效，避免刷怪坐标越界。
	_spawn_solver.set_manual_boundary(true, level_config.get_playable_area_rect())

	return true


## 从怪物表同步后的 EnemyStats 资源构建映射：
## [br]monster_id -> monster_level -> PackedScene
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
			push_warning("[EnemyLevelManager] monster_id 非法: %s" % full_path)
			entry_name = dir.get_next()
			continue
		if stats.enemy_scene_path.is_empty():
			push_warning("[EnemyLevelManager] enemy_scene_path 为空: %s" % full_path)
			entry_name = dir.get_next()
			continue
		var enemy_scene := load(stats.enemy_scene_path) as PackedScene
		if enemy_scene == null:
			push_warning("[EnemyLevelManager] enemy_scene_path 无法加载: %s (source=%s)" % [stats.enemy_scene_path, full_path])
			entry_name = dir.get_next()
			continue
		var monster_level: int = 1
		if "monster_level" in stats:
			monster_level = maxi(1, int(stats.monster_level))
		if not map.has(stats.monster_id):
			map[stats.monster_id] = {}
		var level_map: Dictionary = map[stats.monster_id]
		if level_map.has(monster_level):
			push_warning("[EnemyLevelManager] 重复 monster_id+level: %d:%d (source=%s)" % [stats.monster_id, monster_level, full_path])
			entry_name = dir.get_next()
			continue
		level_map[monster_level] = enemy_scene
		map[stats.monster_id] = level_map
		entry_name = dir.get_next()
	dir.list_dir_end()
	return map


## 进入指定波次并启动对应时间轴调度器。
func _start_wave(target_wave_index: int) -> bool:
	var wave_config: WaveConfig = level_config.get_wave_by_index(target_wave_index)
	if not wave_config:
		push_warning("[EnemyLevelManager] 找不到波次配置: %d" % target_wave_index)
		return false

	_current_wave_index = target_wave_index
	_current_wave_config = wave_config
	_wave_time_remaining = wave_config.survival_duration_seconds
	_last_timer_emit_second = -1
	_wave_is_running = true
	_state = ManagerState.RUNNING_WAVE
	_batch_loop_token += 1
	wave_started.emit(_current_wave_index)
	wave_timer_updated.emit(_current_wave_index, _wave_time_remaining)

	var local_token: int = _batch_loop_token
	if wave_config.timeline_mode == WaveConfig.TimelineMode.FIXED_INTERVAL:
		_run_fixed_interval_batches(local_token)
	else:
		_run_custom_timeline_batches(local_token)
	return true


## 固定间隔模式：按固定时间循环触发批次。
func _run_fixed_interval_batches(loop_token: int) -> void:
	if not _current_wave_config:
		return
	var batches: Array[BatchConfig] = _current_wave_config.fixed_interval_batches
	if batches.is_empty():
		return
	var spawn_count: int = _resolve_fixed_interval_spawn_count(_current_wave_config)
	if spawn_count <= 0:
		return
	var next_batch_idx: int = 0
	for _i: int in range(spawn_count):
		if not _wave_is_running or loop_token != _batch_loop_token:
			return
		await get_tree().create_timer(_current_wave_config.fixed_interval_seconds).timeout
		if not _wave_is_running or loop_token != _batch_loop_token:
			return
		if next_batch_idx >= batches.size():
			next_batch_idx = 0
		var batch_config: BatchConfig = batches[next_batch_idx]
		next_batch_idx += 1
		await _execute_batch(batch_config)


## 解析固定间隔模式总刷新次数：
## [br]• >0: 使用配置值
## [br]• <=0: 自动按 生存时长/间隔 向下取整（至少1次）
func _resolve_fixed_interval_spawn_count(wave_config: WaveConfig) -> int:
	if not wave_config:
		return 0
	if wave_config.fixed_interval_spawn_count > 0:
		return wave_config.fixed_interval_spawn_count
	if wave_config.fixed_interval_seconds <= 0.0:
		return 0
	var auto_count: int = int(floor(wave_config.survival_duration_seconds / wave_config.fixed_interval_seconds))
	return maxi(1, auto_count)


## 自定义时间轴模式：按批次 trigger_time_seconds 顺序触发。
func _run_custom_timeline_batches(loop_token: int) -> void:
	if not _current_wave_config:
		return
	var batches: Array[BatchConfig] = _current_wave_config.custom_timeline_batches
	var previous_time: float = 0.0
	for batch_config: BatchConfig in batches:
		if not _wave_is_running or loop_token != _batch_loop_token:
			return
		var wait_seconds: float = maxf(0.0, batch_config.trigger_time_seconds - previous_time)
		previous_time = batch_config.trigger_time_seconds
		if wait_seconds > 0.0:
			await get_tree().create_timer(wait_seconds).timeout
		if not _wave_is_running or loop_token != _batch_loop_token:
			return
		await _execute_batch(batch_config)


## 批次五步执行入口：
## [br]1) 合并待生成怪物
## [br]2) 选取手动刷怪点
## [br]3) 求解不扎堆坐标
## [br]4) 同屏上限处理
## [br]5) 预警后同步生成
func _execute_batch(batch_config: BatchConfig) -> void:
	if not _wave_is_running:
		return
	if not batch_config or not batch_config.is_valid_config():
		push_warning("[EnemyLevelManager] 无效批次，跳过")
		return

	var monster_spawn_queue: Array[Dictionary] = []
	for group_config: MonsterGroupConfig in batch_config.monster_groups:
		if not group_config:
			continue
		for _i: int in range(maxi(0, group_config.spawn_count)):
			monster_spawn_queue.append({
				"monster_type_id": group_config.monster_type_id,
				"monster_level": group_config.monster_level
			})
	if monster_spawn_queue.is_empty():
		return
	var requested_count: int = monster_spawn_queue.size()

	var min_face_distance: float = level_config.resolve_min_face_distance(_current_wave_config)
	var min_spacing: float = level_config.resolve_min_monster_spacing(_current_wave_config, batch_config)
	var safe_radius: float = level_config.resolve_safe_zone_radius(_current_wave_config, batch_config)
	var adjust_range: float = level_config.resolve_face_adjust_range(_current_wave_config, batch_config)
	var warning_seconds: float = level_config.global_spawn_warning_seconds
	var timeout_seconds: float = level_config.global_spawn_timeout_seconds

	var player: Node2D = get_tree().get_first_node_in_group("character") as Node2D
	if not player:
		push_warning("[EnemyLevelManager] 未找到玩家，跳过批次")
		return

	var spawn_points: Array[Vector2] = level_config.get_all_spawn_points()
	if debug_spawn_logs:
		print("[EnemyLevelManager][Batch] 波次%d 使用关卡手动刷怪点总表, 点位数=%d" % [
			_current_wave_index,
			spawn_points.size()
		])
	if spawn_points.is_empty():
		push_warning("[EnemyLevelManager] 波次%d未配置手动刷怪点ID，已跳过批次" % _current_wave_index)
		return
	var positions: Array[Vector2] = _spawn_solver.find_spawn_positions(
		spawn_points,
		monster_spawn_queue.size(),
		player.global_position,
		min_face_distance,
		min_spacing,
		safe_radius,
		adjust_range,
		timeout_seconds
	)
	if positions.is_empty():
		push_warning("[EnemyLevelManager] 批次无可用坐标，全部放弃")
		if debug_spawn_logs:
			print("[EnemyLevelManager][Batch] wave=%d 请求=%d 候选点=%d 可分配=0 放弃=%d" % [
				_current_wave_index, requested_count, spawn_points.size(), requested_count
			])
		return

	if positions.size() < monster_spawn_queue.size():
		monster_spawn_queue.resize(positions.size())
	var assigned_count: int = monster_spawn_queue.size()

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
		if debug_spawn_logs:
			print("[EnemyLevelManager][Batch] wave=%d 请求=%d 最终坐标为空，放弃=%d" % [
				_current_wave_index, requested_count, requested_count
			])
		return

	# 固化最终坐标：后续预警与生成严格使用同一批坐标，不再做任何重分配。
	var resolved_positions: Array[Vector2] = []
	resolved_positions.assign(final_positions)

	_enforce_screen_limit_before_spawn(resolved_positions.size())

	# 预警和实际生成严格使用同一批坐标，避免“预警点 != 刷怪点”。
	await _warning_renderer.show_warning(resolved_positions, warning_seconds)
	if not _wave_is_running:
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
				if not _wave_is_running:
					return
	if debug_spawn_logs:
		var final_count: int = monster_spawn_queue.size()
		print("[EnemyLevelManager][Batch] wave=%d 请求=%d 候选点=%d 初始分配=%d 最终可生成=%d 放弃=%d" % [
			_current_wave_index,
			requested_count,
			spawn_points.size(),
			assigned_count,
			final_count,
			maxi(0, requested_count - final_count)
		])
## 实例化并生成单只怪物。
func _spawn_enemy(enemy_type_id: int, spawn_position: Vector2, monster_level: int = 1) -> void:
	var scene: PackedScene = null
	var level_map_variant = _enemy_scene_map.get(enemy_type_id, {})
	if typeof(level_map_variant) == TYPE_DICTIONARY:
		var level_map: Dictionary = level_map_variant
		scene = level_map.get(monster_level, null) as PackedScene
		if scene == null:
			scene = level_map.get(1, null) as PackedScene
	if not scene:
		push_warning("[EnemyLevelManager] 未配置怪物类型ID+等级: %d:%d" % [enemy_type_id, monster_level])
		return
	var instance: Node = scene.instantiate()
	if not instance:
		return
	var spawn_root: Node = _get_spawn_root()

	# 关键：在入树前先设置到最终坐标，避免 _ready() / 传感器首次扫描发生在错误位置。
	if instance is Node2D and spawn_root is Node2D:
		var node2d := instance as Node2D
		var root2d := spawn_root as Node2D
		node2d.position = root2d.to_local(spawn_position)

	instance.set_meta("wave_spawn_serial", _spawn_serial_counter)
	_spawn_serial_counter += 1
	if monster_level > 0:
		# 由 Entity._ready 读取并执行一次性初始化，避免 add_child 后再二次初始化。
		instance.set_meta("spawn_level_override", monster_level)
	spawn_root.add_child(instance)
	_alive_enemy_cache.append(instance)
	if instance is Node2D:
		# 兜底确保坐标绝对一致（当 spawn_root 非 Node2D 时仍可用）。
		var node2d := instance as Node2D
		node2d.global_position = spawn_position
		_last_spawn_position = node2d.global_position
	if debug_spawn_logs:
		var player: Node2D = get_tree().get_first_node_in_group("character") as Node2D
		var dist_to_player: float = -1.0
		if player and instance is Node2D:
			dist_to_player = (instance as Node2D).global_position.distance_to(player.global_position)
		print("[EnemyLevelManager][Spawn] type=%d pos=%s dist_to_player=%.1f enemy_group_count=%d" % [
			enemy_type_id,
			str(spawn_position),
			dist_to_player,
			get_tree().get_nodes_in_group("enemy").size()
		])


## 同屏上限处理：若将超限，按最早生成顺序直接销毁旧怪（无掉落/无收益）。
func _enforce_screen_limit_before_spawn(pending_spawn_count: int) -> void:
	var limit: int = level_config.resolve_wave_screen_limit(_current_wave_config)
	var alive_enemies: Array[Node] = _get_alive_enemies_sorted()
	var current_count: int = alive_enemies.size()
	var need_destroy: int = current_count + pending_spawn_count - limit
	if need_destroy <= 0:
		return
	need_destroy = mini(need_destroy, alive_enemies.size())
	for i: int in range(need_destroy):
		var enemy: Node = alive_enemies[i]
		if is_instance_valid(enemy):
			enemy.queue_free()
		if not _alive_enemy_cache.is_empty():
			_alive_enemy_cache.remove_at(0)


## 获取当前存活怪物，并按生成先后排序。
func _get_alive_enemies_sorted() -> Array[Node]:
	_prune_alive_enemy_cache()
	if _alive_enemy_cache.is_empty():
		_rebuild_alive_enemy_cache_from_group()
	return _alive_enemy_cache


## 旧怪优先排序函数。
func _sort_enemy_by_spawn_serial(a: Node, b: Node) -> bool:
	var a_serial: int = int(a.get_meta("wave_spawn_serial", -1))
	var b_serial: int = int(b.get_meta("wave_spawn_serial", -1))
	if a_serial == b_serial:
		return a.get_instance_id() < b.get_instance_id()
	return a_serial < b_serial


## 波次时间到处理：停止调度、清场、进入下一波确认或全关结束。
func _end_current_wave_by_timeout() -> void:
	if not _wave_is_running:
		return
	_wave_is_running = false
	_batch_loop_token += 1
	_clear_all_enemies()
	print("[EnemyLevelManager] 波次结束: %d" % _current_wave_index)
	wave_ended.emit(_current_wave_index)

	if _current_wave_index >= level_config.total_waves:
		_finish_all_waves()
	else:
		_state = ManagerState.WAITING_CONFIRM
		next_wave_confirmation_requested.emit(_current_wave_index + 1)


## 清空当前场上所有怪物。
func _clear_all_enemies() -> void:
	for node: Node in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(node):
			node.queue_free()
	_alive_enemy_cache.clear()


## 全部波次完成处理。
func _finish_all_waves() -> void:
	_state = ManagerState.FINISHED
	_wave_is_running = false
	print("[EnemyLevelManager] 全部波次完成")
	all_waves_finished.emit()


## 尝试避免跨批次首个坐标与上一只怪重复（或过近）。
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

	var existing_points: Array[Vector2] = []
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


## 获取怪物生成挂载根节点（优先 EntityLayer）。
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
