class_name LevelArbiter
extends RefCounted

const LevelRejectReasonScript = preload("res://src/core/level/level_reject_reason.gd")
const LevelIntentScript = preload("res://src/core/level/level_intent.gd")
const LevelCommandScript = preload("res://src/core/level/level_command.gd")


static func arbitrate(runtime_state: LevelRuntimeState, intent: Variant) -> Dictionary:
	if runtime_state == null or intent == null:
		return _reject(LevelRejectReasonScript.Type.INVALID_REQUEST)

	match intent.kind:
		LevelIntentScript.Kind.START_LEVEL_SESSION:
			return _ok(LevelCommandScript.start_level_session())
		LevelIntentScript.Kind.ADD_LEVEL_PROGRESS:
			if not is_finite(intent.delta):
				return _reject(LevelRejectReasonScript.Type.INVALID_DELTA)
			if runtime_state.get_progression(intent.session_id) == null:
				return _reject(LevelRejectReasonScript.Type.INVALID_SESSION)
			return _ok(LevelCommandScript.add_level_progress(intent.session_id, intent.delta))
		LevelIntentScript.Kind.SET_LEVEL_PROGRESS:
			if not is_finite(intent.value):
				return _reject(LevelRejectReasonScript.Type.INVALID_PROGRESS_VALUE)
			if runtime_state.get_progression(intent.session_id) == null:
				return _reject(LevelRejectReasonScript.Type.INVALID_SESSION)
			return _ok(LevelCommandScript.set_level_progress(intent.session_id, intent.value))
		LevelIntentScript.Kind.START_TASK_RUNTIME:
			var task_mgr: Node = _resolve_node(intent.task_manager_id)
			if task_mgr == null or not task_mgr.has_method("start_for_level"):
				return _reject(LevelRejectReasonScript.Type.INVALID_MANAGER)
			var task_cfg: LevelConfig = _resolve_level_config(intent.level_config_path)
			if task_cfg == null:
				return _reject(LevelRejectReasonScript.Type.INVALID_CONFIG)
			var enemy_mgr: Node = _resolve_node(intent.enemy_manager_id)
			if enemy_mgr == null:
				return _reject(LevelRejectReasonScript.Type.INVALID_ENEMY_MANAGER)
			var player: Node = _resolve_node(intent.player_id)
			if player == null:
				return _reject(LevelRejectReasonScript.Type.INVALID_PLAYER)
			return _ok(
				LevelCommandScript.start_task_runtime(
					intent.task_manager_id,
					intent.level_config_path,
					intent.enemy_manager_id,
					intent.player_id
				)
			)
		LevelIntentScript.Kind.STOP_TASK_RUNTIME:
			var task_mgr_stop: Node = _resolve_node(intent.task_manager_id)
			if task_mgr_stop == null or not task_mgr_stop.has_method("stop"):
				return _reject(LevelRejectReasonScript.Type.INVALID_MANAGER)
			return _ok(LevelCommandScript.stop_task_runtime(intent.task_manager_id))
		LevelIntentScript.Kind.START_CHEST_RUNTIME:
			var chest_mgr: Node = _resolve_node(intent.chest_manager_id)
			if chest_mgr == null or not chest_mgr.has_method("start_for_level"):
				return _reject(LevelRejectReasonScript.Type.INVALID_MANAGER)
			var chest_cfg: LevelConfig = _resolve_level_config(intent.level_config_path)
			if chest_cfg == null:
				return _reject(LevelRejectReasonScript.Type.INVALID_CONFIG)
			var layer: Node = _resolve_node(intent.entity_layer_id)
			if layer == null or not (layer is Node2D):
				return _reject(LevelRejectReasonScript.Type.INVALID_ENTITY_LAYER)
			return _ok(
				LevelCommandScript.start_chest_runtime(
					intent.chest_manager_id,
					intent.level_config_path,
					intent.entity_layer_id
				)
			)
		LevelIntentScript.Kind.STOP_CHEST_RUNTIME:
			var chest_mgr_stop: Node = _resolve_node(intent.chest_manager_id)
			if chest_mgr_stop == null or not chest_mgr_stop.has_method("stop"):
				return _reject(LevelRejectReasonScript.Type.INVALID_MANAGER)
			return _ok(LevelCommandScript.stop_chest_runtime(intent.chest_manager_id))
		LevelIntentScript.Kind.START_LEVEL_ENEMY_RUNTIME:
			var level_mgr_start: Node = _resolve_node(intent.level_manager_id)
			if level_mgr_start == null or not level_mgr_start.has_method("start_level"):
				return _reject(LevelRejectReasonScript.Type.INVALID_LEVEL_MANAGER)
			var enemy_cfg: LevelConfig = _resolve_level_config(intent.level_config_path)
			if enemy_cfg == null:
				return _reject(LevelRejectReasonScript.Type.INVALID_CONFIG)
			return _ok(
				LevelCommandScript.start_level_enemy_runtime(
					intent.level_manager_id,
					intent.level_config_path
				)
			)
		LevelIntentScript.Kind.STOP_LEVEL_ENEMY_RUNTIME:
			var level_mgr_stop: Node = _resolve_node(intent.level_manager_id)
			if level_mgr_stop == null or not level_mgr_stop.has_method("stop_level"):
				return _reject(LevelRejectReasonScript.Type.INVALID_LEVEL_MANAGER)
			return _ok(LevelCommandScript.stop_level_enemy_runtime(intent.level_manager_id))
		LevelIntentScript.Kind.TICK_LEVEL_ENEMY_RUNTIME:
			var level_mgr_tick: Node = _resolve_node(intent.level_manager_id)
			if level_mgr_tick == null or not level_mgr_tick.has_method("execute_spawn_plan_from_gateway"):
				return _reject(LevelRejectReasonScript.Type.INVALID_LEVEL_MANAGER)
			if not runtime_state.is_enemy_runtime_running(intent.level_manager_id):
				return _reject(LevelRejectReasonScript.Type.INVALID_SESSION)
			var progression: LevelProgressionRuntime = runtime_state.get_progression()
			if progression == null:
				return _reject(LevelRejectReasonScript.Type.INVALID_SESSION)
			var cfg: LevelConfig = null
			if "level_config" in level_mgr_tick:
				cfg = level_mgr_tick.level_config as LevelConfig
			if cfg == null:
				return _reject(LevelRejectReasonScript.Type.INVALID_CONFIG)
			var alive_count: int = 0
			if level_mgr_tick.has_method("get_alive_enemy_count_for_gateway"):
				alive_count = int(level_mgr_tick.call("get_alive_enemy_count_for_gateway"))
			var alive_cap: int = 0
			if level_mgr_tick.has_method("get_max_alive_enemy_limit_for_gateway"):
				alive_cap = int(level_mgr_tick.call("get_max_alive_enemy_limit_for_gateway"))
			var map_corruption: float = runtime_state.get_enemy_map_corruption()
			var progress: float = progression.get_progress()
			var plan: Dictionary = _build_spawn_plan(cfg, progress, map_corruption, alive_count, alive_cap)
			return _ok(
				LevelCommandScript.tick_level_enemy_runtime(
					intent.level_manager_id,
					int(plan.get("wave_id", 0)),
					plan.get("spawn_queue", [])
				)
			)
		LevelIntentScript.Kind.REPORT_LEVEL_ENEMY_DIED:
			var level_mgr_report: Node = _resolve_node(intent.level_manager_id)
			if level_mgr_report == null or not level_mgr_report.has_method("handle_enemy_died_via_gateway"):
				return _reject(LevelRejectReasonScript.Type.INVALID_LEVEL_MANAGER)
			var enemy_obj: Object = instance_from_id(intent.enemy_node_id)
			if enemy_obj == null or not is_instance_valid(enemy_obj):
				return _reject(LevelRejectReasonScript.Type.INVALID_ENEMY_NODE)
			return _ok(LevelCommandScript.report_level_enemy_died(intent.level_manager_id, intent.enemy_node_id))
		LevelIntentScript.Kind.REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN:
			var level_mgr_spawn: Node = _resolve_node(intent.level_manager_id)
			if level_mgr_spawn == null or not level_mgr_spawn.has_method("spawn_scripted_enemy"):
				return _reject(LevelRejectReasonScript.Type.INVALID_LEVEL_MANAGER)
			if int(intent.monster_type_id) <= 0:
				return _reject(LevelRejectReasonScript.Type.INVALID_MONSTER_TYPE_ID)
			if not intent.world_position.is_finite():
				return _reject(LevelRejectReasonScript.Type.INVALID_WORLD_POSITION)
			return _ok(
				LevelCommandScript.request_scripted_level_enemy_spawn(
					intent.level_manager_id,
					intent.monster_type_id,
					intent.world_position,
					intent.monster_level,
					intent.metadata
				)
			)
		LevelIntentScript.Kind.REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN:
			var level_mgr_despawn: Node = _resolve_node(intent.level_manager_id)
			if level_mgr_despawn == null or not level_mgr_despawn.has_method("despawn_enemy"):
				return _reject(LevelRejectReasonScript.Type.INVALID_LEVEL_MANAGER)
			var despawn_obj: Object = instance_from_id(intent.enemy_node_id)
			if despawn_obj == null or not is_instance_valid(despawn_obj):
				return _reject(LevelRejectReasonScript.Type.INVALID_ENEMY_NODE)
			return _ok(
				LevelCommandScript.request_scripted_level_enemy_despawn(
					intent.level_manager_id,
					intent.enemy_node_id
				)
			)
		LevelIntentScript.Kind.REQUEST_CLEAR_LEVEL_ENEMIES:
			var level_mgr_clear: Node = _resolve_node(intent.level_manager_id)
			if level_mgr_clear == null or not level_mgr_clear.has_method("clear_all_enemies_from_gateway"):
				return _reject(LevelRejectReasonScript.Type.INVALID_LEVEL_MANAGER)
			return _ok(LevelCommandScript.request_clear_level_enemies(intent.level_manager_id))
		_:
			return _reject(LevelRejectReasonScript.Type.INVALID_REQUEST)


static func _ok(command: Variant) -> Dictionary:
	return {
		"ok": true,
		"command": command,
		"reason": LevelRejectReasonScript.Type.NONE,
	}


static func _reject(reason: int) -> Dictionary:
	return {
		"ok": false,
		"command": null,
		"reason": reason,
	}


static func _build_spawn_plan(
	level_cfg: LevelConfig,
	progress: float,
	map_corruption: float,
	alive_count: int,
	alive_cap: int
) -> Dictionary:
	var wave: WaveConditionConfig = level_cfg.select_matching_wave(progress, map_corruption)
	if wave == null:
		return {"wave_id": 0, "spawn_queue": []}
	var pool_cfg := wave.pool as MonsterPoolConfig
	if pool_cfg == null:
		return {"wave_id": int(wave.wave_id), "spawn_queue": []}
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var spawn_queue: Array[Dictionary] = []
	for _d: int in range(maxi(1, int(wave.draw_count))):
		var grp: MonsterGroupConfig = pool_cfg.draw_monster_group(rng)
		if grp == null:
			continue
		for er: Resource in grp.entries:
			var entry := er as MonsterGroupEntryConfig
			if entry == null:
				continue
			for _i: int in range(maxi(0, int(entry.spawn_count))):
				spawn_queue.append(
					{
						"monster_type_id": int(entry.monster_type_id),
						"monster_level": int(entry.monster_level),
					}
				)
	if alive_cap > 0:
		var remaining_capacity: int = alive_cap - maxi(0, alive_count)
		if remaining_capacity <= 0:
			spawn_queue.clear()
		elif spawn_queue.size() > remaining_capacity:
			spawn_queue.resize(remaining_capacity)
	return {"wave_id": int(wave.wave_id), "spawn_queue": spawn_queue}


static func _resolve_node(instance_id: int) -> Node:
	if instance_id <= 0:
		return null
	var node: Object = instance_from_id(instance_id)
	if node == null or not is_instance_valid(node):
		return null
	return node as Node


static func _resolve_level_config(level_config_path: String) -> LevelConfig:
	var normalized: String = level_config_path.strip_edges()
	if normalized.is_empty():
		return null
	var cfg: LevelConfig = ResourceLoader.load(normalized) as LevelConfig
	return cfg
