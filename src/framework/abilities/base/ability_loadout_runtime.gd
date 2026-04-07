## Ability loadout helpers.
##
## Keeps slot assignment and UI-facing loadout queries outside the main
## controller so cast runtime and progression logic can evolve separately.
class_name AbilityLoadoutRuntime
extends RefCounted


static func collect_child_abilities(controller: AbilityController) -> void:
	controller.abilities.clear()
	for child: Node in controller.get_children():
		if child is Ability:
			controller.abilities.push_back(child)


static func auto_fill_slots(controller: AbilityController) -> void:
	var used: Dictionary = {}
	for slot_ability in [
		controller.basic_attack,
		controller.passive_ability,
		controller.slot_1,
		controller.slot_2,
		controller.slot_3,
		controller.slot_4,
		controller.slot_reload,
		controller.slot_interaction,
		controller.slot_d,
	]:
		if slot_ability != null:
			used[slot_ability] = true

	var candidates: Array[Ability] = []
	for ability: Ability in controller.abilities:
		if ability == null or ability == controller.basic_attack or ability == controller.passive_ability:
			continue
		if used.has(ability):
			continue
		candidates.append(ability)

	var idx: int = 0
	if controller.slot_1 == null and idx < candidates.size():
		controller.slot_1 = candidates[idx]
		idx += 1
	if controller.slot_2 == null and idx < candidates.size():
		controller.slot_2 = candidates[idx]
		idx += 1
	if controller.slot_3 == null and idx < candidates.size():
		controller.slot_3 = candidates[idx]
		idx += 1
	if controller.slot_4 == null and idx < candidates.size():
		controller.slot_4 = candidates[idx]
		idx += 1
	if controller.slot_reload == null and idx < candidates.size():
		controller.slot_reload = candidates[idx]
		idx += 1
	if controller.slot_interaction == null and idx < candidates.size():
		controller.slot_interaction = candidates[idx]
		idx += 1
	if controller.slot_d == null and idx < candidates.size():
		controller.slot_d = candidates[idx]
		idx += 1


static func get_ability_by_slot(controller: AbilityController, slot: AbilityController.Slot) -> Ability:
	match slot:
		AbilityController.Slot.PASSIVE:
			return controller.passive_ability
		AbilityController.Slot.SLOT_1:
			return controller.slot_1
		AbilityController.Slot.SLOT_2:
			return controller.slot_2
		AbilityController.Slot.SLOT_3:
			return controller.slot_3
		AbilityController.Slot.SLOT_4:
			return controller.slot_4
		AbilityController.Slot.SLOT_RELOAD:
			return controller.slot_reload
		AbilityController.Slot.SLOT_INTERACTION:
			return controller.slot_interaction
		AbilityController.Slot.SLOT_D:
			return controller.slot_d
		_:
			return null


static func get_key_for_slot(controller: AbilityController, slot: AbilityController.Slot) -> StringName:
	match slot:
		AbilityController.Slot.SLOT_1:
			return controller.key_1
		AbilityController.Slot.SLOT_2:
			return controller.key_2
		AbilityController.Slot.SLOT_3:
			return controller.key_3
		AbilityController.Slot.SLOT_4:
			return controller.key_4
		AbilityController.Slot.SLOT_RELOAD:
			return controller.key_reload
		AbilityController.Slot.SLOT_INTERACTION:
			return controller.key_interaction
		AbilityController.Slot.SLOT_D:
			return controller.key_d
		_:
			return &""


static func get_ui_slot_data(controller: AbilityController) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if controller.passive_ability:
		result.append({
			"slot": AbilityController.Slot.PASSIVE,
			"ability": controller.passive_ability,
			"key": &""
		})

	var slots := [
		[AbilityController.Slot.SLOT_1, controller.slot_1],
		[AbilityController.Slot.SLOT_2, controller.slot_2],
		[AbilityController.Slot.SLOT_3, controller.slot_3],
		[AbilityController.Slot.SLOT_4, controller.slot_4],
		[AbilityController.Slot.SLOT_RELOAD, controller.slot_reload],
		[AbilityController.Slot.SLOT_INTERACTION, controller.slot_interaction],
		[AbilityController.Slot.SLOT_D, controller.slot_d],
	]

	for item in slots:
		var slot: AbilityController.Slot = item[0]
		var ability: Ability = item[1]
		if ability:
			result.append({
				"slot": slot,
				"ability": ability,
				"key": get_key_for_slot(controller, slot),
				"skill_id": ability.stats.skill_id if ability.stats else &""
			})
	return result


static func get_all_abilities(controller: AbilityController) -> Array[Ability]:
	var list: Array[Ability] = []
	for ability: Ability in controller.abilities:
		if ability:
			list.append(ability)
	for slot in [
		controller.passive_ability,
		controller.basic_attack,
		controller.slot_1,
		controller.slot_2,
		controller.slot_3,
		controller.slot_4,
		controller.slot_reload,
		controller.slot_interaction,
		controller.slot_d,
	]:
		var ability: Ability = slot
		if ability and not list.has(ability):
			list.append(ability)
	return list


static func get_ui_abilities(controller: AbilityController) -> Array[Ability]:
	var list: Array[Ability] = []
	for ability: Ability in controller.abilities:
		if ability != controller.basic_attack:
			list.append(ability)
	return list
