## Ability progression helpers.
##
## Keeps upgrade state and skill progression bookkeeping outside the main
## controller so the controller can stay as a façade over smaller runtimes.
class_name AbilityProgressionRuntime
extends RefCounted


static func initialize_skill_progression(
	controller: AbilityController,
	initial_skill_points: int,
	upgrade_cost: int
) -> void:
	controller.available_skill_points = maxi(0, initial_skill_points)
	controller.upgrade_cost_constant = maxi(0, upgrade_cost)
	build_skill_states(controller)
	ProgressionEventBus.skill_points_changed.emit(controller.entity, controller.available_skill_points)
	recompute_upgrade_states(controller, true)


static func grant_skill_points(controller: AbilityController, points: int) -> void:
	if points <= 0:
		return
	controller.available_skill_points = maxi(0, controller.available_skill_points + points)
	ProgressionEventBus.skill_points_changed.emit(controller.entity, controller.available_skill_points)
	recompute_upgrade_states(controller, true)


static func try_upgrade_skill(controller: AbilityController, skill_id: StringName) -> bool:
	if skill_id.is_empty() or not controller._skill_states.has(skill_id):
		return false
	var state: Dictionary = controller._skill_states[skill_id]
	var current_skill_level: int = int(state.get("current_level", 0))
	var skill_max_level: int = int(state.get("max_level", 1))
	if current_skill_level >= skill_max_level:
		return false
	var cost: int = maxi(0, controller.upgrade_cost_constant)
	if controller.available_skill_points < cost:
		return false

	controller.available_skill_points = maxi(0, controller.available_skill_points - cost)
	var old_level: int = current_skill_level
	var new_level: int = clampi(current_skill_level + 1, 1, skill_max_level)
	state["current_level"] = new_level
	controller._skill_states[skill_id] = state
	controller.apply_skill_level_stats(skill_id, new_level)
	ProgressionEventBus.skill_level_changed.emit(controller.entity, skill_id, old_level, new_level)
	ProgressionEventBus.skill_points_changed.emit(controller.entity, controller.available_skill_points)
	recompute_upgrade_states(controller, true)
	controller.register_embedded_passive_hooks()
	return true


static func get_all_skill_states(controller: AbilityController) -> Dictionary:
	return controller._skill_states.duplicate(true)


static func get_skill_level(controller: AbilityController, skill_id: StringName) -> int:
	if skill_id.is_empty() or not controller._skill_states.has(skill_id):
		return 0
	var state: Dictionary = controller._skill_states[skill_id]
	return maxi(0, int(state.get("current_level", 0)))


static func build_skill_states(controller: AbilityController) -> void:
	controller._skill_states.clear()
	var skill_repo: Node = controller._get_skill_repository()
	if skill_repo == null:
		return

	var slot_data: Array[Dictionary] = controller.get_ui_slot_data()
	for item in slot_data:
		var ability: Ability = item.get("ability", null)
		if ability == null or ability.stats == null:
			continue
		var skill_id: StringName = ability.stats.skill_id
		if skill_id.is_empty():
			continue
		var init_level: int = skill_repo.get_skill_initial_level(skill_id)
		var max_skill_level: int = skill_repo.get_skill_max_level(skill_id)
		var skill_type: StringName = controller._resolve_skill_type(ability.stats, skill_repo, skill_id)
		var current_skill_level: int = init_level
		if skill_type == &"basic_attack":
			continue
		if skill_type == &"passive_ability" or skill_type == &"hero_passive_skill":
			current_skill_level = maxi(1, init_level)
			max_skill_level = current_skill_level
		else:
			current_skill_level = 0
		if current_skill_level <= 0 and controller.entity is Enemy:
			current_skill_level = maxi(1, init_level)
		controller._skill_states[skill_id] = {
			"current_level": current_skill_level,
			"max_level": max_skill_level,
			"can_upgrade": false
		}
		if current_skill_level > 0:
			controller.apply_skill_level_stats(skill_id, current_skill_level)


static func recompute_upgrade_states(controller: AbilityController, should_emit: bool) -> void:
	var any_can_upgrade: bool = false
	var need_cost: int = maxi(0, controller.upgrade_cost_constant)
	for skill_id in controller._skill_states.keys():
		var state: Dictionary = controller._skill_states[skill_id]
		var current_skill_level: int = int(state.get("current_level", 0))
		var skill_max_level: int = int(state.get("max_level", 1))
		var can_upgrade: bool = current_skill_level < skill_max_level and controller.available_skill_points >= need_cost
		state["can_upgrade"] = can_upgrade
		controller._skill_states[skill_id] = state
		any_can_upgrade = any_can_upgrade or can_upgrade
		if should_emit:
			ProgressionEventBus.skill_upgrade_state_changed.emit(
				controller.entity,
				skill_id,
				can_upgrade,
				current_skill_level,
				skill_max_level
			)
	if controller.global_can_upgrade != any_can_upgrade:
		controller.global_can_upgrade = any_can_upgrade
		ProgressionEventBus.global_skill_upgrade_state_changed.emit(
			controller.entity,
			controller.global_can_upgrade
		)
