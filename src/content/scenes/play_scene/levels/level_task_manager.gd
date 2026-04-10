## 关卡任务管理：任务链串行、超时、奖励发放、引导点广播。
class_name LevelTaskManager
extends Node

signal task_hint_updated(title: String, detail: String)
signal task_hint_cleared()
signal task_guide_markers_changed(markers: Array, edge_padding: float)
## 到达类任务：地图上范围圈与圈内倒计时的表现数据（仅当前为到达任务且运行时每帧更新；否则发空数组）。
signal reach_zone_visuals_updated(zones: Array)


const TASK_DB_PATH: String = "res://resources/luban_json/tasks_db.json"
const _REACH_ZONE_PREVIEW_SCENE: PackedScene = preload(
	"res://src/content/scenes/play_scene/levels/reach_task_zone_location_preview.tscn"
)

const TASK_TYPE_KILL_MONSTER: int = 1
const TASK_TYPE_REACH_POINT: int = 2

const REWARD_GRANT_EACH_OBJECTIVE: int = 1
const REWARD_GRANT_ALL_COMPLETE: int = 2

## 仅作 [member _refresh_reach_radius_from_preview_scene] 失败时的兜底；正常以 [ReachTaskZoneLocationPreview] 场景里任务地点环导出为准。
const DEFAULT_REACH_RADIUS: float = 80.0
## 到达点需在判定圆内停留秒数（原 task_gameplay_constants，现仅此常量）。
const DEFAULT_REACH_STAY_SECONDS: float = 1.0
## 任务指引感叹号贴边留白像素（原 task_gameplay_constants）。
const DEFAULT_GUIDE_EDGE_PADDING: float = 28.0
## 任务指引刷新节流（秒）（原 task_gameplay_constants）。
const DEFAULT_GUIDE_REFRESH_INTERVAL: float = 0.05
## 击杀类任务：感叹号相对怪物根节点（通常为脚底）的世界坐标偏移（HUD 每帧跟随时叠加）。
const TASK_GUIDE_KILL_WORLD_OFFSET_Y: float = -44.0
## 到达类任务：相对地点坐标的世界偏移，使感叹号悬在目标点上方。
const TASK_GUIDE_REACH_WORLD_OFFSET_Y: float = -36.0

var _tasks_by_id: Dictionary = {}
var _objectives_by_task: Dictionary = {}
var _chains_by_level: Dictionary = {}

var _reach_radius: float = DEFAULT_REACH_RADIUS
var _reach_stay_seconds: float = DEFAULT_REACH_STAY_SECONDS
var _guide_edge_padding: float = DEFAULT_GUIDE_EDGE_PADDING
var _guide_refresh_interval: float = DEFAULT_GUIDE_REFRESH_INTERVAL

var _active_chain_rows: Array[Dictionary] = []
var _chain_index: int = -1
var _current_chain_row: Dictionary = {}
var _current_task: Dictionary = {}
var _current_objectives: Array[Dictionary] = []
var _active_spawned_enemies: Array[Node] = []
var _current_elapsed: float = 0.0
var _task_reward_dispatched: bool = false

var _running: bool = false
var _refresh_accum: float = 0.0

var _enemy_level_manager: Node = null
var _player: Node2D = null
var _reach_zone_visual_last_empty: bool = true


func _ready() -> void:
	set_process(false)


func start_for_level(
	level_cfg: LevelConfig,
	enemy_manager: Node,
	player: Node
) -> void:
	stop()
	_reload_task_db()
	_enemy_level_manager = enemy_manager
	_player = player as Node2D
	if _enemy_level_manager and _enemy_level_manager.has_signal("enemy_defeated"):
		var on_enemy_defeated := Callable(self, "_on_enemy_defeated")
		if not _enemy_level_manager.is_connected("enemy_defeated", on_enemy_defeated):
			_enemy_level_manager.connect("enemy_defeated", on_enemy_defeated)

	var level_id: int = _resolve_level_id(level_cfg)
	var chain_rows: Array = _chains_by_level.get(str(level_id), [])
	_active_chain_rows.clear()
	for row_variant in chain_rows:
		if row_variant is Dictionary:
			_active_chain_rows.append((row_variant as Dictionary).duplicate(true))
	_chain_rows_sort(_active_chain_rows)

	if _active_chain_rows.is_empty():
		_emit_task_hint_cleared()
		_emit_task_guide_markers([], _guide_edge_padding)
		_clear_reach_zone_visuals()
		return

	_running = true
	set_process(true)
	_chain_index = -1
	_advance_to_next_task()


func stop() -> void:
	if _enemy_level_manager and _enemy_level_manager.has_signal("enemy_defeated"):
		var on_enemy_defeated := Callable(self, "_on_enemy_defeated")
		if _enemy_level_manager.is_connected("enemy_defeated", on_enemy_defeated):
			_enemy_level_manager.disconnect("enemy_defeated", on_enemy_defeated)
	_enemy_level_manager = null

	_cleanup_current_task_runtime()
	_running = false
	_active_chain_rows.clear()
	_chain_index = -1
	_current_chain_row.clear()
	_current_task.clear()
	_current_objectives.clear()
	_current_elapsed = 0.0
	_task_reward_dispatched = false
	_refresh_accum = 0.0
	_emit_task_hint_cleared()
	_emit_task_guide_markers([], _guide_edge_padding)
	_clear_reach_zone_visuals()
	set_process(false)


func _process(delta: float) -> void:
	if not _running:
		return
	if _current_task.is_empty():
		return

	_current_elapsed += delta
	if _is_current_task_timeout():
		_finish_current_task(false)
		return

	match _get_current_task_type():
		TASK_TYPE_REACH_POINT:
			_update_reach_task(delta)

	_refresh_accum += delta
	if _refresh_accum >= _guide_refresh_interval:
		_refresh_accum = 0.0
		_emit_current_task_hint()

	_emit_reach_zone_visuals_if_needed()


func _clear_reach_zone_visuals() -> void:
	if not _reach_zone_visual_last_empty:
		_reach_zone_visual_last_empty = true
		_emit_reach_zone_visuals([])


func _emit_reach_zone_visuals_if_needed() -> void:
	if not _running or _current_task.is_empty() or _get_current_task_type() != TASK_TYPE_REACH_POINT:
		_clear_reach_zone_visuals()
		return
	_reach_zone_visual_last_empty = false
	var zones: Array = []
	var actor: Node2D = _resolve_player()
	for objective in _current_objectives:
		if bool(objective.get("completed", false)):
			continue
		var center := Vector2(
			_to_float(objective.get("x", 0.0), 0.0),
			_to_float(objective.get("y", 0.0), 0.0)
		)
		var player_inside: bool = false
		if actor != null:
			player_inside = actor.global_position.distance_to(center) <= _reach_radius
		zones.append(
			{
				"center": center,
				"radius": _reach_radius,
				"stay_elapsed": _to_float(objective.get("stay_elapsed", 0.0), 0.0),
				"stay_required": _reach_stay_seconds,
				"player_inside": player_inside,
			}
		)
	_emit_reach_zone_visuals(zones)


func _reload_task_db() -> void:
	_tasks_by_id.clear()
	_objectives_by_task.clear()
	_chains_by_level.clear()
	_reach_stay_seconds = DEFAULT_REACH_STAY_SECONDS
	_guide_edge_padding = DEFAULT_GUIDE_EDGE_PADDING
	_guide_refresh_interval = DEFAULT_GUIDE_REFRESH_INTERVAL

	var root_dict: Dictionary = {}
	var parsed_ok: bool = false
	if not FileAccess.file_exists(TASK_DB_PATH):
		push_warning("[LevelTaskManager] missing task db: %s" % TASK_DB_PATH)
	else:
		var file := FileAccess.open(TASK_DB_PATH, FileAccess.READ)
		if file == null:
			push_warning("[LevelTaskManager] failed to read task db: %s" % TASK_DB_PATH)
		else:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			if typeof(parsed) != TYPE_DICTIONARY:
				push_warning("[LevelTaskManager] invalid task db root")
			else:
				root_dict = parsed as Dictionary
				parsed_ok = true

	if parsed_ok:
		_load_task_base(root_dict.get("tasks", {}))
		_load_task_objectives(root_dict.get("task_objectives", []))
		_load_level_task_chains(root_dict.get("level_task_chains", []))

	_refresh_reach_radius_from_preview_scene()


func _load_task_base(raw_tasks: Variant) -> void:
	if typeof(raw_tasks) != TYPE_DICTIONARY:
		return
	for key_variant in (raw_tasks as Dictionary).keys():
		var row_variant: Variant = (raw_tasks as Dictionary).get(key_variant)
		if row_variant is Dictionary:
			var row: Dictionary = (row_variant as Dictionary).duplicate(true)
			var task_id: int = int(row.get("task_id", int(key_variant)))
			if task_id > 0:
				_tasks_by_id[str(task_id)] = row


func _load_task_objectives(raw_rows: Variant) -> void:
	if not (raw_rows is Array):
		return
	for row_variant in raw_rows as Array:
		if not (row_variant is Dictionary):
			continue
		var row: Dictionary = (row_variant as Dictionary).duplicate(true)
		var task_id: int = int(row.get("task_id", 0))
		if task_id <= 0:
			continue
		var task_key: String = str(task_id)
		if not _objectives_by_task.has(task_key):
			_objectives_by_task[task_key] = []
		var lst: Array = _objectives_by_task[task_key] as Array
		lst.append(row)
		_objectives_by_task[task_key] = lst
	for key_variant in _objectives_by_task.keys():
		var task_key: String = str(key_variant)
		var sorted_rows: Array = _objectives_by_task.get(task_key, [])
		sorted_rows.sort_custom(Callable(self, "_sort_objective_row"))
		_objectives_by_task[task_key] = sorted_rows


func _load_level_task_chains(raw_rows: Variant) -> void:
	if not (raw_rows is Array):
		return
	for row_variant in raw_rows as Array:
		if not (row_variant is Dictionary):
			continue
		var row: Dictionary = (row_variant as Dictionary).duplicate(true)
		var level_id: int = int(row.get("level_id", 0))
		if level_id <= 0:
			continue
		var level_key: String = str(level_id)
		if not _chains_by_level.has(level_key):
			_chains_by_level[level_key] = []
		var lst: Array = _chains_by_level[level_key] as Array
		lst.append(row)
		_chains_by_level[level_key] = lst
	for key_variant in _chains_by_level.keys():
		var level_key: String = str(key_variant)
		var sorted_rows: Array = _chains_by_level.get(level_key, [])
		_chain_rows_sort(sorted_rows)
		_chains_by_level[level_key] = sorted_rows


func _refresh_reach_radius_from_preview_scene() -> void:
	var inst: Node = _REACH_ZONE_PREVIEW_SCENE.instantiate()
	var prev: ReachTaskZoneLocationPreview = inst as ReachTaskZoneLocationPreview
	if prev == null:
		if inst != null:
			inst.queue_free()
		_reach_radius = DEFAULT_REACH_RADIUS
		push_warning(
			"[LevelTaskManager] reach_task_zone_location_preview.tscn root must be ReachTaskZoneLocationPreview"
		)
		return
	_reach_radius = ReachTaskZoneLocationPreview.gameplay_reach_radius_from_ring_exports(
		prev.任务地点环横向半径,
		prev.任务地点环纵向半径,
	)
	prev.queue_free()


func _resolve_level_id(level_cfg: LevelConfig) -> int:
	if level_cfg == null:
		return 0
	var candidates: PackedStringArray = PackedStringArray([str(level_cfg.resource_path), str(level_cfg.level_name)])
	for text in candidates:
		var trimmed: String = text.strip_edges()
		if trimmed == "":
			continue
		var base_name: String = trimmed.get_file().get_basename()
		if base_name == "":
			base_name = trimmed
		var digits: String = ""
		for i in range(base_name.length()):
			var ch: String = base_name.substr(i, 1)
			if ch >= "0" and ch <= "9":
				digits += ch
		if digits.is_valid_int():
			return int(digits)
	return 0


func _advance_to_next_task() -> void:
	_cleanup_current_task_runtime()
	_current_chain_row.clear()
	_current_task.clear()
	_current_objectives.clear()
	_current_elapsed = 0.0
	_task_reward_dispatched = false
	_refresh_accum = 0.0

	while true:
		_chain_index += 1
		if _chain_index >= _active_chain_rows.size():
			_running = false
			_emit_task_hint_cleared()
			_emit_task_guide_markers([], _guide_edge_padding)
			_clear_reach_zone_visuals()
			set_process(false)
			return

		var chain_row: Dictionary = _active_chain_rows[_chain_index]
		var task_id: int = int(chain_row.get("task_id", 0))
		if task_id <= 0:
			continue
		var task_key: String = str(task_id)
		if not _tasks_by_id.has(task_key):
			continue
		var task_row: Dictionary = (_tasks_by_id[task_key] as Dictionary).duplicate(true)
		if not _task_enabled(task_row):
			continue
		var objective_rows: Array = (_objectives_by_task.get(task_key, []) as Array).duplicate(true)
		if objective_rows.is_empty():
			continue

		_current_chain_row = chain_row.duplicate(true)
		_current_task = task_row
		_current_objectives = _build_runtime_objectives(objective_rows)
		_apply_progress_delta(_to_float(_current_chain_row.get("progress_on_start", 0.0), 0.0))

		if _get_current_task_type() == TASK_TYPE_KILL_MONSTER:
			_spawn_task_enemies()

		_emit_current_task_hint()
		_emit_current_guide_markers()
		if _all_objectives_completed():
			_finish_current_task(true)
		return


func _build_runtime_objectives(objective_rows: Array) -> Array[Dictionary]:
	var runtime_objectives: Array[Dictionary] = []
	for row_variant in objective_rows:
		if not (row_variant is Dictionary):
			continue
		var row: Dictionary = row_variant as Dictionary
		var objective: Dictionary = {
			"task_id": int(row.get("task_id", 0)),
			"objective_id": int(row.get("objective_id", 0)),
			"objective_order": int(row.get("objective_order", 0)),
			"x": _to_float(row.get("param_1_x", 0.0), 0.0),
			"y": _to_float(row.get("param_1_y", 0.0), 0.0),
			"monster_id": int(row.get("param_2_monster_id", 0)),
			"monster_level": maxi(1, int(row.get("param_2_monster_level", 1))),
			"completed": false,
			"stay_elapsed": 0.0,
			"spawned_enemy": null,
		}
		runtime_objectives.append(objective)
	return runtime_objectives


func _spawn_task_enemies() -> void:
	if _enemy_level_manager == null:
		push_warning("[LevelTaskManager] missing enemy manager; mark kill task objectives complete")
		for idx in range(_current_objectives.size()):
			var objective: Dictionary = _current_objectives[idx]
			objective["completed"] = true
			_current_objectives[idx] = objective
		return
	if not is_instance_valid(LevelGateway):
		push_warning("[LevelTaskManager] LevelGateway unavailable; mark kill task objectives complete")
		for idx in range(_current_objectives.size()):
			var objective: Dictionary = _current_objectives[idx]
			objective["completed"] = true
			_current_objectives[idx] = objective
		return

	var task_id: int = int(_current_task.get("task_id", 0))
	for idx in range(_current_objectives.size()):
		var objective: Dictionary = _current_objectives[idx]
		if bool(objective.get("completed", false)):
			continue
		var monster_id: int = int(objective.get("monster_id", 0))
		if monster_id <= 0:
			objective["completed"] = true
			_current_objectives[idx] = objective
			continue
		var pos := Vector2(
			_to_float(objective.get("x", 0.0), 0.0),
			_to_float(objective.get("y", 0.0), 0.0)
		)
		var spawn_metadata: Dictionary = {
			"task_id": task_id,
			"task_objective_id": int(objective.get("objective_id", 0)),
		}
		var spawned: Node = null
		spawned = LevelGateway.request_scripted_level_enemy_spawn(
			_enemy_level_manager,
			monster_id,
			pos,
			int(objective.get("monster_level", 1)),
			spawn_metadata
		)
		if spawned == null:
			push_warning("[LevelTaskManager] scripted spawn rejected by LevelGateway")
			objective["completed"] = true
		else:
			objective["spawned_enemy"] = spawned
			_active_spawned_enemies.append(spawned)
		_current_objectives[idx] = objective


func _update_reach_task(delta: float) -> void:
	var actor: Node2D = _resolve_player()
	if actor == null:
		return
	for idx in range(_current_objectives.size()):
		var objective: Dictionary = _current_objectives[idx]
		if bool(objective.get("completed", false)):
			continue
		var point := Vector2(_to_float(objective.get("x", 0.0), 0.0), _to_float(objective.get("y", 0.0), 0.0))
		var distance: float = actor.global_position.distance_to(point)
		if distance <= _reach_radius:
			var stay_elapsed: float = _to_float(objective.get("stay_elapsed", 0.0), 0.0) + delta
			objective["stay_elapsed"] = stay_elapsed
			_current_objectives[idx] = objective
			if stay_elapsed >= _reach_stay_seconds:
				_complete_objective(idx)
				if not _running:
					return
		else:
			if _to_float(objective.get("stay_elapsed", 0.0), 0.0) > 0.0:
				objective["stay_elapsed"] = 0.0
				_current_objectives[idx] = objective


func _complete_objective(idx: int) -> void:
	if idx < 0 or idx >= _current_objectives.size():
		return
	var objective: Dictionary = _current_objectives[idx]
	if bool(objective.get("completed", false)):
		return
	objective["completed"] = true
	objective["stay_elapsed"] = _reach_stay_seconds
	_current_objectives[idx] = objective

	if _reward_grant_mode() == REWARD_GRANT_EACH_OBJECTIVE:
		_grant_task_reward()

	if _all_objectives_completed():
		_finish_current_task(true)
		return

	_emit_current_task_hint()
	_emit_current_guide_markers()


func _finish_current_task(success: bool) -> void:
	if _current_task.is_empty():
		return

	if success:
		if _reward_grant_mode() == REWARD_GRANT_ALL_COMPLETE:
			_grant_task_reward()
		_apply_progress_delta(_to_float(_current_chain_row.get("progress_on_success", 0.0), 0.0))
	else:
		_apply_progress_delta(_to_float(_current_chain_row.get("progress_on_fail", 0.0), 0.0))

	_advance_to_next_task()


func _cleanup_current_task_runtime() -> void:
	for enemy_node: Node in _active_spawned_enemies:
		if not is_instance_valid(enemy_node):
			continue
		if _enemy_level_manager and is_instance_valid(LevelGateway):
			var ok: bool = LevelGateway.request_scripted_level_enemy_despawn(_enemy_level_manager, enemy_node)
			if not ok:
				push_warning("[LevelTaskManager] scripted despawn rejected by LevelGateway")
				enemy_node.queue_free()
		else:
			enemy_node.queue_free()
	_active_spawned_enemies.clear()

	for idx in range(_current_objectives.size()):
		var objective: Dictionary = _current_objectives[idx]
		objective["spawned_enemy"] = null
		_current_objectives[idx] = objective


func _on_enemy_defeated(enemy_node: Node) -> void:
	if _current_task.is_empty():
		return
	if _get_current_task_type() != TASK_TYPE_KILL_MONSTER:
		return
	if enemy_node == null:
		return

	var current_task_id: int = int(_current_task.get("task_id", 0))
	var killed_task_id: int = int(enemy_node.get_meta("task_id", -1))
	if killed_task_id != current_task_id:
		return

	var objective_id: int = int(enemy_node.get_meta("task_objective_id", -1))
	for idx in range(_current_objectives.size()):
		var objective: Dictionary = _current_objectives[idx]
		if int(objective.get("objective_id", -1)) != objective_id:
			continue
		_complete_objective(idx)
		break

	var alive_after: Array[Node] = []
	for node in _active_spawned_enemies:
		if node == enemy_node:
			continue
		if is_instance_valid(node):
			alive_after.append(node)
	_active_spawned_enemies = alive_after


func _emit_current_task_hint() -> void:
	if _current_task.is_empty():
		_emit_task_hint_cleared()
		return
	var title: String = _build_task_title()
	var detail: String = _build_task_detail()
	_emit_task_hint_updated(title, detail)


func _emit_current_guide_markers() -> void:
	if _current_task.is_empty():
		_emit_task_guide_markers([], _guide_edge_padding)
		return
	var markers: Array = []
	var task_type: int = _get_current_task_type()
	for objective in _current_objectives:
		if bool(objective.get("completed", false)):
			continue
		var fixed_xy := Vector2(
			_to_float(objective.get("x", 0.0), 0.0),
			_to_float(objective.get("y", 0.0), 0.0)
		)
		var follow: Node2D = null
		var offset := Vector2(0.0, TASK_GUIDE_REACH_WORLD_OFFSET_Y)
		if task_type == TASK_TYPE_KILL_MONSTER:
			offset = Vector2(0.0, TASK_GUIDE_KILL_WORLD_OFFSET_Y)
			var spawned_enemy: Node = objective.get("spawned_enemy", null) as Node
			if spawned_enemy and is_instance_valid(spawned_enemy) and spawned_enemy is Node2D:
				follow = spawned_enemy as Node2D
		markers.append({"follow": follow, "fixed": fixed_xy, "offset": offset})
	_emit_task_guide_markers(markers, _guide_edge_padding)


func _emit_task_hint_updated(title: String, detail: String) -> void:
	task_hint_updated.emit(title, detail)
	if is_instance_valid(LevelEventBus):
		LevelEventBus.emit_task_hint_updated(title, detail)


func _emit_task_hint_cleared() -> void:
	task_hint_cleared.emit()
	if is_instance_valid(LevelEventBus):
		LevelEventBus.emit_task_hint_cleared()


func _emit_task_guide_markers(markers: Array, edge_padding: float) -> void:
	task_guide_markers_changed.emit(markers, edge_padding)
	if is_instance_valid(LevelEventBus):
		LevelEventBus.emit_task_guide_markers_changed(markers, edge_padding)


func _emit_reach_zone_visuals(zones: Array) -> void:
	reach_zone_visuals_updated.emit(zones)
	if is_instance_valid(LevelEventBus):
		LevelEventBus.emit_reach_zone_visuals_updated(zones)


func _build_task_title() -> String:
	var desc: String = str(_current_task.get("task_desc", "")).strip_edges()
	if desc != "":
		return desc
	match _get_current_task_type():
		TASK_TYPE_KILL_MONSTER:
			return "击杀指定怪物"
		TASK_TYPE_REACH_POINT:
			return "到达指定地点"
		_:
			return "当前任务"


func _build_task_detail() -> String:
	var completed_count: int = 0
	for objective in _current_objectives:
		if bool(objective.get("completed", false)):
			completed_count += 1
	var total_count: int = _current_objectives.size()

	var prefix: String = "任务进度"
	match _get_current_task_type():
		TASK_TYPE_KILL_MONSTER:
			prefix = "击杀进度"
		TASK_TYPE_REACH_POINT:
			prefix = "到达进度"

	var detail: String = "%s：%d/%d" % [prefix, completed_count, total_count]
	var time_limit: float = _current_time_limit_seconds()
	if time_limit > 0.0:
		var remain: float = maxf(0.0, time_limit - _current_elapsed)
		detail += "  剩余 %.1fs" % remain
	return detail


func _grant_task_reward() -> void:
	if _current_task.is_empty():
		return
	if _reward_grant_mode() == REWARD_GRANT_ALL_COMPLETE and _task_reward_dispatched:
		return

	var reward_type: String = str(_current_task.get("reward_type", "")).strip_edges().to_upper()
	var reward_value_1: String = str(_current_task.get("reward_value_1", "")).strip_edges()
	var reward_value_2: int = floori(float(_current_task.get("reward_value_2", 0)))

	match reward_type:
		"", "NONE":
			pass
		"EXP":
			var exp_amount: int = reward_value_2
			if exp_amount <= 0 and reward_value_1.is_valid_int():
				exp_amount = int(reward_value_1)
			if exp_amount > 0:
				var actor: Node2D = _resolve_player()
				if actor != null and is_instance_valid(ProgressionGateway):
					ProgressionGateway.request_grant_experience(actor, exp_amount)
		"ITEM":
			if reward_value_1 != "":
				InventoryGateway.request_add_item(StringName(reward_value_1), maxi(1, reward_value_2))
		"PROGRESS":
			var delta: float = float(reward_value_2)
			if absf(delta) <= 0.0001:
				delta = _to_float(reward_value_1, 0.0)
			_apply_progress_delta(delta)
		_:
			push_warning("[LevelTaskManager] unknown reward_type: %s" % reward_type)

	if _reward_grant_mode() == REWARD_GRANT_ALL_COMPLETE:
		_task_reward_dispatched = true


func _task_enabled(task_row: Dictionary) -> bool:
	var enabled_variant: Variant = task_row.get("is_enabled", true)
	match typeof(enabled_variant):
		TYPE_BOOL:
			return enabled_variant
		TYPE_INT, TYPE_FLOAT:
			return int(enabled_variant) != 0
		TYPE_STRING:
			var t: String = str(enabled_variant).strip_edges().to_lower()
			return t in ["1", "true", "yes", "y", "on"]
		_:
			return true


func _reward_grant_mode() -> int:
	var mode_variant: Variant = _current_task.get("reward_grant_mode", REWARD_GRANT_ALL_COMPLETE)
	match typeof(mode_variant):
		TYPE_INT, TYPE_FLOAT:
			return int(mode_variant)
		TYPE_STRING:
			var mode_text: String = str(mode_variant).strip_edges().to_upper()
			if mode_text in ["PER_OBJECTIVE", "PER_POINT", "EACH_OBJECTIVE"]:
				return REWARD_GRANT_EACH_OBJECTIVE
			if mode_text in ["ALL_COMPLETE", "TASK_COMPLETE", "ALL"]:
				return REWARD_GRANT_ALL_COMPLETE
	return REWARD_GRANT_ALL_COMPLETE


func _get_current_task_type() -> int:
	var task_type_variant: Variant = _current_task.get("task_type", 0)
	match typeof(task_type_variant):
		TYPE_INT, TYPE_FLOAT:
			return int(task_type_variant)
		TYPE_STRING:
			var t: String = str(task_type_variant).strip_edges().to_upper()
			if t in ["KILL", "KILL_MONSTER", "KILL_MONSTERS"]:
				return TASK_TYPE_KILL_MONSTER
			if t in ["REACH", "REACH_POINT", "REACH_LOCATION"]:
				return TASK_TYPE_REACH_POINT
	return 0


func _resolve_player() -> Node2D:
	if _player and is_instance_valid(_player):
		return _player
	_player = get_tree().get_first_node_in_group("character") as Node2D
	return _player


func _current_time_limit_seconds() -> float:
	if _current_chain_row.is_empty():
		return 0.0
	return _to_float(_current_chain_row.get("time_limit_seconds", 0.0), 0.0)


func _is_current_task_timeout() -> bool:
	var time_limit: float = _current_time_limit_seconds()
	return time_limit > 0.0 and _current_elapsed >= time_limit


func _all_objectives_completed() -> bool:
	if _current_objectives.is_empty():
		return false
	for objective in _current_objectives:
		if not bool(objective.get("completed", false)):
			return false
	return true


func _apply_progress_delta(delta: float) -> void:
	if absf(delta) <= 0.0001:
		return
	if is_instance_valid(LevelGateway):
		var ok: bool = LevelGateway.request_add_level_progress(delta)
		if not ok:
			push_warning("[LevelTaskManager] LevelGateway rejected progress delta")
		return
	push_warning("[LevelTaskManager] LevelGateway missing; progress delta dropped")


func _to_float(value: Variant, default_value: float) -> float:
	match typeof(value):
		TYPE_FLOAT:
			return value
		TYPE_INT:
			return float(value)
		TYPE_STRING:
			var txt: String = str(value).strip_edges()
			if txt == "":
				return default_value
			if txt.is_valid_float() or txt.is_valid_int():
				return float(txt)
	return default_value


func _sort_objective_row(a: Dictionary, b: Dictionary) -> bool:
	var a_order: int = int(a.get("objective_order", 0))
	var b_order: int = int(b.get("objective_order", 0))
	if a_order == b_order:
		return int(a.get("objective_id", 0)) < int(b.get("objective_id", 0))
	return a_order < b_order


func _sort_chain_row(a: Dictionary, b: Dictionary) -> bool:
	var a_chain: int = int(a.get("chain_id", 0))
	var b_chain: int = int(b.get("chain_id", 0))
	if a_chain == b_chain:
		return int(a.get("task_order", 0)) < int(b.get("task_order", 0))
	return a_chain < b_chain


func _chain_rows_sort(rows: Array) -> void:
	rows.sort_custom(Callable(self, "_sort_chain_row"))
