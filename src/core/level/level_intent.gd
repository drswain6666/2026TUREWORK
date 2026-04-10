class_name LevelIntent
extends RefCounted

enum Kind {
	NONE = 0,
	START_LEVEL_SESSION = 1,
	ADD_LEVEL_PROGRESS = 2,
	SET_LEVEL_PROGRESS = 3,
	START_TASK_RUNTIME = 4,
	STOP_TASK_RUNTIME = 5,
	START_CHEST_RUNTIME = 6,
	STOP_CHEST_RUNTIME = 7,
	START_LEVEL_ENEMY_RUNTIME = 8,
	STOP_LEVEL_ENEMY_RUNTIME = 9,
	TICK_LEVEL_ENEMY_RUNTIME = 10,
	REPORT_LEVEL_ENEMY_DIED = 11,
	REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN = 12,
	REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN = 13,
	REQUEST_CLEAR_LEVEL_ENEMIES = 14,
}

var kind: int = Kind.NONE
var session_id: int = 0
var delta: float = 0.0
var value: float = 0.0
var task_manager_id: int = 0
var chest_manager_id: int = 0
var level_config_path: String = ""
var enemy_manager_id: int = 0
var player_id: int = 0
var entity_layer_id: int = 0
var level_manager_id: int = 0
var enemy_node_id: int = 0
var monster_type_id: int = 0
var monster_level: int = 1
var world_position: Vector2 = Vector2.ZERO
var metadata: Dictionary = {}


static func start_level_session():
	var intent = new()
	intent.kind = Kind.START_LEVEL_SESSION
	return intent


static func add_level_progress(session_id_in: int, delta_in: float):
	var intent = new()
	intent.kind = Kind.ADD_LEVEL_PROGRESS
	intent.session_id = session_id_in
	intent.delta = delta_in
	return intent


static func set_level_progress(session_id_in: int, value_in: float):
	var intent = new()
	intent.kind = Kind.SET_LEVEL_PROGRESS
	intent.session_id = session_id_in
	intent.value = value_in
	return intent


static func start_task_runtime(
	task_manager_id_in: int,
	level_config_path_in: String,
	enemy_manager_id_in: int,
	player_id_in: int
):
	var intent = new()
	intent.kind = Kind.START_TASK_RUNTIME
	intent.task_manager_id = task_manager_id_in
	intent.level_config_path = level_config_path_in
	intent.enemy_manager_id = enemy_manager_id_in
	intent.player_id = player_id_in
	return intent


static func stop_task_runtime(task_manager_id_in: int):
	var intent = new()
	intent.kind = Kind.STOP_TASK_RUNTIME
	intent.task_manager_id = task_manager_id_in
	return intent


static func start_chest_runtime(
	chest_manager_id_in: int,
	level_config_path_in: String,
	entity_layer_id_in: int
):
	var intent = new()
	intent.kind = Kind.START_CHEST_RUNTIME
	intent.chest_manager_id = chest_manager_id_in
	intent.level_config_path = level_config_path_in
	intent.entity_layer_id = entity_layer_id_in
	return intent


static func stop_chest_runtime(chest_manager_id_in: int):
	var intent = new()
	intent.kind = Kind.STOP_CHEST_RUNTIME
	intent.chest_manager_id = chest_manager_id_in
	return intent


static func start_level_enemy_runtime(level_manager_id_in: int, level_config_path_in: String):
	var intent = new()
	intent.kind = Kind.START_LEVEL_ENEMY_RUNTIME
	intent.level_manager_id = level_manager_id_in
	intent.level_config_path = level_config_path_in
	return intent


static func stop_level_enemy_runtime(level_manager_id_in: int):
	var intent = new()
	intent.kind = Kind.STOP_LEVEL_ENEMY_RUNTIME
	intent.level_manager_id = level_manager_id_in
	return intent


static func tick_level_enemy_runtime(level_manager_id_in: int):
	var intent = new()
	intent.kind = Kind.TICK_LEVEL_ENEMY_RUNTIME
	intent.level_manager_id = level_manager_id_in
	return intent


static func report_level_enemy_died(level_manager_id_in: int, enemy_node_id_in: int):
	var intent = new()
	intent.kind = Kind.REPORT_LEVEL_ENEMY_DIED
	intent.level_manager_id = level_manager_id_in
	intent.enemy_node_id = enemy_node_id_in
	return intent


static func request_scripted_level_enemy_spawn(
	level_manager_id_in: int,
	monster_type_id_in: int,
	world_position_in: Vector2,
	monster_level_in: int,
	metadata_in: Dictionary
):
	var intent = new()
	intent.kind = Kind.REQUEST_SCRIPTED_LEVEL_ENEMY_SPAWN
	intent.level_manager_id = level_manager_id_in
	intent.monster_type_id = monster_type_id_in
	intent.world_position = world_position_in
	intent.monster_level = maxi(1, monster_level_in)
	intent.metadata = metadata_in.duplicate(true) if metadata_in != null else {}
	return intent


static func request_scripted_level_enemy_despawn(level_manager_id_in: int, enemy_node_id_in: int):
	var intent = new()
	intent.kind = Kind.REQUEST_SCRIPTED_LEVEL_ENEMY_DESPAWN
	intent.level_manager_id = level_manager_id_in
	intent.enemy_node_id = enemy_node_id_in
	return intent


static func request_clear_level_enemies(level_manager_id_in: int):
	var intent = new()
	intent.kind = Kind.REQUEST_CLEAR_LEVEL_ENEMIES
	intent.level_manager_id = level_manager_id_in
	return intent
