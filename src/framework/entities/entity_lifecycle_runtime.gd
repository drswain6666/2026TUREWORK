## Entity lifecycle runtime helpers.
##
## Centralizes damage source tracking, death and revive flow so Entity can
## stay thin while its public API remains unchanged.
class_name EntityLifecycleRuntime
extends RefCounted

const ShieldComponentScript: Script = preload("res://src/framework/components/shield_component.gd")
const EnergyComponentScript: Script = preload("res://src/framework/components/energy_component.gd")
const StaminaComponentScript: Script = preload("res://src/framework/components/stamina_component.gd")
const AbilityControllerScript: Script = preload("res://src/framework/abilities/base/ability_controller.gd")
const _EntityCollisionLifecycleScript = preload("res://src/framework/entities/entity_collision_lifecycle.gd")
const _EntityDamageApplierScript = preload("res://src/framework/entities/entity_damage_applier.gd")
const _EntityKillRewardScript = preload("res://src/framework/entities/entity_kill_reward.gd")
const _EntityCorpseCleanupScript = preload("res://src/framework/entities/entity_corpse_cleanup.gd")


static func apply_damage(entity: Entity, damage: float, damage_data: DamageData = null) -> void:
	if damage_data and is_instance_valid(damage_data.source_node):
		entity._last_damage_source = damage_data.source_node
	if damage_data and not damage_data.source_skill_id.is_empty():
		entity._last_damage_skill_id = damage_data.source_skill_id
	if damage_data:
		if damage_data.direction.length() > 0.1:
			entity._last_damage_hit_direction = damage_data.direction.normalized()
		else:
			entity._last_damage_hit_direction = Vector2.ZERO
	_EntityDamageApplierScript.apply_damage(entity, damage, damage_data)


static func heal(entity: Entity, amount: float) -> void:
	var comp: HealthComponent = entity.get_component(HealthComponent) as HealthComponent
	if entity.is_dead or comp == null:
		return
	comp.heal(amount)


static func die(entity: Entity, entity_ref: Node = null) -> void:
	if entity_ref == null:
		entity_ref = entity
	if entity.is_dead and entity_ref == entity:
		return

	entity.is_dead = true
	entity.died.emit(entity)
	_emit_enemy_slain(entity)
	if is_instance_valid(entity._last_damage_source):
		_EntityKillRewardScript.try_grant_from_enemy_death(entity.stats, entity._last_damage_source)
	entity.play_anim("die", true)

	var buff_comp: BuffComponent = entity.get_component(BuffComponent) as BuffComponent
	if buff_comp:
		buff_comp.dispel(-1)

	var energy_comp: Node = entity.get_component(EnergyComponentScript)
	if energy_comp:
		energy_comp.on_owner_died()
	var stamina_comp: Node = entity.get_component(StaminaComponentScript)
	if stamina_comp:
		stamina_comp.on_owner_died()
	var hp_comp: HealthComponent = entity.get_component(HealthComponent) as HealthComponent
	if hp_comp and hp_comp.has_method("on_owner_died"):
		hp_comp.on_owner_died()
	var ability_controller: Node = entity.get_component(AbilityControllerScript)
	if ability_controller and ability_controller.has_method("on_owner_died"):
		ability_controller.on_owner_died()

	_EntityCollisionLifecycleScript.disable_for_death(entity)
	if entity.should_cleanup_on_death:
		cleanup_corpse(entity)


static func revive(entity: Entity) -> void:
	entity.is_dead = false
	entity.is_acting = false
	entity.knockback_velocity = Vector2.ZERO
	entity.stun_timer = 0.0
	entity.modulate.a = 1.0
	entity._last_damage_hit_direction = Vector2.ZERO

	var hp_comp: HealthComponent = entity.get_component(HealthComponent) as HealthComponent
	if hp_comp:
		hp_comp.current_health = entity.stats.max_health if entity.stats else 100.0
		hp_comp.health_changed.emit(hp_comp.current_health, hp_comp.max_health)
		if hp_comp.has_method("on_owner_revived"):
			hp_comp.on_owner_revived()

	var shield_comp: Node = entity.get_component(ShieldComponentScript)
	if shield_comp:
		shield_comp.reset_to_initial()
	var energy_comp: Node = entity.get_component(EnergyComponentScript)
	if energy_comp:
		energy_comp.on_owner_revived()
	var stamina_comp: Node = entity.get_component(StaminaComponentScript)
	if stamina_comp:
		stamina_comp.on_owner_revived()

	entity._setup_collision_identity()
	_EntityCollisionLifecycleScript.restore_after_revive(entity)
	var visual: Node = entity.get_visual()
	if visual and visual.has_method("set_death_sequence_tint"):
		visual.call("set_death_sequence_tint", false)

	var fsm_comp: FiniteStateMachine = entity.get_component(FiniteStateMachine) as FiniteStateMachine
	if fsm_comp:
		fsm_comp.change_state("idle")

	var ac: Node = entity.get_component(AbilityControllerScript)
	if ac:
		if ac.has_method("on_owner_died"):
			ac.on_owner_died()
		ac.activate_passive()
		if ac.has_method("register_embedded_passive_hooks"):
			ac.call_deferred("register_embedded_passive_hooks")

	entity.play_anim("idle")


static func cleanup_corpse(entity: Entity) -> void:
	_EntityCorpseCleanupScript.schedule(entity)


static func _emit_enemy_slain(entity: Entity) -> void:
	if not entity.is_in_group("enemy") or not is_instance_valid(entity._last_damage_source):
		return

	var killed_by_basic: bool = false
	if entity._last_damage_source.has_method("get_component"):
		var ac: AbilityController = entity._last_damage_source.get_component(AbilityControllerScript) as AbilityController
		if ac and ac.basic_attack and ac.basic_attack.stats:
			var basic_id: StringName = ac.basic_attack.stats.skill_id
			killed_by_basic = not basic_id.is_empty() and entity._last_damage_skill_id == basic_id
	CombatEventBus.emit_enemy_slain(entity, entity._last_damage_source, killed_by_basic)
