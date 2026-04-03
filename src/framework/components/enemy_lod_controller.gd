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
@export var disable_enemy_body_collision_outside_radius: bool = true
@export var crowd_collision_radius: float = 260.0
@export var visual_range_margin: float = 96.0

## 每多少帧才重算一次与玩家的距离（_process）
@export var distance_check_every_n_frames: int = 6

## 关闭 LOD（测试或特殊怪）
@export var disable_lod: bool = false

var _enemy: Enemy = null
var _fsm: FiniteStateMachine = null
## 与 [member distance_check_every_n_frames] 取模，错开全场景同帧算距离造成的尖峰
var _lod_process_phase: int = 0
var _current_interval: int = -1
var _current_enemy_body_collision_enabled: bool = true


func _ready() -> void:
	var ent: Entity = NodeUtils.get_first_parent_of_type(self, Entity) as Entity
	if ent == null:
		return
	_enemy = ent as Enemy
	_fsm = ent.get_component(FiniteStateMachine) as FiniteStateMachine
	if disable_lod:
		set_process(false)
		if _fsm != null and is_instance_valid(_fsm):
			_fsm.set_lod_interval(1)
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
	if d_sq < near_radius * near_radius:
		interval = maxi(1, near_interval)
	elif d_sq < medium_radius * medium_radius:
		interval = maxi(1, medium_interval)
	else:
		interval = maxi(1, far_interval)

	var enemy_body_collision_enabled: bool = true
	if disable_enemy_body_collision_outside_radius and crowd_collision_radius > 0.0:
		enemy_body_collision_enabled = _is_inside_camera_visual_range(ent)
		if not enemy_body_collision_enabled:
			enemy_body_collision_enabled = d_sq < crowd_collision_radius * crowd_collision_radius

	if interval != _current_interval:
		_current_interval = interval
		if _fsm != null and is_instance_valid(_fsm):
			_fsm.set_lod_interval(interval)

	if enemy_body_collision_enabled != _current_enemy_body_collision_enabled:
		_current_enemy_body_collision_enabled = enemy_body_collision_enabled
		if _enemy != null and is_instance_valid(_enemy):
			_enemy.set_enemy_body_collision_enabled(enemy_body_collision_enabled)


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
