## 敌人 AI 距离分级（LOD）：按与玩家的距离降低 FSM 更新频率（节流 [method State.physics_update]）。
## [br]移动仍由 [MoverComponent] 每物理帧处理；**不关闭** [SensorComponent.monitoring]，否则 [method AbilityController.get_basic_attack_target] 在远距恒为 null，idle 无法转入 chase。
class_name EnemyLODController
extends Node

@export_group("距离档（像素）")
@export var near_radius: float = 500.0
@export var medium_radius: float = 1200.0

@export_group("FSM 帧间隔（越大 AI 越省，1=每物理帧）")
@export var near_interval: int = 1
@export var medium_interval: int = 4
@export var far_interval: int = 16

@export_group("Crowd Physics")
## 为 true 时：在玩家一定距离外（或可见怪数量超限时）关闭怪与怪之间的 CharacterBody 碰撞，减轻大卡司物理开销，但会导致远处怪互相穿透、易堆叠。[br]默认 false：始终保持怪间碰撞，避免「没有碰撞」的观感。
@export var disable_enemy_body_collision_outside_radius: bool = false
@export var crowd_collision_radius: float = 260.0
@export var visual_range_margin: float = 320.0

@export_group("Visible Budget")
@export var full_detail_radius: float = 200.0
@export var max_full_detail_visible_enemies: int = 12
@export var max_medium_detail_visible_enemies: int = 24
@export var max_collision_visible_enemies: int = 8
@export var visual_medium_interval: int = 2
@export var visual_crowd_interval: int = 6

@export_group("Simulation Budget")
@export var max_active_enemies: int = 60
@export var inactive_interval: int = 24
@export var freeze_inactive_enemy_motion: bool = true
@export var disable_inactive_enemy_sensor: bool = true

## 每多少帧才重算一次与玩家的距离（_process）
@export var distance_check_every_n_frames: int = 6

## 关闭 LOD（测试或特殊怪）
@export var disable_lod: bool = false

var _enemy: Enemy = null
var _fsm: FiniteStateMachine = null
var _sensor: SensorComponent = null
var _mover: MoverComponent = null
## 与 [member distance_check_every_n_frames] 取模，错开全场景同帧算距离造成的尖峰
var _lod_process_phase: int = 0
var _current_interval: int = -1
var _current_enemy_body_collision_enabled: bool = true
var _current_simulation_active: bool = true

static var _active_enemy_rank_frame: int = -1
static var _active_enemy_rank_by_id: Dictionary = {}
static var _visible_enemy_rank_frame: int = -1
static var _visible_enemy_rank_by_id: Dictionary = {}


func _ready() -> void:
	var ent: Entity = NodeUtils.get_first_parent_of_type(self, Entity) as Entity
	if ent == null:
		return
	_enemy = ent as Enemy
	_fsm = ent.get_component(FiniteStateMachine) as FiniteStateMachine
	_sensor = ent.get_component(SensorComponent) as SensorComponent
	_mover = ent.get_component(MoverComponent) as MoverComponent
	_apply_level_config_overrides()
	if disable_lod:
		set_process(false)
		if _fsm != null and is_instance_valid(_fsm):
			_fsm.set_lod_interval(1)
		_apply_simulation_active_state(true)
		if _enemy != null and is_instance_valid(_enemy):
			_enemy.set_enemy_body_collision_enabled(true)
		return
	var step: int = maxi(1, distance_check_every_n_frames)
	_lod_process_phase = int(abs(hash(get_instance_id()))) % step
	set_process(true)
	_update_lod()


func _process(_delta: float) -> void:
	if disable_lod:
		return
	var step: int = maxi(1, distance_check_every_n_frames)
	if (Engine.get_process_frames() + _lod_process_phase) % step != 0:
		return
	_update_lod()


func _update_lod() -> void:
	var ent: Entity = NodeUtils.get_first_parent_of_type(self, Entity) as Entity
	if ent == null or not is_instance_valid(ent) or ent.is_dead:
		return
	var tree: SceneTree = ent.get_tree()
	if tree == null:
		return
	var player: Node2D = tree.get_first_node_in_group("character") as Node2D
	if player == null or not is_instance_valid(player):
		return

	var d_sq: float = ent.global_position.distance_squared_to(player.global_position)
	var interval: int
	var inside_visual: bool = _is_inside_camera_visual_range(ent)
	var visible_rank: int = -1
	var active_rank: int = _get_active_enemy_rank(ent, player)
	var simulation_active: bool = max_active_enemies <= 0 or (active_rank >= 0 and active_rank < max_active_enemies)
	var full_detail_sq: float = full_detail_radius * full_detail_radius
	if not simulation_active:
		interval = maxi(1, inactive_interval)
	elif inside_visual:
		visible_rank = _get_visible_enemy_rank(ent, player)
		if d_sq < full_detail_sq or (visible_rank >= 0 and visible_rank < max_full_detail_visible_enemies):
			interval = maxi(1, near_interval)
		elif visible_rank >= 0 and visible_rank < max_medium_detail_visible_enemies:
			interval = maxi(2, visual_medium_interval)
		else:
			interval = maxi(visual_crowd_interval, medium_interval)
	elif d_sq < near_radius * near_radius:
		interval = maxi(1, near_interval)
	elif d_sq < medium_radius * medium_radius:
		interval = maxi(visual_medium_interval, medium_interval)
	else:
		interval = maxi(1, far_interval)

	# 非活跃怪若关闭怪间碰撞，冻结体仍会互相穿透叠在一起；活跃怪仍可走 crowd 优化。
	var enemy_body_collision_enabled: bool = true
	if simulation_active and disable_enemy_body_collision_outside_radius and crowd_collision_radius > 0.0:
		if inside_visual:
			enemy_body_collision_enabled = d_sq < full_detail_sq
			if not enemy_body_collision_enabled and visible_rank >= 0:
				enemy_body_collision_enabled = visible_rank < max_collision_visible_enemies
		else:
			enemy_body_collision_enabled = d_sq < crowd_collision_radius * crowd_collision_radius

	if interval != _current_interval:
		_current_interval = interval
		if _fsm != null and is_instance_valid(_fsm):
			_fsm.set_lod_interval(interval)

	_apply_simulation_active_state(simulation_active)

	if enemy_body_collision_enabled != _current_enemy_body_collision_enabled:
		_current_enemy_body_collision_enabled = enemy_body_collision_enabled
		if _enemy != null and is_instance_valid(_enemy):
			_enemy.set_enemy_body_collision_enabled(enemy_body_collision_enabled)


func _apply_simulation_active_state(active: bool) -> void:
	if _current_simulation_active == active:
		return
	_current_simulation_active = active
	if _enemy == null or not is_instance_valid(_enemy):
		return

	if not active:
		if _fsm != null and is_instance_valid(_fsm) and _fsm.current_state != null:
			var state_name: String = String(_fsm.current_state.name).to_lower()
			if state_name != "idle":
				_fsm.change_state("idle")
		if _mover != null and is_instance_valid(_mover):
			_mover.stop()
		if freeze_inactive_enemy_motion:
			_enemy.set_motion_frozen(true)
		if disable_inactive_enemy_sensor and _sensor != null and is_instance_valid(_sensor):
			_sensor.clear_perception_cache()
			_sensor.monitoring = false
		return

	if freeze_inactive_enemy_motion:
		_enemy.set_motion_frozen(false)
	if disable_inactive_enemy_sensor and _sensor != null and is_instance_valid(_sensor):
		_sensor.monitoring = true
		_sensor.mark_perception_dirty()


func _get_active_enemy_rank(ent: Entity, player: Node2D) -> int:
	_refresh_active_enemy_ranks(player, ent)
	return int(_active_enemy_rank_by_id.get(ent.get_instance_id(), -1))


func _refresh_active_enemy_ranks(player: Node2D, sample_ent: Entity) -> void:
	var frame: int = Engine.get_process_frames()
	if _active_enemy_rank_frame == frame:
		return
	_active_enemy_rank_frame = frame
	_active_enemy_rank_by_id.clear()
	if player == null or sample_ent == null or not is_instance_valid(sample_ent):
		return
	var tree: SceneTree = sample_ent.get_tree()
	if tree == null:
		return

	var ranked: Array = []
	for node: Node in tree.get_nodes_in_group("enemy"):
		var enemy: Enemy = node as Enemy
		if enemy == null or not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var d_sq: float = enemy.global_position.distance_squared_to(player.global_position)
		var insert_idx: int = ranked.size()
		while insert_idx > 0 and float(ranked[insert_idx - 1]["d_sq"]) > d_sq:
			insert_idx -= 1
		ranked.insert(insert_idx, {"id": enemy.get_instance_id(), "d_sq": d_sq})

	var rank: int = 0
	for item: Dictionary in ranked:
		_active_enemy_rank_by_id[int(item["id"])] = rank
		rank += 1


func _get_visible_enemy_rank(ent: Entity, player: Node2D) -> int:
	_refresh_visible_enemy_ranks(player, ent)
	return int(_visible_enemy_rank_by_id.get(ent.get_instance_id(), -1))


func _refresh_visible_enemy_ranks(player: Node2D, sample_ent: Entity) -> void:
	var frame: int = Engine.get_process_frames()
	if _visible_enemy_rank_frame == frame:
		return
	_visible_enemy_rank_frame = frame
	_visible_enemy_rank_by_id.clear()
	if player == null or sample_ent == null or not is_instance_valid(sample_ent):
		return
	var tree: SceneTree = sample_ent.get_tree()
	if tree == null:
		return

	var ranked: Array = []
	for node: Node in tree.get_nodes_in_group("enemy"):
		var enemy: Enemy = node as Enemy
		if enemy == null or not is_instance_valid(enemy) or enemy.is_dead:
			continue
		if not _is_inside_camera_visual_range(enemy):
			continue
		var d_sq: float = enemy.global_position.distance_squared_to(player.global_position)
		var insert_idx: int = ranked.size()
		while insert_idx > 0 and float(ranked[insert_idx - 1]["d_sq"]) > d_sq:
			insert_idx -= 1
		ranked.insert(insert_idx, {"id": enemy.get_instance_id(), "d_sq": d_sq})

	var rank: int = 0
	for item: Dictionary in ranked:
		_visible_enemy_rank_by_id[int(item["id"])] = rank
		rank += 1


func _is_inside_camera_visual_range(ent: Entity) -> bool:
	if ent == null or not is_instance_valid(ent):
		return false
	var viewport: Viewport = ent.get_viewport()
	if viewport == null:
		return false
	var camera: Camera2D = viewport.get_camera_2d()
	if camera == null or not is_instance_valid(camera):
		return false
	var half_extents: Vector2 = viewport.get_visible_rect().size * camera.zoom * 0.5
	half_extents += Vector2.ONE * maxf(0.0, visual_range_margin)
	var camera_rect := Rect2(camera.global_position - half_extents, half_extents * 2.0)
	return camera_rect.has_point(ent.global_position)


func _apply_level_config_overrides() -> void:
	var cfg: LevelConfig = _resolve_level_config()
	if cfg == null:
		return
	near_radius = cfg.enemy_near_radius
	medium_radius = cfg.enemy_medium_radius
	near_interval = cfg.enemy_near_interval
	medium_interval = cfg.enemy_medium_interval
	far_interval = cfg.enemy_far_interval
	crowd_collision_radius = cfg.enemy_crowd_collision_radius
	visual_range_margin = cfg.enemy_visual_range_margin
	full_detail_radius = cfg.enemy_full_detail_radius
	max_full_detail_visible_enemies = cfg.enemy_max_full_detail_visible
	max_medium_detail_visible_enemies = cfg.enemy_max_medium_detail_visible
	max_collision_visible_enemies = cfg.enemy_max_collision_visible
	visual_medium_interval = cfg.enemy_visual_medium_interval
	visual_crowd_interval = cfg.enemy_visual_crowd_interval
	max_active_enemies = cfg.resolve_max_active_enemies()
	inactive_interval = cfg.resolve_inactive_enemy_interval()
	freeze_inactive_enemy_motion = cfg.freeze_inactive_enemy_motion
	disable_inactive_enemy_sensor = cfg.disable_inactive_enemy_sensor


func _resolve_level_config() -> LevelConfig:
	if _enemy == null or not is_instance_valid(_enemy):
		return null
	var tree: SceneTree = _enemy.get_tree()
	if tree == null:
		return null
	var current_scene: Node = tree.current_scene
	var play_scene: PlayScene = current_scene as PlayScene
	if play_scene == null:
		return null
	var level_manager: Node = play_scene.get_level_manager()
	if level_manager == null or not ("level_config" in level_manager):
		return null
	return level_manager.level_config as LevelConfig
