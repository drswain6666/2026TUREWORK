class_name Enemy
extends Entity

@export var affected_by_player_vision: bool = true

var enemy_stats: EnemyStats:
	get:
		return stats as EnemyStats


func is_affected_by_player_vision() -> bool:
	return affected_by_player_vision

var character: Node2D
var _fsm_cached: FiniteStateMachine = null
var _enemy_body_collision_enabled: bool = true

const _CCComponentScript = preload("res://src/framework/components/cc_component.gd")
const _EnemyLODControllerScript = preload("res://src/framework/components/enemy_lod_controller.gd")

const _POST_KNOCKBACK_SEPARATION_STEPS: int = 8
const _POST_KNOCKBACK_SEPARATION_STEP: float = 3.5


static func face_toward_target(ent: Entity, target: Node2D) -> void:
	if ent == null or target == null or not is_instance_valid(target):
		return
	var tpos: Vector2 = target.get_physics_position() if target is Entity else target.global_position
	var dir: Vector2 = (tpos - ent.get_physics_position()).normalized()
	if dir.length() > 0.1:
		ent.facing_direction = dir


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
	var ac: AbilityController = get_component(AbilityController) as AbilityController
	if ac == null:
		return
	var es: EnemyStats = enemy_stats
	if es != null and es.skill_priority_profile != null:
		ac.enemy_skill_priority_profile = es.skill_priority_profile
		ac.invalidate_enemy_auto_cast_abilities_cache()


func is_flying_enemy() -> bool:
	return enemy_stats != null and int(enemy_stats.movement_type) == int(EnemyStats.MovementType.FLYING)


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
	collision_layer = CollisionConfig.get_enemy_body_mask(is_flying_enemy())
	_refresh_enemy_collision_mask()
	var sensor: SensorComponent = get_component(SensorComponent) as SensorComponent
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


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
