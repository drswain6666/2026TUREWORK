extends Node

@warning_ignore("unused_signal")
signal request_start_level_session()
@warning_ignore("unused_signal")
signal request_add_level_progress(session_id: int, delta: float)
@warning_ignore("unused_signal")
signal request_set_level_progress(session_id: int, value: float)
@warning_ignore("unused_signal")
signal request_start_level_enemy_runtime(level_manager_id: int, level_config_path: String)
@warning_ignore("unused_signal")
signal request_stop_level_enemy_runtime(level_manager_id: int)
@warning_ignore("unused_signal")
signal request_tick_level_enemy_runtime(level_manager_id: int)
@warning_ignore("unused_signal")
signal request_report_level_enemy_died(level_manager_id: int, enemy_node_id: int)
@warning_ignore("unused_signal")
signal request_scripted_level_enemy_spawn(
	level_manager_id: int,
	monster_type_id: int,
	world_position: Vector2,
	monster_level: int,
	metadata: Dictionary
)
@warning_ignore("unused_signal")
signal request_scripted_level_enemy_despawn(level_manager_id: int, enemy_node_id: int)
@warning_ignore("unused_signal")
signal request_clear_level_enemies(level_manager_id: int)
@warning_ignore("unused_signal")
signal level_request_rejected(session_id: int, reason: int, request_kind: int)
@warning_ignore("unused_signal")
signal level_session_started(session_id: int, progression: LevelProgressionRuntime)
@warning_ignore("unused_signal")
signal level_progress_changed(session_id: int, new_value: float)
@warning_ignore("unused_signal")
signal level_enemy_runtime_started(level_manager_id: int)
@warning_ignore("unused_signal")
signal level_enemy_runtime_stopped(level_manager_id: int)
@warning_ignore("unused_signal")
signal level_enemy_spawn_tick_processed(level_manager_id: int, wave_id: int, spawned_count: int)
@warning_ignore("unused_signal")
signal level_enemy_spawned(level_manager_id: int, enemy_node_id: int)
@warning_ignore("unused_signal")
signal level_enemy_died(level_manager_id: int, enemy_node_id: int)
@warning_ignore("unused_signal")
signal level_enemy_count_changed(level_manager_id: int, alive_count: int)
@warning_ignore("unused_signal")
signal map_corruption_changed(new_total: float)
@warning_ignore("unused_signal")
signal task_hint_updated(title: String, detail: String)
@warning_ignore("unused_signal")
signal task_hint_cleared()
@warning_ignore("unused_signal")
signal task_guide_markers_changed(markers: Array, edge_padding: float)
@warning_ignore("unused_signal")
signal reach_zone_visuals_updated(zones: Array)


func emit_request_start_level_session() -> void:
	request_start_level_session.emit()


func emit_request_add_level_progress(session_id: int, delta: float) -> void:
	if not is_finite(delta):
		push_warning("[LevelEventBus] request_add_level_progress ignored: invalid delta")
		return
	request_add_level_progress.emit(session_id, delta)


func emit_request_set_level_progress(session_id: int, value: float) -> void:
	if not is_finite(value):
		push_warning("[LevelEventBus] request_set_level_progress ignored: invalid value")
		return
	request_set_level_progress.emit(session_id, value)


func emit_request_start_level_enemy_runtime(level_manager_id: int, level_config_path: String) -> void:
	request_start_level_enemy_runtime.emit(level_manager_id, level_config_path)


func emit_request_stop_level_enemy_runtime(level_manager_id: int) -> void:
	request_stop_level_enemy_runtime.emit(level_manager_id)


func emit_request_tick_level_enemy_runtime(level_manager_id: int) -> void:
	request_tick_level_enemy_runtime.emit(level_manager_id)


func emit_request_report_level_enemy_died(level_manager_id: int, enemy_node_id: int) -> void:
	request_report_level_enemy_died.emit(level_manager_id, enemy_node_id)


func emit_request_scripted_level_enemy_spawn(
	level_manager_id: int,
	monster_type_id: int,
	world_position: Vector2,
	monster_level: int,
	metadata: Dictionary
) -> void:
	request_scripted_level_enemy_spawn.emit(
		level_manager_id,
		monster_type_id,
		world_position,
		monster_level,
		metadata
	)


func emit_request_scripted_level_enemy_despawn(level_manager_id: int, enemy_node_id: int) -> void:
	request_scripted_level_enemy_despawn.emit(level_manager_id, enemy_node_id)


func emit_request_clear_level_enemies(level_manager_id: int) -> void:
	request_clear_level_enemies.emit(level_manager_id)


func emit_level_request_rejected(session_id: int, reason: int, request_kind: int) -> void:
	level_request_rejected.emit(session_id, reason, request_kind)


func emit_level_session_started(session_id: int, progression: LevelProgressionRuntime) -> void:
	if progression == null:
		return
	level_session_started.emit(session_id, progression)


func emit_level_progress_changed(session_id: int, new_value: float) -> void:
	level_progress_changed.emit(session_id, new_value)


func emit_level_enemy_runtime_started(level_manager_id: int) -> void:
	level_enemy_runtime_started.emit(level_manager_id)


func emit_level_enemy_runtime_stopped(level_manager_id: int) -> void:
	level_enemy_runtime_stopped.emit(level_manager_id)


func emit_level_enemy_spawn_tick_processed(level_manager_id: int, wave_id: int, spawned_count: int) -> void:
	level_enemy_spawn_tick_processed.emit(level_manager_id, wave_id, spawned_count)


func emit_level_enemy_spawned(level_manager_id: int, enemy_node_id: int) -> void:
	level_enemy_spawned.emit(level_manager_id, enemy_node_id)


func emit_level_enemy_died(level_manager_id: int, enemy_node_id: int) -> void:
	level_enemy_died.emit(level_manager_id, enemy_node_id)


func emit_level_enemy_count_changed(level_manager_id: int, alive_count: int) -> void:
	level_enemy_count_changed.emit(level_manager_id, alive_count)


func emit_map_corruption_changed(new_total: float) -> void:
	map_corruption_changed.emit(new_total)


func emit_task_hint_updated(title: String, detail: String) -> void:
	task_hint_updated.emit(title, detail)


func emit_task_hint_cleared() -> void:
	task_hint_cleared.emit()


func emit_task_guide_markers_changed(markers: Array, edge_padding: float) -> void:
	task_guide_markers_changed.emit(markers, edge_padding)


func emit_reach_zone_visuals_updated(zones: Array) -> void:
	reach_zone_visuals_updated.emit(zones)
