class_name AbilitySetupRuntime
extends RefCounted

const GameDataScript = preload("res://src/core/runtime/game_data.gd")


static func ready(controller: AbilityController) -> void:
	# 优先绑定逻辑实体根：父链中若存在「非 Entity 的 CharacterBody2D」夹在 Controller 与根之间，
	# 取第一个 CharacterBody2D 会指向错误宿主（无 facing_direction / get_component 等），Hitbox 与上下文 caster 会不一致。
	var ent: Node = NodeUtils.get_first_parent_of_type(controller, Entity)
	controller.entity = ent if ent != null else NodeUtils.get_first_parent_of_type(controller, CharacterBody2D)

	AbilityLoadoutRuntime.collect_child_abilities(controller)
	controller._auto_fill_slots()
	controller.invalidate_enemy_auto_cast_abilities_cache()

	if controller.basic_attack == null and controller.abilities.size() > 0:
		controller.basic_attack = controller.abilities[0]

	for ability in controller._get_all_abilities():
		controller._apply_initial_stats(ability)

	controller._sync_sensor_range()
	controller._bind_basic_attack_phase_signal()

	controller.call_deferred("activate_passive")
	controller.call_deferred("_register_embedded_passive_hooks")
	controller.call_deferred("_bind_stat_container_for_range_cache")
	controller.set_process(false)


static func register_embedded_passive_hooks(controller: AbilityController) -> void:
	if controller.entity == null:
		return

	if controller.basic_attack:
		controller.basic_attack.register_embedded_passives(controller.entity)

	for ability in [
		controller.slot_1,
		controller.slot_2,
		controller.slot_3,
		controller.slot_4,
		controller.slot_reload,
		controller.slot_interaction,
		controller.slot_d,
	]:
		if ability == null or ability.stats == null:
			continue
		var skill_id: StringName = ability.stats.skill_id
		if skill_id.is_empty():
			continue
		if controller.get_skill_level(skill_id) <= 0:
			ability.unregister_embedded_passives()
			continue
		ability.register_embedded_passives(controller.entity)


static func exit_tree(controller: AbilityController) -> void:
	controller.invalidate_enemy_auto_cast_abilities_cache()
	controller._unbind_stat_container_for_range_cache()


static func activate_passive(controller: AbilityController) -> void:
	if controller.passive_ability == null:
		return
	if controller.entity == null:
		return
	controller.passive_ability.activate(controller.entity)


static func get_skill_repository() -> Node:
	return GameDataScript.get_skill_repository()


static func resolve_skill_type(
	stats: AbilityStats,
	skill_repo: Node,
	skill_id: StringName
) -> StringName:
	if stats != null and stats.has_method("get_skill_type"):
		var from_stats: StringName = stats.get_skill_type()
		if not from_stats.is_empty():
			return from_stats
	if skill_repo != null and skill_repo.has_method("get_skill_type"):
		return skill_repo.get_skill_type(skill_id)
	return &"active_skill"


static func is_basic_attack_ability(controller: AbilityController, ability: Ability) -> bool:
	if ability == null:
		return false
	if ability == controller.basic_attack:
		return true
	if ability.stats == null:
		return false
	return (
		resolve_skill_type(ability.stats, get_skill_repository(), ability.stats.skill_id)
		== &"basic_attack"
	)


static func is_passive_ability(_controller: AbilityController, ability: Ability) -> bool:
	if ability == null or ability.stats == null:
		return false
	var skill_type: StringName = resolve_skill_type(
		ability.stats,
		get_skill_repository(),
		ability.stats.skill_id
	)
	return (
		skill_type == &"passive_ability"
		or skill_type == &"hero_passive_skill"
		or skill_type == &"passive_skill"
	)
