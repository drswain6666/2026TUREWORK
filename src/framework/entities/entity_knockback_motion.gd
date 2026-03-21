## 击退运动：每帧将 [member Entity.knockback_velocity] 叠加到 [member CharacterBody2D.velocity]，再对击退向量做向零衰减。
## [br]僵直计时与 [method CharacterBody2D.move_and_slide] 仍由 [Entity] 在 [method Entity._physics_process] 中调度。
extends RefCounted
class_name EntityKnockbackMotion

## 长度低于此阈值时视为已无击退，直接清零，避免残余抖动
const ZERO_LENGTH_THRESHOLD: float = 1.0


static func integrate(entity: Entity, delta: float) -> void:
	var kb: Vector2 = entity.knockback_velocity
	if kb.length() > ZERO_LENGTH_THRESHOLD:
		# 直接叠加到本帧 velocity；僵直时基础 velocity 通常已被 FSM / Mover 清零
		entity.velocity += kb
		entity.knockback_velocity = kb.lerp(Vector2.ZERO, entity.knockback_drag * delta)
	else:
		entity.knockback_velocity = Vector2.ZERO
