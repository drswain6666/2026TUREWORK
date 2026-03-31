## 实体受击伤害结算：僵直、击退、防御减免、护盾、扣血，并发射 [signal Entity.damaged]。
## [br]最后攻击者记录由 [Entity.apply_damage] 在调用本类前写入。
extends RefCounted
class_name EntityDamageApplier

const ShieldComponentScript = preload("res://src/framework/components/shield_component.gd")
const CCComponentScript = preload("res://src/framework/components/cc_component.gd")


static func apply_damage(entity: Entity, damage: float, damage_data: DamageData = null) -> void:
	var hp_comp: HealthComponent = entity.get_component(HealthComponent) as HealthComponent
	if entity.is_dead or hp_comp == null:
		return

	# 仅当打击效果配置了 stun_duration 才僵直，避免受击默认顿一下
	if damage_data and damage_data.hit_effect and damage_data.hit_effect.stun_duration > 0.0:
		entity.stun_timer = maxf(entity.stun_timer, damage_data.hit_effect.stun_duration)

	# knockback_force 来自 DamageData（由 Hitbox、AbilityApplyDamage 等写入）
	if damage_data and damage_data.knockback_force > 0.0 and damage_data.direction.length() > 0.01:
		var cc_comp: Node = entity.get_component(CCComponentScript) as Node
		if cc_comp and cc_comp.has_method("apply_knockback"):
			cc_comp.call("apply_knockback", damage_data.direction, damage_data.knockback_force)
		else:
			entity.knockback_velocity += damage_data.direction * damage_data.knockback_force

	var final_damage: float = damage
	var damage_type: DamageType.Type = DamageType.Type.PHYSICAL
	if damage_data:
		damage_type = damage_data.damage_type as DamageType.Type

	if damage_type == DamageType.Type.PHYSICAL:
		var defense: float = entity.get_stat(StatType.Type.DEFENSE)
		var defense_multiplier: float = DamageCalculator.calculate_defense_multiplier(defense)
		final_damage = damage * defense_multiplier

	final_damage = float(int(round(final_damage)))
	if damage_data:
		damage_data.amount = final_damage

	var remaining_damage: float = final_damage
	var shield_comp: Node = entity.get_component(ShieldComponentScript)
	if shield_comp:
		if _is_enemy_damage_source(entity, damage_data):
			shield_comp.notify_enemy_damage_taken()
		remaining_damage = shield_comp.apply_damage(final_damage)

	if remaining_damage > 0.0:
		hp_comp.apply_damage(remaining_damage)
	entity.damaged.emit(final_damage, damage_data)


static func _is_enemy_damage_source(entity: Entity, damage_data: DamageData) -> bool:
	if damage_data == null:
		return false
	if not is_instance_valid(damage_data.source_node):
		return false

	var source: Node = damage_data.source_node
	if source == entity:
		return false

	if entity.is_in_group("character"):
		return source.is_in_group("enemy")
	if entity.is_in_group("enemy"):
		return source.is_in_group("character")
	return false
