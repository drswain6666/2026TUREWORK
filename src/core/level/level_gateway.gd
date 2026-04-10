## Level request gateway:
## Input -> Intent -> Arbiter -> Command -> Executor
extends Node

const LevelRejectReasonScript = preload("res://src/core/level/level_reject_reason.gd")
const LevelIntentScript = preload("res://src/core/level/level_intent.gd")
const LevelArbiterScript = preload("res://src/core/level/level_arbiter.gd")
const LevelCommandScript = preload("res://src/core/level/level_command.gd")
const LevelCommandExecutorScript = preload("res://src/core/level/level_command_executor.gd")
const LevelRuntimeStateScript = preload("res://src/core/level/level_runtime_state.gd")

var _runtime_state: LevelRuntimeState = LevelRuntimeStateScript.new()


func _ready() -> void:
	if not LevelEventBus.request_start_level_session.is_connected(_on_request_start_level_session):
		LevelEventBus.request_start_level_session.connect(_on_request_start_level_session)
	if not LevelEventBus.request_add_level_progress.is_connected(_on_request_add_level_progress):
		LevelEventBus.request_add_level_progress.connect(_on_request_add_level_progress)
	if not LevelEventBus.request_set_level_progress.is_connected(_on_request_set_level_progress):
		LevelEventBus.request_set_level_progress.connect(_on_request_set_level_progress)
	if not LevelEventBus.request_start_level_enemy_runtime.is_connected(_on_request_start_level_enemy_runtime):
		LevelEventBus.request_start_level_enemy_runtime.connect(_on_request_start_level_enemy_runtime)
	if not LevelEventBus.request_stop_level_enemy_runtime.is_connected(_on_request_stop_level_enemy_runtime):
		LevelEventBus.request_stop_level_enemy_runtime.connect(_on_request_stop_level_enemy_runtime)
	if not LevelEventBus.request_tick_level_enemy_runtime.is_connected(_on_request_tick_level_enemy_runtime):
		LevelEventBus.request_tick_level_enemy_runtime.connect(_on_request_tick_level_enemy_runtime)
	if not LevelEventBus.request_report_level_enemy_died.is_connected(_on_request_report_level_enemy_died):
		LevelEventBus.request_report_level_enemy_died.connect(_on_request_report_level_enemy_died)
	if not LevelEventBus.request_scripted_level_enemy_spawn.is_connected(_on_request_scripted_level_enemy_spawn):
		LevelEventBus.request_scripted_level_enemy_spawn.connect(_on_request_scripted_level_enemy_spawn)
	if not LevelEventBus.request_scripted_level_enemy_despawn.is_connected(_on_request_scripted_level_enemy_despawn):
		LevelEventBus.request_scripted_level_enemy_despawn.connect(_on_request_scripted_level_enemy_despawn)
	if not LevelEventBus.request_clear_level_enemies.is_connected(_on_request_clear_level_enemies):
		LevelEventBus.request_clear_level_enemies.connect(_on_request_clear_level_enemies)


func _exit_tree() -> void:
	if LevelEventBus.request_start_level_session.is_connected(_on_request_start_level_session):
		LevelEventBus.request_start_level_session.disconnect(_on_request_start_level_session)
	if LevelEventBus.request_add_level_progress.is_connected(_on_request_add_level_progress):
		LevelEventBus.request_add_level_progress.disconnect(_on_request_add_level_progress)
	if LevelEventBus.request_set_level_progress.is_connected(_on_request_set_level_progress):
		LevelEventBus.request_set_level_progress.disconnect(_on_request_set_level_progress)
	if LevelEventBus.request_start_level_enemy_runtime.is_connected(_on_request_start_level_enemy_runtime):
		LevelEventBus.request_start_level_enemy_runtime.disconnect(_on_request_start_level_enemy_runtime)
	if LevelEventBus.request_stop_level_enemy_runtime.is_connected(_on_request_stop_level_enemy_runtime):
		LevelEventBus.request_stop_level_enemy_runtime.disconnect(_on_request_stop_level_enemy_runtime)
	if LevelEventBus.request_tick_level_enemy_runtime.is_connected(_on_request_tick_level_enemy_runtime):
		LevelEventBus.request_tick_level_enemy_runtime.disconnect(_on_request_tick_level_enemy_runtime)
	if LevelEventBus.request_report_level_enemy_died.is_connected(_on_request_report_level_enemy_died):
		LevelEventBus.request_report_level_enemy_died.disconnect(_on_request_report_level_enemy_died)
	if LevelEventBus.request_scripted_level_enemy_spawn.is_connected(_on_request_scripted_level_enemy_spawn):
		LevelEventBus.request_scripted_level_enemy_spawn.disconnect(_on_request_scripted_level_enemy_spawn)
	if LevelEventBus.request_scripted_level_enemy_despawn.is_connected(_on_request_scripted_level_enemy_despawn):
		LevelEventBus.request_scripted_level_enemy_despawn.disconnect(_on_request_scripted_level_enemy_despawn)
	if LevelEventBus.request_clear_level_enemies.is_connected(_on_request_clear_level_enemies):
		LevelEventBus.request_clear_level_enemies.disconnect(_on_request_clear_level_enemies)


func begin_level_session() -> Dictionary:
	return _submit_intent(LevelIntentScript.start_level_session())


func request_add_level_progress(delta: float, session_id: int = 0) -> bool:
	var result: Dictionary = _submit_intent(LevelIntentScript.add_level_progress(session_id, delta))
	return bool(result.get("ok", false))


func request_set_level_progress(value: float, session_id: int = 0) -> bool:
	var result: Dictionary = _submit_intent(LevelIntentScript.set_level_progress(session_id, value))
	return bool(result.get("ok", false))


func request_start_task_runtime(task_manager: Node, level_cfg: LevelConfig, enemy_manager: Node, player: Node) -> bool:
	if task_manager == null or level_cfg == null or enemy_manager == null or player == null:
		return false
	var result: Dictionary = _submit_intent(
		LevelIntentScript.start_task_runtime(
			task_manager.get_instance_id(),
			level_cfg.resource_path,
			enemy_manager.get_instance_id(),
			player.get_instance_id()
		)
	)
	return bool(result.get("ok", false))


func request_stop_task_runtime(task_manager: Node) -> bool:
	if task_manager == null:
		return false
	var result: Dictionary = _submit_intent(LevelIntentScript.stop_task_runtime(task_manager.get_instance_id()))
	return bool(result.get("ok", false))


func request_start_chest_runtime(chest_manager: Node, level_cfg: LevelConfig, entity_layer: Node2D) -> bool:
	if chest_manager == null or level_cfg == null or entity_layer == null:
		return false
	var result: Dictionary = _submit_intent(
		LevelIntentScript.start_chest_runtime(
			chest_manager.get_instance_id(),
			level_cfg.resource_path,
			entity_layer.get_instance_id()
		)
	)
	return bool(result.get("ok", false))


func request_stop_chest_runtime(chest_manager: Node) -> bool:
	if chest_manager == null:
		return false
	var result: Dictionary = _submit_intent(LevelIntentScript.stop_chest_runtime(chest_manager.get_instance_id()))
	return bool(result.get("ok", false))


func request_start_level_enemy_runtime(level_manager: Node, level_cfg: LevelConfig) -> bool:
	if level_manager == null or level_cfg == null:
		return false
	var result: Dictionary = _submit_intent(
		LevelIntentScript.start_level_enemy_runtime(level_manager.get_instance_id(), level_cfg.resource_path)
	)
	return bool(result.get("ok", false))


func request_stop_level_enemy_runtime(level_manager: Node) -> bool:
	if level_manager == null:
		return false
	var result: Dictionary = _submit_intent(
		LevelIntentScript.stop_level_enemy_runtime(level_manager.get_instance_id())
	)
	return bool(result.get("ok", false))


func request_tick_level_enemy_runtime(level_manager: Node) -> bool:
	if level_manager == null:
		return false
	var result: Dictionary = _submit_intent(
		LevelIntentScript.tick_level_enemy_runtime(level_manager.get_instance_id())
	)
	return bool(result.get("ok", false))


func report_level_enemy_died(level_manager: Node, enemy_node: Node) -> bool:
	if level_manager == null or enemy_node == null:
		return false
	var result: Dictionary = _submit_intent(
		LevelIntentScript.report_level_enemy_died(
			level_manager.get_instance_id(),
			enemy_node.get_instance_id()
		)
	)
	return bool(result.get("ok", false))


func request_scripted_level_enemy_spawn(
	level_manager: Node,
	monster_type_id: int,
	world_position: Vector2,
	monster_level: int = 1,
	metadata: Dictionary = {}
) -> Node:
	if level_manager == null:
		return null
	var result: Dictionary = _submit_intent(
		LevelIntentScript.request_scripted_level_enemy_spawn(
			level_manager.get_instance_id(),
			monster_type_id,
			world_position,
			monster_level,
			metadata
		)
	)
	if not bool(result.get("ok", false)):
		return null
	var spawned_id: int = int(result.get("enemy_node_id", 0))
	if spawned_id <= 0:
		return null
	var spawned_obj: Object = instance_from_id(spawned_id)
	if spawned_obj == null or not is_instance_valid(spawned_obj):
		return null
	return spawned_obj as Node


func request_scripted_level_enemy_despawn(level_manager: Node, enemy_node: Node) -> bool:
	if level_manager == null or enemy_node == null:
		return false
	var result: Dictionary = _submit_intent(
		LevelIntentScript.request_scripted_level_enemy_despawn(
			level_manager.get_instance_id(),
			enemy_node.get_instance_id()
		)
	)
	return bool(result.get("ok", false))


func request_clear_level_enemies(level_manager: Node) -> bool:
	if level_manager == null:
		return false
	var result: Dictionary = _submit_intent(
		LevelIntentScript.request_clear_level_enemies(level_manager.get_instance_id())
	)
	return bool(result.get("ok", false))


func get_level_progression(session_id: int = 0) -> LevelProgressionRuntime:
	return _runtime_state.get_progression(session_id)


func get_active_session_id() -> int:
	return _runtime_state.get_active_session_id()


func _on_request_start_level_session() -> void:
	_submit_intent(LevelIntentScript.start_level_session())


func _on_request_add_level_progress(session_id: int, delta: float) -> void:
	_submit_intent(LevelIntentScript.add_level_progress(session_id, delta))


func _on_request_set_level_progress(session_id: int, value: float) -> void:
	_submit_intent(LevelIntentScript.set_level_progress(session_id, value))


func _on_request_start_level_enemy_runtime(level_manager_id: int, level_config_path: String) -> void:
	_submit_intent(LevelIntentScript.start_level_enemy_runtime(level_manager_id, level_config_path))


func _on_request_stop_level_enemy_runtime(level_manager_id: int) -> void:
	_submit_intent(LevelIntentScript.stop_level_enemy_runtime(level_manager_id))


func _on_request_tick_level_enemy_runtime(level_manager_id: int) -> void:
	_submit_intent(LevelIntentScript.tick_level_enemy_runtime(level_manager_id))


func _on_request_report_level_enemy_died(level_manager_id: int, enemy_node_id: int) -> void:
	_submit_intent(LevelIntentScript.report_level_enemy_died(level_manager_id, enemy_node_id))


func _on_request_scripted_level_enemy_spawn(
	level_manager_id: int,
	monster_type_id: int,
	world_position: Vector2,
	monster_level: int,
	metadata: Dictionary
) -> void:
	_submit_intent(
		LevelIntentScript.request_scripted_level_enemy_spawn(
			level_manager_id,
			monster_type_id,
			world_position,
			monster_level,
			metadata
		)
	)


func _on_request_scripted_level_enemy_despawn(level_manager_id: int, enemy_node_id: int) -> void:
	_submit_intent(
		LevelIntentScript.request_scripted_level_enemy_despawn(level_manager_id, enemy_node_id)
	)


func _on_request_clear_level_enemies(level_manager_id: int) -> void:
	_submit_intent(LevelIntentScript.request_clear_level_enemies(level_manager_id))


func _submit_intent(intent: Variant) -> Dictionary:
	var decision: Dictionary = LevelArbiterScript.arbitrate(_runtime_state, intent)
	if not bool(decision.get("ok", false)):
		LevelEventBus.emit_level_request_rejected(
			intent.session_id if intent != null else 0,
			int(decision.get("reason", LevelRejectReasonScript.Type.INVALID_REQUEST)),
			_map_request_kind(intent.kind if intent != null else LevelIntentScript.Kind.NONE)
		)
		return decision

	var command: Variant = decision.get("command")
	var exec_result: Dictionary = LevelCommandExecutorScript.execute(_runtime_state, command)
	if not bool(exec_result.get("ok", false)):
		LevelEventBus.emit_level_request_rejected(
			command.session_id if command != null else 0,
			LevelRejectReasonScript.Type.INVALID_REQUEST,
			_map_request_kind(_intent_kind_from_command(command))
		)
		return exec_result

	match int(command.type):
		LevelCommandScript.Type.START_LEVEL_SESSION:
			LevelEventBus.emit_level_session_started(
				int(exec_result.get("session_id", 0)),
				exec_result.get("progression", null) as LevelProgressionRuntime
			)
		LevelCommandScript.Type.ADD_LEVEL_PROGRESS, LevelCommandScript.Type.SET_LEVEL_PROGRESS:
			LevelEventBus.emit_level_progress_changed(
				int(exec_result.get("session_id", 0)),
				float(exec_result.get("new_value", 0.0))
			)
		LevelCommandScript.Type.START_LEVEL_ENEMY_RUNTIME:
			LevelEventBus.emit_level_enemy_runtime_started(int(exec_result.get("level_manager_id", 0)))
			LevelEventBus.emit_map_corruption_changed(float(exec_result.get("map_corruption", 0.0)))
		LevelCommandScript.Type.STOP_LEVEL_ENEMY_RUNTIME:
			LevelEventBus.emit_level_enemy_runtime_stopped(int(exec_result.get("level_manager_id", 0)))
			LevelEventBus.emit_map_corruption_changed(float(exec_result.get("map_corruption", 0.0)))
		LevelCommandScript.Type.TICK_LEVEL_ENEMY_RUNTIME:
			LevelEventBus.emit_level_enemy_spawn_tick_processed(
				int(exec_result.get("level_manager_id", 0)),
				int(exec_result.get("wave_id", 0)),
				int(exec_result.get("spawned_count", 0))
			)
			LevelEventBus.emit_level_enemy_count_changed(
				int(exec_result.get("level_manager_id", 0)),
				int(exec_result.get("alive_enemy_count", 0))
			)
			LevelEventBus.emit_map_corruption_changed(float(exec_result.get("map_corruption", 0.0)))
		LevelCommandScript.Type.REPORT_LEVEL_ENEMY_DIED:
			LevelEventBus.emit_level_enemy_died(
				int(exec_result.get("level_manager_id", 0)),
				int(exec_result.get("enemy_node_id", 0))
			)
			LevelEventBus.emit_level_enemy_count_changed(
				int(exec_result.get("level_manager_id", 0)),
				int(exec_result.get("alive_enemy_count", 0))
			)
			LevelEventBus.emit_map_corruption_changed(float(exec_result.get("map_corruption", 0.0)))
		LevelCommandScript.Type.REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN:
			LevelEventBus.emit_level_enemy_spawned(
				int(exec_result.get("level_manager_id", 0)),
				int(exec_result.get("enemy_node_id", 0))
			)
			LevelEventBus.emit_level_enemy_count_changed(
				int(exec_result.get("level_manager_id", 0)),
				int(exec_result.get("alive_enemy_count", 0))
			)
			LevelEventBus.emit_map_corruption_changed(float(exec_result.get("map_corruption", 0.0)))
		LevelCommandScript.Type.REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN, LevelCommandScript.Type.REQUEST_CLEAR_LEVEL_ENEMIES:
			LevelEventBus.emit_level_enemy_count_changed(
				int(exec_result.get("level_manager_id", 0)),
				int(exec_result.get("alive_enemy_count", 0))
			)
			LevelEventBus.emit_map_corruption_changed(float(exec_result.get("map_corruption", 0.0)))
		LevelCommandScript.Type.START_TASK_RUNTIME, LevelCommandScript.Type.STOP_TASK_RUNTIME:
			pass
		LevelCommandScript.Type.START_CHEST_RUNTIME, LevelCommandScript.Type.STOP_CHEST_RUNTIME:
			pass
		_:
			pass
	return exec_result


func _intent_kind_from_command(command: Variant) -> int:
	if command == null:
		return LevelIntentScript.Kind.NONE
	match int(command.type):
		LevelCommandScript.Type.START_LEVEL_SESSION:
			return LevelIntentScript.Kind.START_LEVEL_SESSION
		LevelCommandScript.Type.ADD_LEVEL_PROGRESS:
			return LevelIntentScript.Kind.ADD_LEVEL_PROGRESS
		LevelCommandScript.Type.SET_LEVEL_PROGRESS:
			return LevelIntentScript.Kind.SET_LEVEL_PROGRESS
		LevelCommandScript.Type.START_TASK_RUNTIME:
			return LevelIntentScript.Kind.START_TASK_RUNTIME
		LevelCommandScript.Type.STOP_TASK_RUNTIME:
			return LevelIntentScript.Kind.STOP_TASK_RUNTIME
		LevelCommandScript.Type.START_CHEST_RUNTIME:
			return LevelIntentScript.Kind.START_CHEST_RUNTIME
		LevelCommandScript.Type.STOP_CHEST_RUNTIME:
			return LevelIntentScript.Kind.STOP_CHEST_RUNTIME
		LevelCommandScript.Type.START_LEVEL_ENEMY_RUNTIME:
			return LevelIntentScript.Kind.START_LEVEL_ENEMY_RUNTIME
		LevelCommandScript.Type.STOP_LEVEL_ENEMY_RUNTIME:
			return LevelIntentScript.Kind.STOP_LEVEL_ENEMY_RUNTIME
		LevelCommandScript.Type.TICK_LEVEL_ENEMY_RUNTIME:
			return LevelIntentScript.Kind.TICK_LEVEL_ENEMY_RUNTIME
		LevelCommandScript.Type.REPORT_LEVEL_ENEMY_DIED:
			return LevelIntentScript.Kind.REPORT_LEVEL_ENEMY_DIED
		LevelCommandScript.Type.REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN:
			return LevelIntentScript.Kind.REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN
		LevelCommandScript.Type.REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN:
			return LevelIntentScript.Kind.REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN
		LevelCommandScript.Type.REQUEST_CLEAR_LEVEL_ENEMIES:
			return LevelIntentScript.Kind.REQUEST_CLEAR_LEVEL_ENEMIES
		_:
			return LevelIntentScript.Kind.NONE


func _map_request_kind(intent_kind: int) -> int:
	match intent_kind:
		LevelIntentScript.Kind.START_LEVEL_SESSION:
			return LevelRejectReasonScript.RequestKind.START_LEVEL_SESSION
		LevelIntentScript.Kind.ADD_LEVEL_PROGRESS:
			return LevelRejectReasonScript.RequestKind.ADD_LEVEL_PROGRESS
		LevelIntentScript.Kind.SET_LEVEL_PROGRESS:
			return LevelRejectReasonScript.RequestKind.SET_LEVEL_PROGRESS
		LevelIntentScript.Kind.START_TASK_RUNTIME:
			return LevelRejectReasonScript.RequestKind.START_TASK_RUNTIME
		LevelIntentScript.Kind.STOP_TASK_RUNTIME:
			return LevelRejectReasonScript.RequestKind.STOP_TASK_RUNTIME
		LevelIntentScript.Kind.START_CHEST_RUNTIME:
			return LevelRejectReasonScript.RequestKind.START_CHEST_RUNTIME
		LevelIntentScript.Kind.STOP_CHEST_RUNTIME:
			return LevelRejectReasonScript.RequestKind.STOP_CHEST_RUNTIME
		LevelIntentScript.Kind.START_LEVEL_ENEMY_RUNTIME:
			return LevelRejectReasonScript.RequestKind.START_LEVEL_ENEMY_RUNTIME
		LevelIntentScript.Kind.STOP_LEVEL_ENEMY_RUNTIME:
			return LevelRejectReasonScript.RequestKind.STOP_LEVEL_ENEMY_RUNTIME
		LevelIntentScript.Kind.TICK_LEVEL_ENEMY_RUNTIME:
			return LevelRejectReasonScript.RequestKind.TICK_LEVEL_ENEMY_RUNTIME
		LevelIntentScript.Kind.REPORT_LEVEL_ENEMY_DIED:
			return LevelRejectReasonScript.RequestKind.REPORT_LEVEL_ENEMY_DIED
		LevelIntentScript.Kind.REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN:
			return LevelRejectReasonScript.RequestKind.REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN
		LevelIntentScript.Kind.REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN:
			return LevelRejectReasonScript.RequestKind.REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN
		LevelIntentScript.Kind.REQUEST_CLEAR_LEVEL_ENEMIES:
			return LevelRejectReasonScript.RequestKind.REQUEST_CLEAR_LEVEL_ENEMIES
		_:
			return LevelRejectReasonScript.RequestKind.NONE
