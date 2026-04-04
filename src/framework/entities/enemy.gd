## 敌对实体 (Enemy Entity)
## 继承自 Entity，专门用于处理敌对目标的逻辑，如 AI 行为、自动寻路等。
class_name Enemy
extends Entity


var enemy_stats: EnemyStats:
	get: return stats as EnemyStats

## 目标玩家引用（默认追击 character 组首个节点）
var character: Node2D
## 避免 [method _physics_process] 每帧 [method get_component](FiniteStateMachine)
var _fsm_cached: FiniteStateMachine = null
var _enemy_body_collision_enabled: bool = true

## 限频更新寻路目标，避免每帧重算路径造成性能尖峰
var _last_path_update_time: float = 0.0
const PATH_UPDATE_INTERVAL: float = 0.2

const _CCComponentScript = preload("res://src/framework/components/cc_component.gd")
const _EnemyLODControllerScript = preload("res://src/framework/components/enemy_lod_controller.gd")

## 击退结束后若与其他怪物重叠，沿分离方向小步推开（步数与步长）
const _POST_KNOCKBACK_SEPARATION_STEPS: int = 8
const _POST_KNOCKBACK_SEPARATION_STEP: float = 3.5

## 将实体逻辑朝向对准 [param target]（用于近战出手前转身，与 [AbilityTargetSearcher.apply_facing_to_primary_target] 规则一致）。
static func face_toward_target(ent: Entity, target: Node2D) -> void:
	if ent == null or target == null or not is_instance_valid(target):
		return
	var tpos: Vector2 = target.get_physics_position() if target is Entity else target.global_position
	var dir: Vector2 = (tpos - ent.get_physics_position()).normalized()
	if dir.length() > 0.1:
		ent.facing_direction = dir


## 初始化敌人基础状态并加入 enemy 分组。
func _ready() -> void:
	super._ready()
	
	character = get_tree().get_first_node_in_group("character") as Node2D
	add_to_group("enemy")
	_fsm_cached = get_component(FiniteStateMachine) as FiniteStateMachine
	var lod: Node = _EnemyLODControllerScript.new()
	lod.name = "EnemyLODController"
	add_child(lod)
	_apply_skill_priority_profile_from_stats()
	call_deferred("_connect_cc_component")


func _apply_skill_priority_profile_from_stats() -> void:
	var ac := get_component(AbilityController) as AbilityController
	if ac == null:
		return
	var es := enemy_stats
	if es != null and es.skill_priority_profile != null:
		ac.enemy_skill_priority_profile = es.skill_priority_profile
		ac.invalidate_enemy_auto_cast_abilities_cache()


func is_flying_enemy() -> bool:
	return enemy_stats != null and int(enemy_stats.movement_type) == int(EnemyStats.MovementType.FLYING)


## 配置敌人碰撞层与传感器掩码。
func set_enemy_body_collision_enabled(enabled: bool) -> void:
	if _enemy_body_collision_enabled == enabled:
		return
	_enemy_body_collision_enabled = enabled
	_refresh_enemy_collision_mask()


func _refresh_enemy_collision_mask() -> void:
	var flying: bool = is_flying_enemy()
	var mask_layers: Array[int] = []
	if not flying:
		mask_layers.append(CollisionConfig.LAYER_CHARACTER)
		mask_layers.append(CollisionConfig.LAYER_WORLD)
	if _enemy_body_collision_enabled:
		mask_layers.append(CollisionConfig.get_enemy_body_layer(flying))
	collision_mask = CollisionConfig.mask(mask_layers)


func _setup_collision_identity() -> void:
	# 怪物身份：第 4 格
	collision_layer = CollisionConfig.get_enemy_body_mask(is_flying_enemy())
	
	_refresh_enemy_collision_mask()
	
	# 怪物的传感器视力：看英雄(2)
	var sensor = get_component(SensorComponent)
	if sensor:
		sensor.collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER)


func _connect_cc_component() -> void:
	var cc_comp: Node = get_component(_CCComponentScript) as Node
	if cc_comp == null:
		return
	if cc_comp.has_signal("cc_started") and not cc_comp.cc_started.is_connected(_on_cc_started):
		cc_comp.cc_started.connect(_on_cc_started)
	if cc_comp.has_signal("cc_ended") and not cc_comp.cc_ended.is_connected(_on_cc_ended):
		cc_comp.cc_ended.connect(_on_cc_ended)


## 击退结束：恢复完整碰撞掩码后再分离，避免压在另一只怪身上。
func _on_cc_ended(type: int) -> void:
	if type != CCComponent.Type.KNOCKBACK:
		return
	call_deferred("_try_separate_from_enemy_overlap_after_knockback")


func _try_separate_from_enemy_overlap_after_knockback() -> void:
	if not is_instance_valid(self) or is_dead:
		return
	var col_shape: CollisionShape2D = get_node_or_null("PhysicsCollision") as CollisionShape2D
	if col_shape == null or col_shape.shape == null:
		return
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space == null:
		return
	for _step in _POST_KNOCKBACK_SEPARATION_STEPS:
		var qp: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
		qp.shape = col_shape.shape
		qp.transform = col_shape.global_transform
		qp.collision_mask = CollisionConfig.get_enemy_body_mask(is_flying_enemy())
		qp.collide_with_areas = false
		qp.collide_with_bodies = true
		qp.exclude = [get_rid()]
		var hits: Array = space.intersect_shape(qp, 32)
		if hits.is_empty():
			break
		var net: Vector2 = Vector2.ZERO
		for h: Variant in hits:
			var c: Variant = h.get("collider", null)
			if c == null or c == self:
				continue
			if c is Node2D and (c as Node2D).is_in_group("enemy"):
				var other_pos: Vector2 = (c as Node2D).global_position
				if c is Entity:
					other_pos = (c as Entity).get_physics_position()
				var away: Vector2 = get_physics_position() - other_pos
				if away.length() < 0.5:
					away = Vector2(1.0, 0.0)
				net += away.normalized()
		if net.length() < 0.01:
			break
		move_and_collide(net.normalized() * _POST_KNOCKBACK_SEPARATION_STEP)


func _on_cc_started(type: int) -> void:
	var fsm_comp: FiniteStateMachine = get_component(FiniteStateMachine) as FiniteStateMachine
	if fsm_comp == null:
		return
	if type == CCComponent.Type.KNOCKBACK:
		fsm_comp.change_state("knockback")


## 无 FSM 时的兜底 AI：追击玩家并在近距触发普攻。
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	
	if is_dead: return

	# 如果有状态机，逻辑由状态机接管
	if _fsm_cached == null or not is_instance_valid(_fsm_cached):
		_fsm_cached = get_component(FiniteStateMachine) as FiniteStateMachine
	if _fsm_cached != null:
		return

	# --- Legacy Logic (如果没有挂载 FSM 节点则执行) ---
	# 动作锁定检查
	if is_acting:
		if get_component(MoverComponent):
			get_component(MoverComponent).stop()
		return

	if character != null:
		var direction = Vector2.ZERO
		
		# 获取目标的 PhysicsCollision 位置用于距离判定
		var target_pos: Vector2 = character.global_position
		if character is Entity:
			target_pos = character.get_physics_position()

		var pathfinding_comp = get_component(PathfindingComponent)
		if pathfinding_comp:
			_last_path_update_time += delta
			if _last_path_update_time >= PATH_UPDATE_INTERVAL:
				pathfinding_comp.set_target_position(target_pos)
				_last_path_update_time = 0.0

			var stop_dist = 20.0
			if get_physics_position().distance_squared_to(target_pos) > stop_dist * stop_dist:
				var next_path_pos: Vector2 = pathfinding_comp.get_next_path_position()
				direction = get_physics_position().direction_to(next_path_pos)
				if get_component(MoverComponent): get_component(MoverComponent).move_in_direction(direction)
			else:
				if get_component(MoverComponent): get_component(MoverComponent).stop()
				facing_direction = (target_pos - get_physics_position()).normalized()
				var ac = get_component(AbilityController)
				if ac: ac.trigger_ability_by_idx(0)
		else:
			direction = get_physics_position().direction_to(target_pos)
			var stop_dist = 20.0
			if get_physics_position().distance_squared_to(target_pos) > stop_dist * stop_dist:
				if get_component(MoverComponent): get_component(MoverComponent).move_in_direction(direction)
			else:
				if get_component(MoverComponent): get_component(MoverComponent).stop()
				facing_direction = direction
				var ac = get_component(AbilityController)
				if ac: ac.trigger_ability_by_idx(0)
