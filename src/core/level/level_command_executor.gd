class_name LevelCommandExecutor
extends RefCounted

const LevelCommandScript = preload("res://src/core/level/level_command.gd")


static func execute(runtime_state: LevelRuntimeState, command: Variant) -> Dictionary:
	if runtime_state == null or command == null:
		return {"ok": false}

	match command.type:
		LevelCommandScript.Type.START_LEVEL_SESSION:
			var started: Dictionary = runtime_state.begin_session()
			started["ok"] = true
			return started
		LevelCommandScript.Type.ADD_LEVEL_PROGRESS:
			return runtime_state.add_progress(command.session_id, command.delta)
		LevelCommandScript.Type.SET_LEVEL_PROGRESS:
			return runtime_state.set_progress(command.session_id, command.value)
		LevelCommandScript.Type.START_TASK_RUNTIME:
			var task_mgr: Node = _resolve_node(command.task_manager_id)
			var enemy_mgr: Node = _resolve_node(command.enemy_manager_id)
			var player: Node = _resolve_node(command.player_id)
			var cfg_task: LevelConfig = _resolve_level_config(command.level_config_path)
			if task_mgr == null or enemy_mgr == null or player == null or cfg_task == null:
				return {"ok": false}
			task_mgr.call("start_for_level", cfg_task, enemy_mgr, player)
			return {"ok": true}
		LevelCommandScript.Type.STOP_TASK_RUNTIME:
			var task_mgr_stop: Node = _resolve_node(command.task_manager_id)
			if task_mgr_stop == null:
				return {"ok": false}
			task_mgr_stop.call("stop")
			return {"ok": true}
		LevelCommandScript.Type.START_CHEST_RUNTIME:
			var chest_mgr: Node = _resolve_node(command.chest_manager_id)
			var layer: Node2D = _resolve_node(command.entity_layer_id) as Node2D
			var cfg_chest: LevelConfig = _resolve_level_config(command.level_config_path)
			if chest_mgr == null or layer == null or cfg_chest == null:
				return {"ok": false}
			chest_mgr.call("start_for_level", cfg_chest, layer)
			return {"ok": true}
		LevelCommandScript.Type.STOP_CHEST_RUNTIME:
			var chest_mgr_stop: Node = _resolve_node(command.chest_manager_id)
			if chest_mgr_stop == null:
				return {"ok": false}
			chest_mgr_stop.call("stop")
			return {"ok": true}
		LevelCommandScript.Type.START_LEVEL_ENEMY_RUNTIME:
			var level_mgr_start: Node = _resolve_node(command.level_manager_id)
			var cfg_enemy: LevelConfig = _resolve_level_config(command.level_config_path)
			if level_mgr_start == null or cfg_enemy == null:
				return {"ok": false}
			if "level_config" in level_mgr_start:
				level_mgr_start.level_config = cfg_enemy
			var started: bool = bool(level_mgr_start.call("start_level"))
			if not started:
				return {"ok": false}
			runtime_state.set_enemy_runtime(command.level_manager_id, true)
			runtime_state.set_enemy_map_corruption(float(level_mgr_start.call("get_map_corruption")))
			runtime_state.clear_alive_enemy_ids()
			return {
				"ok": true,
				"level_manager_id": command.level_manager_id,
				"map_corruption": runtime_state.get_enemy_map_corruption(),
			}
		LevelCommandScript.Type.STOP_LEVEL_ENEMY_RUNTIME:
			var level_mgr_stop: Node = _resolve_node(command.level_manager_id)
			if level_mgr_stop == null:
				return {"ok": false}
			level_mgr_stop.call("stop_level")
			runtime_state.set_enemy_runtime(command.level_manager_id, false)
			runtime_state.clear_alive_enemy_ids()
			return {
				"ok": true,
				"level_manager_id": command.level_manager_id,
				"map_corruption": runtime_state.get_enemy_map_corruption(),
			}
		LevelCommandScript.Type.TICK_LEVEL_ENEMY_RUNTIME:
			var level_mgr_tick: Node = _resolve_node(command.level_manager_id)
			if level_mgr_tick == null:
				return {"ok": false}
			if level_mgr_tick.has_method("set_map_corruption_from_gateway"):
				level_mgr_tick.call("set_map_corruption_from_gateway", runtime_state.get_enemy_map_corruption())
			var tick_variant: Variant = level_mgr_tick.call(
				"execute_spawn_plan_from_gateway",
				int(command.wave_id),
				command.spawn_queue
			)
			var tick_result: Dictionary = {}
			if tick_variant is Dictionary:
				tick_result = tick_variant as Dictionary
			runtime_state.set_enemy_map_corruption(float(level_mgr_tick.call("get_map_corruption")))
			var spawned_ids: Array = tick_result.get("spawned_enemy_ids", [])
			for enemy_id_variant in spawned_ids:
				runtime_state.add_alive_enemy_id(int(enemy_id_variant))
			tick_result["ok"] = bool(tick_result.get("ok", true))
			tick_result["level_manager_id"] = command.level_manager_id
			tick_result["map_corruption"] = runtime_state.get_enemy_map_corruption()
			tick_result["alive_enemy_count"] = runtime_state.get_alive_enemy_count()
			return tick_result
		LevelCommandScript.Type.REPORT_LEVEL_ENEMY_DIED:
			var level_mgr_report: Node = _resolve_node(command.level_manager_id)
			var enemy_node: Node = _resolve_node(command.enemy_node_id)
			if level_mgr_report == null or enemy_node == null:
				return {"ok": false}
			if level_mgr_report.has_method("set_map_corruption_from_gateway"):
				level_mgr_report.call("set_map_corruption_from_gateway", runtime_state.get_enemy_map_corruption())
			var handled: bool = bool(level_mgr_report.call("handle_enemy_died_via_gateway", enemy_node))
			if not handled:
				return {"ok": false}
			runtime_state.set_enemy_map_corruption(float(level_mgr_report.call("get_map_corruption")))
			runtime_state.remove_alive_enemy_id(command.enemy_node_id)
			return {
				"ok": true,
				"level_manager_id": command.level_manager_id,
				"enemy_node_id": command.enemy_node_id,
				"map_corruption": runtime_state.get_enemy_map_corruption(),
				"alive_enemy_count": runtime_state.get_alive_enemy_count(),
			}
		LevelCommandScript.Type.REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN:
			var level_mgr_spawn: Node = _resolve_node(command.level_manager_id)
			if level_mgr_spawn == null:
				return {"ok": false}
			if level_mgr_spawn.has_method("set_map_corruption_from_gateway"):
				level_mgr_spawn.call("set_map_corruption_from_gateway", runtime_state.get_enemy_map_corruption())
			var spawned: Node = level_mgr_spawn.call(
				"spawn_scripted_enemy",
				command.monster_type_id,
				command.world_position,
				command.monster_level,
				command.metadata
			) as Node
			if spawned == null:
				return {"ok": false}
			runtime_state.set_enemy_map_corruption(float(level_mgr_spawn.call("get_map_corruption")))
			runtime_state.add_alive_enemy_id(spawned.get_instance_id())
			return {
				"ok": true,
				"level_manager_id": command.level_manager_id,
				"enemy_node_id": spawned.get_instance_id(),
				"map_corruption": runtime_state.get_enemy_map_corruption(),
				"alive_enemy_count": runtime_state.get_alive_enemy_count(),
			}
		LevelCommandScript.Type.REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN:
			var level_mgr_despawn: Node = _resolve_node(command.level_manager_id)
			var despawn_node: Node = _resolve_node(command.enemy_node_id)
			if level_mgr_despawn == null or despawn_node == null:
				return {"ok": false}
			if level_mgr_despawn.has_method("set_map_corruption_from_gateway"):
				level_mgr_despawn.call("set_map_corruption_from_gateway", runtime_state.get_enemy_map_corruption())
			level_mgr_despawn.call("despawn_enemy", despawn_node)
			runtime_state.set_enemy_map_corruption(float(level_mgr_despawn.call("get_map_corruption")))
			runtime_state.remove_alive_enemy_id(command.enemy_node_id)
			return {
				"ok": true,
				"level_manager_id": command.level_manager_id,
				"enemy_node_id": command.enemy_node_id,
				"map_corruption": runtime_state.get_enemy_map_corruption(),
				"alive_enemy_count": runtime_state.get_alive_enemy_count(),
			}
		LevelCommandScript.Type.REQUEST_CLEAR_LEVEL_ENEMIES:
			var level_mgr_clear: Node = _resolve_node(command.level_manager_id)
			if level_mgr_clear == null:
				return {"ok": false}
			if level_mgr_clear.has_method("set_map_corruption_from_gateway"):
				level_mgr_clear.call("set_map_corruption_from_gateway", runtime_state.get_enemy_map_corruption())
			level_mgr_clear.call("clear_all_enemies_from_gateway")
			runtime_state.set_enemy_map_corruption(float(level_mgr_clear.call("get_map_corruption")))
			runtime_state.clear_alive_enemy_ids()
			return {
				"ok": true,
				"level_manager_id": command.level_manager_id,
				"map_corruption": runtime_state.get_enemy_map_corruption(),
				"alive_enemy_count": runtime_state.get_alive_enemy_count(),
			}
		_:
			return {"ok": false}


static func _resolve_node(instance_id: int) -> Node:
	if instance_id <= 0:
		return null
	var obj: Object = instance_from_id(instance_id)
	if obj == null or not is_instance_valid(obj):
		return null
	return obj as Node


static func _resolve_level_config(level_config_path: String) -> LevelConfig:
	var normalized: String = level_config_path.strip_edges()
	if normalized.is_empty():
		return null
	return ResourceLoader.load(normalized) as LevelConfig
