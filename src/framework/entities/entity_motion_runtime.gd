## Entity motion helpers.
##
## Keeps knockback-mask rules and physics-frame integration out of Entity.
class_name EntityMotionRuntime
extends RefCounted

const _EntityKnockbackMotionScript = preload("res://src/framework/entities/entity_knockback_motion.gd")
const IDLE_VELOCITY_ZERO_THRESHOLD: float = 0.1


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
	if entity is Enemy:
		var enemy: Enemy = entity as Enemy
		if enemy != null and enemy.is_flying_enemy():
			# 飞行怪与地面怪分层；移动中去掉 ENEMY 以免与地面体积反复挤压（身体在 FLYING 层仍可与同类作用）
			return entity.collision_mask & ~CollisionConfig.layer(CollisionConfig.LAYER_ENEMY)
		# 地面怪：移动中必须保留怪-怪碰撞，否则寻路/追击时会互相穿透叠在一起
		return entity.collision_mask
	return entity.collision_mask


static func _should_skip_motion_step(entity: Entity) -> bool:
	if entity.knockback_velocity.length() > entity.KNOCKBACK_VELOCITY_ZERO_THRESHOLD:
		return false
	if entity.velocity.length() > IDLE_VELOCITY_ZERO_THRESHOLD:
		return false
	entity.velocity = Vector2.ZERO
	return true


static func physics_process(entity: Entity, delta: float) -> void:
	if entity.is_dead:
		return

	if entity.stun_timer > 0:
		entity.stun_timer -= delta
	if entity.is_motion_frozen() and entity.knockback_velocity.length() <= entity.KNOCKBACK_VELOCITY_ZERO_THRESHOLD:
		entity.velocity = Vector2.ZERO
		return

	var saved_collision_mask: int = entity.collision_mask
	entity.collision_mask = get_physics_mask_for_movement(entity)

	_EntityKnockbackMotionScript.integrate(entity, delta)
	if _should_skip_motion_step(entity):
		entity.collision_mask = saved_collision_mask
		return

	entity.move_and_slide()

	entity.collision_mask = saved_collision_mask

	if entity.knockback_velocity.length() > entity.KNOCKBACK_VELOCITY_ZERO_THRESHOLD and entity.get_slide_collision_count() > 0:
		if not knockback_passes_through_world(entity):
			entity.knockback_velocity = Vector2.ZERO
			entity.velocity = Vector2.ZERO
