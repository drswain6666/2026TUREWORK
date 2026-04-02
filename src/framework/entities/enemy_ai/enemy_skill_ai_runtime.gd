## 敌人主动技能 AI：意图提交（锁定技能 → 用其射程追击 → attack 施放 → 结束后重选）。
## 追击态内可周期性 [method reselect_lock_during_chase]，使高优先级技能（如自身增益）在仍追近战目标时也能插队。
class_name EnemySkillAIRuntime
extends RefCounted

const _SelectorScript = preload("res://src/framework/entities/enemy_ai/enemy_skill_selector.gd")
const _CastScript = preload("res://src/framework/abilities/base/ability_cast_runtime.gd")


## 用于感知/选技能的探测目标：优先普攻搜索，否则按自动施法列表逐个 [method AbilityController.get_ability_targets]。
static func get_probe_target(controller: AbilityController) -> Node:
	if controller.basic_attack:
		var t: Node = controller.get_basic_attack_target()
		if t != null and is_instance_valid(t):
			return t
	for ability: Ability in _SelectorScript.get_auto_cast_abilities(controller):
		if ability == null:
			continue
		var found: Array = controller.get_ability_targets(ability)
		if not found.is_empty():
			return found[0] as Node
	return null


## 按优先级选技能并写入 [member AbilityController._enemy_skill_lock]；失败时清空锁。
static func select_and_lock(controller: AbilityController, preferred_targets: Array[Node]) -> Ability:
	if not _is_enemy_alive(controller):
		controller.clear_enemy_skill_lock()
		return null
	if _CastScript.should_defer_enemy_skill_request(controller):
		controller.clear_enemy_skill_lock()
		return null
	var picked: Ability = _SelectorScript.select_next_skill(controller, preferred_targets)
	if picked == null:
		controller.clear_enemy_skill_lock()
		return null
	controller.set_enemy_skill_lock(picked)
	return picked


## 追击途中按 [EnemySkillSelector.select_next_skill] 重算意图锁；仅当选中技能与当前锁不同且非 null 时更新。
## 重算失败或 defer 时保留原锁，避免每帧抖动或误清空。
static func reselect_lock_during_chase(
	controller: AbilityController,
	preferred_targets: Array[Node]
) -> void:
	if not _is_enemy_alive(controller):
		return
	if _CastScript.should_defer_enemy_skill_request(controller):
		return
	var current: Ability = get_locked_skill(controller)
	var picked: Ability = _SelectorScript.select_next_skill(controller, preferred_targets)
	if picked == null:
		return
	if current != null and picked.get_instance_id() == current.get_instance_id():
		return
	controller.set_enemy_skill_lock(picked)


static func release_lock(controller: AbilityController) -> void:
	controller.clear_enemy_skill_lock()


static func get_locked_skill(controller: AbilityController) -> Ability:
	return controller.get_enemy_skill_lock()


## 当前锁定技能的首选目标（由技能内 TargetSearcher 决定）。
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
	return _SelectorScript.get_max_tracking_range(controller)


## 锁定技能施法轴是否已结束（含后摇）。
static func is_locked_cast_finished(controller: AbilityController) -> bool:
	var lock: Ability = get_locked_skill(controller)
	if lock == null:
		return true
	return not lock.is_casting


static func trigger_locked_skill(controller: AbilityController, target: Node2D) -> void:
	var lock: Ability = get_locked_skill(controller)
	if lock == null:
		return
	var preferred: Array[Node] = []
	if target != null and is_instance_valid(target):
		preferred.append(target)
	var ctx: AbilityContext = _SelectorScript.build_enemy_auto_cast_context(controller, lock, preferred)
	controller.trigger_ability(lock, ctx)


static func _is_enemy_alive(controller: AbilityController) -> bool:
	if controller.entity == null or not is_instance_valid(controller.entity):
		return false
	if not controller.entity is Enemy:
		return false
	if controller.entity.get("is_dead") != null and controller.entity.is_dead:
		return false
	return true
