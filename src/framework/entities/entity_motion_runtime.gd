## Entity motion helpers.
##
## Keeps knockback-mask rules and physics-frame integration out of Entity.
class_name EntityMotionRuntime
extends RefCounted

const _EntityKnockbackMotionScript = preload("res://src/framework/entities/entity_knockback_motion.gd")


static func knockback_passes_through_world(entity: Entity) -> bool:
	var es: EnemyStats = entity.stats as EnemyStats
	if es == null:
		return false
	return int(es.movement_type) == int(EnemyStats.MovementType.FLYING)


static func get_physics_mask_for_movement(entity: Entity) -> int:
	if entity.knockback_velocity.length() > entity.KNOCKBACK_VELOCITY_ZERO_THRESHOLD:
		if knockback_passes_through_world(entity):
			return entity.collision_mask
		return CollisionConfig.mask([CollisionConfig.LAYER_WORLD])
	return entity.collision_mask


static func physics_process(entity: Entity, delta: float) -> void:
	if entity.is_dead:
		return

	if entity.stun_timer > 0:
		entity.stun_timer -= delta

	var saved_collision_mask: int = entity.collision_mask
	entity.collision_mask = get_physics_mask_for_movement(entity)

	_EntityKnockbackMotionScript.integrate(entity, delta)
	entity.move_and_slide()

	entity.collision_mask = saved_collision_mask

	if entity.knockback_velocity.length() > entity.KNOCKBACK_VELOCITY_ZERO_THRESHOLD and entity.get_slide_collision_count() > 0:
		if not knockback_passes_through_world(entity):
			entity.knockback_velocity = Vector2.ZERO
			entity.velocity = Vector2.ZERO
