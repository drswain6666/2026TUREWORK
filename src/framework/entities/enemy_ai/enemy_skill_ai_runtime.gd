class_name EnemySkillAIRuntime
extends RefCounted

const SelectorScript := preload("res://src/framework/entities/enemy_ai/enemy_skill_selector.gd")


static func get_probe_target(controller: AbilityController) -> Node:
	if controller == null:
		return null

	if controller.basic_attack:
		var basic_target: Node = controller.get_basic_attack_target()
		if basic_target != null and is_instance_valid(basic_target):
			_set_sensed_target(controller, basic_target)
			return basic_target

	for ability: Ability in SelectorScript.get_auto_cast_abilities(controller):
		if ability == null:
			continue
		var found: Array = controller.get_ability_targets(ability)
		if found.is_empty():
			continue
		var sensed: Node = found[0] as Node
		_set_sensed_target(controller, sensed)
		return sensed

	_set_sensed_target(controller, null)
	return null


static func select_and_lock(controller: AbilityController, preferred_targets: Array[Node]) -> Ability:
	if not _is_enemy_alive(controller):
		controller.clear_enemy_skill_lock()
		_set_locked_skill(controller, null)
		return null
	if controller.should_defer_enemy_skill_request():
		controller.clear_enemy_skill_lock()
		_set_locked_skill(controller, null)
		return null

	var picked: Ability = SelectorScript.select_next_skill(controller, preferred_targets)
	if picked == null:
		controller.clear_enemy_skill_lock()
		_set_locked_skill(controller, null)
		return null

	controller.set_enemy_skill_lock(picked)
	_set_locked_skill(controller, picked)
	return picked


static func reselect_lock_during_chase(controller: AbilityController, preferred_targets: Array[Node]) -> void:
	if not _is_enemy_alive(controller):
		return
	if controller.should_defer_enemy_skill_request():
		return

	var current: Ability = get_locked_skill(controller)
	var picked: Ability = SelectorScript.select_next_skill(controller, preferred_targets)
	if picked == null:
		return
	if current != null and picked.get_instance_id() == current.get_instance_id():
		return

	controller.set_enemy_skill_lock(picked)
	_set_locked_skill(controller, picked)


static func release_lock(controller: AbilityController) -> void:
	if controller == null:
		return
	controller.clear_enemy_skill_lock()
	_set_locked_skill(controller, null)


static func get_locked_skill(controller: AbilityController) -> Ability:
	if controller == null:
		return null
	return controller.get_enemy_skill_lock()


static func get_target(controller: AbilityController) -> Node2D:
	var lock: Ability = get_locked_skill(controller)
	if lock == null:
		return null
	var found: Array = controller.get_ability_targets(lock)
	if found.is_empty():
		return null
	return found[0] as Node2D


static func get_attack_range(controller: AbilityController) -> float:
	var lock: Ability = get_locked_skill(controller)
	if lock == null:
		return 0.0
	return controller.get_ability_range(lock)


static func get_tracking_range(controller: AbilityController) -> float:
	var lock: Ability = get_locked_skill(controller)
	if lock == null or lock.stats == null:
		return 0.0
	return lock.stats.tracking_range


static func get_sensor_range(controller: AbilityController) -> float:
	return SelectorScript.get_max_tracking_range(controller)


static func is_locked_cast_finished(controller: AbilityController) -> bool:
	var lock: Ability = get_locked_skill(controller)
	if lock == null:
		return true
	return not lock.is_casting


static func trigger_locked_skill(controller: AbilityController, target: Node2D) -> void:
	var lock: Ability = get_locked_skill(controller)
	if lock == null:
		return
	if controller == null or controller.entity == null or not is_instance_valid(controller.entity):
		return

	var target_id: int = 0
	if target != null and is_instance_valid(target):
		target_id = target.get_instance_id()

	var intent: CombatIntent = CombatIntent.cast_ability_by_instance(
		controller.entity.get_instance_id(),
		lock.get_instance_id(),
		CombatIntent.Source.AI,
		target_id
	)
	CombatInputGateway.submit_intent(intent)


static func _is_enemy_alive(controller: AbilityController) -> bool:
	if controller == null or controller.entity == null or not is_instance_valid(controller.entity):
		return false
	if not (controller.entity is Enemy):
		return false
	if controller.entity.get("is_dead") != null and controller.entity.is_dead:
		return false
	return true


static func _set_sensed_target(controller: AbilityController, target: Node) -> void:
	if controller == null or controller.entity == null:
		return
	if not controller.entity.has_method("get_combat_blackboard"):
		return

	var bb: CombatBlackboard = controller.entity.get_combat_blackboard() as CombatBlackboard
	if bb == null:
		return

	var sensed_id: int = 0
	if target != null and is_instance_valid(target):
		sensed_id = target.get_instance_id()
	bb.set_sensed_primary_target_id(sensed_id, CombatBlackboard.Writer.AI)


static func _set_locked_skill(controller: AbilityController, ability: Ability) -> void:
	if controller == null or controller.entity == null:
		return
	if not controller.entity.has_method("get_combat_blackboard"):
		return

	var bb: CombatBlackboard = controller.entity.get_combat_blackboard() as CombatBlackboard
	if bb == null:
		return

	var lock_id: int = 0
	if ability != null and is_instance_valid(ability):
		lock_id = ability.get_instance_id()
	bb.set_locked_ability_instance_id(lock_id, CombatBlackboard.Writer.AI)
