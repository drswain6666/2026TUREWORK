## 按 [LevelConfig.chest_schedules] 在专用宝箱点刷新宝箱
class_name ChestLevelManager
extends Node

const _SCHED_SCRIPT: Script = preload("res://src/framework/level/chest_spawn_schedule_config.gd")

var _level_config: LevelConfig = null
var _entity_layer: Node2D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _timers: Array[Timer] = []


func _ready() -> void:
	_rng.randomize()


func start_for_level(level_cfg: LevelConfig, entity_layer: Node2D) -> void:
	stop()
	_level_config = level_cfg
	_entity_layer = entity_layer
	if _level_config == null or _entity_layer == null:
		return
	for s: Resource in _level_config.chest_schedules:
		if s == null or s.get_script() != _SCHED_SCRIPT:
			continue
		_arm_schedule(s)


func stop() -> void:
	for t: Timer in _timers:
		if is_instance_valid(t):
			t.queue_free()
	_timers.clear()
	_level_config = null
	_entity_layer = null


func _arm_schedule(sch: Resource) -> void:
	if not sch.is_valid_config():
		return
	var tm: int = int(sch.time_mode)
	if tm == 0:
		var tv: float = float(sch.time_value)
		if tv <= 0.0001:
			call_deferred("_spawn_for_schedule_deferred", sch)
		else:
			_add_timer(tv, true, sch)
	elif tm == 1:
		var iv: float = maxf(0.1, float(sch.time_value))
		_add_timer(iv, false, sch)


func _add_timer(wait_seconds: float, one_shot: bool, sch: Resource) -> void:
	var t: Timer = Timer.new()
	t.wait_time = wait_seconds
	t.one_shot = one_shot
	t.timeout.connect(_on_chest_timer_timeout.bind(sch))
	add_child(t)
	_timers.append(t)
	t.start()


func _on_chest_timer_timeout(sch: Resource) -> void:
	_spawn_for_schedule(sch)


func _spawn_for_schedule_deferred(sch: Resource) -> void:
	_spawn_for_schedule(sch)


func _spawn_for_schedule(sch: Resource) -> void:
	if _level_config == null or _entity_layer == null:
		return
	var ids: PackedStringArray = sch.parse_spawn_point_id_list()
	var positions: Array[Vector2] = _level_config.get_chest_spawn_points_by_ids(ids)
	if positions.is_empty():
		push_warning("[ChestLevelManager] no chest spawn positions for schedule_id=%d" % int(sch.schedule_id))
		return
	var path: String = str(sch.chest_scene_path).strip_edges()
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		push_warning("[ChestLevelManager] invalid chest_scene_path: %s" % path)
		return
	var sm: int = int(sch.spawn_mode)
	if sm == 0:
		for p: Vector2 in positions:
			_spawn_one(scene, p)
	elif sm == 1:
		if _rng.randf() > clampf(float(sch.probability), 0.0, 1.0):
			return
		var pick: Vector2 = positions[_rng.randi_range(0, positions.size() - 1)]
		_spawn_one(scene, pick)


func _spawn_one(scene: PackedScene, global_pos: Vector2) -> void:
	var inst: Node = scene.instantiate()
	if inst == null:
		return
	_entity_layer.add_child(inst)
	if inst is Node2D:
		(inst as Node2D).global_position = global_pos
