class_name LevelRuntimeState
extends RefCounted

var _active_session_id: int = 0
var _next_session_id: int = 1
var _session_progression: Dictionary = {}
var _enemy_runtime: Dictionary = {
	"level_manager_id": 0,
	"running": false,
	"map_corruption": 0.0,
	"alive_enemy_ids": PackedInt64Array(),
}


func begin_session() -> Dictionary:
	var session_id: int = _next_session_id
	_next_session_id += 1
	var progression := LevelProgressionRuntime.new()
	_session_progression[str(session_id)] = progression
	_active_session_id = session_id
	return {
		"session_id": session_id,
		"progression": progression,
	}


func get_active_session_id() -> int:
	return _active_session_id


func get_progression(session_id_in: int = 0) -> LevelProgressionRuntime:
	var resolved_session_id: int = _resolve_session_id(session_id_in)
	if resolved_session_id <= 0:
		return null
	return _session_progression.get(str(resolved_session_id), null) as LevelProgressionRuntime


func add_progress(session_id_in: int, delta: float) -> Dictionary:
	var resolved_session_id: int = _resolve_session_id(session_id_in)
	var progression: LevelProgressionRuntime = get_progression(resolved_session_id)
	if progression == null:
		return {"ok": false}
	progression.add_progress(delta)
	return {
		"ok": true,
		"session_id": resolved_session_id,
		"new_value": progression.get_progress(),
		"progression": progression,
	}


func set_progress(session_id_in: int, value: float) -> Dictionary:
	var resolved_session_id: int = _resolve_session_id(session_id_in)
	var progression: LevelProgressionRuntime = get_progression(resolved_session_id)
	if progression == null:
		return {"ok": false}
	progression.set_progress(value)
	return {
		"ok": true,
		"session_id": resolved_session_id,
		"new_value": progression.get_progress(),
		"progression": progression,
	}


func _resolve_session_id(session_id_in: int) -> int:
	if session_id_in > 0:
		return session_id_in
	return _active_session_id


func set_enemy_runtime(level_manager_id: int, running: bool) -> void:
	_enemy_runtime["level_manager_id"] = level_manager_id
	_enemy_runtime["running"] = running
	_enemy_runtime["alive_enemy_ids"] = PackedInt64Array()
	if not running:
		_enemy_runtime["map_corruption"] = 0.0


func get_enemy_runtime_level_manager_id() -> int:
	return int(_enemy_runtime.get("level_manager_id", 0))


func is_enemy_runtime_running(level_manager_id: int = 0) -> bool:
	if not bool(_enemy_runtime.get("running", false)):
		return false
	if level_manager_id <= 0:
		return true
	return get_enemy_runtime_level_manager_id() == level_manager_id


func set_enemy_map_corruption(value: float) -> void:
	_enemy_runtime["map_corruption"] = maxf(0.0, value)


func get_enemy_map_corruption() -> float:
	return float(_enemy_runtime.get("map_corruption", 0.0))


func add_alive_enemy_id(enemy_id: int) -> void:
	if enemy_id <= 0:
		return
	var ids: PackedInt64Array = _enemy_runtime.get("alive_enemy_ids", PackedInt64Array()) as PackedInt64Array
	for id: int in ids:
		if id == enemy_id:
			return
	ids.append(enemy_id)
	_enemy_runtime["alive_enemy_ids"] = ids


func remove_alive_enemy_id(enemy_id: int) -> void:
	if enemy_id <= 0:
		return
	var ids: PackedInt64Array = _enemy_runtime.get("alive_enemy_ids", PackedInt64Array()) as PackedInt64Array
	var kept := PackedInt64Array()
	for id: int in ids:
		if id != enemy_id:
			kept.append(id)
	_enemy_runtime["alive_enemy_ids"] = kept


func clear_alive_enemy_ids() -> void:
	_enemy_runtime["alive_enemy_ids"] = PackedInt64Array()


func get_alive_enemy_count() -> int:
	var ids: PackedInt64Array = _enemy_runtime.get("alive_enemy_ids", PackedInt64Array()) as PackedInt64Array
	return ids.size()
