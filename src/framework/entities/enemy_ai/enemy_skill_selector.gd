class_name EnemySkillSelector
extends RefCounted

const _PROFILE_SCRIPT: Script = preload("res://src/framework/entities/enemy_ai/enemy_skill_priority_profile.gd")
const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")
const BuffComponentScript = preload("res://src/framework/buffs/buff_component.gd")
const AbilityApplyBuffScript = preload("res://src/framework/abilities/components/ability_apply_buff.gd")
const _SELF_BUFF_TARGET_TYPE: int = 0


static func get_auto_cast_abilities(controller: AbilityController) -> Array:
	if controller._enemy_auto_cast_abilities_cache_valid:
		return controller._enemy_auto_cast_abilities_cache

	var ordered: Array = []
	var seen: Dictionary = {}
	var profile: Resource = controller.enemy_skill_priority_profile
	if _is_profile_usable_for_entity(profile, controller.entity):
		for item: Variant in profile.get_sorted_entries():
			var entry: EnemySkillPriorityEntry = item as EnemySkillPriorityEntry
			if entry == null or not entry.enabled or entry.skill_id.is_empty():
				continue
			_append_unique_ability(
				ordered,
				seen,
				_find_active_slot_ability_by_skill_id(controller, entry.skill_id)
			)

	for ability: Ability in [
		controller.slot_1,
		controller.slot_2,
		controller.slot_3,
		controller.slot_4,
	]:
		_append_unique_ability(ordered, seen, ability)

	# 普攻能力常挂在 basic_attack 上而不在槽位；无 profile 或 profile 按 skill_id 引用普攻时必须能解析并参与候选。
	_append_unique_ability(ordered, seen, controller.basic_attack)

	controller._enemy_auto_cast_abilities_cache = ordered
	controller._enemy_auto_cast_abilities_cache_valid = true
	return controller._enemy_auto_cast_abilities_cache


## 敌人感知半径：profile/槽位技能与普攻中 [AbilityStats.tracking_range] 的最大值。
static func get_max_tracking_range(controller: AbilityController) -> float:
	var max_tr: float = 0.0
	for ability: Ability in get_auto_cast_abilities(controller):
		if ability != null and ability.stats != null:
			max_tr = maxf(max_tr, ability.stats.tracking_range)
	if controller.basic_attack != null and controller.basic_attack.stats != null:
		max_tr = maxf(max_tr, controller.basic_attack.stats.tracking_range)
	if max_tr > 0.0:
		return max_tr
	return 300.0


## 按优先级返回第一个满足 CD/能量/目标校验的敌人自动施法候选；无则 null。
static func select_next_skill(
	controller: AbilityController,
	preferred_targets: Array[Node] = []
) -> Ability:
	if not _is_enemy_cast_context_ok(controller):
		return null

	for ability: Ability in get_auto_cast_abilities(controller):
		if ability == null:
			continue
		if controller.cooldowns.get(ability, 0.0) > 0.0:
			continue
		if ability.is_casting:
			continue
		if controller._is_passive_ability(ability):
			continue
		if ability.stats:
			if (
				controller.get_skill_level(ability.stats.skill_id) <= 0
				and not controller._is_basic_attack_ability(ability)
			):
				continue
			if ability.stats.is_sustained_skill_type():
				continue
		if _enemy_auto_skill_self_buff_already_active(controller, ability):
			continue
		if not _enemy_has_energy_for_ability(controller, ability):
			continue

		var context: AbilityContext = build_enemy_auto_cast_context(controller, ability, preferred_targets)
		if not _validate_prefilled_targets_for_enemy_intent(ability, context):
			continue
		return ability

	return null


## 意图锁定阶段：仅需预填目标在 [AbilityStats.tracking_range] 内，不要求已在施法/近战射程内（追击由 chase 完成）。
## 实际施放仍走 [method AbilityCastRuntime.validate_prefilled_targets_for_cast] 等路径，避免空放。
static func _validate_prefilled_targets_for_enemy_intent(ability: Ability, context: AbilityContext) -> bool:
	var searcher: AbilityTargetSearcher = ability.get_target_searcher()
	if searcher == null or not searcher.requires_target:
		return true
	if context == null or not context.has_targets():
		return false
	var track_dist: float = 0.0
	if ability.stats != null:
		track_dist = float(ability.stats.tracking_range)
	if track_dist <= 0.0:
		track_dist = 300.0
	var caster: Node = context.caster
	if caster == null or not is_instance_valid(caster):
		return false
	var caster_pos: Vector2 = (
		(caster as Entity).get_physics_position()
		if caster is Entity
		else (caster as Node2D).global_position
	)
	var track_sq: float = track_dist * track_dist
	for t: Variant in context.targets:
		if t == null or not is_instance_valid(t):
			return false
		var tp: Vector2
		if t is Entity:
			tp = t.get_physics_position()
		elif t is Node2D:
			tp = t.global_position
		else:
			return false
		if caster_pos.distance_squared_to(tp) > track_sq:
			return false
	return true


static func build_enemy_auto_cast_context(
	controller: AbilityController,
	ability: Ability,
	preferred_targets: Array[Node]
) -> AbilityContext:
	var context := AbilityContext.new(controller.entity, ability)
	var searcher: AbilityTargetSearcher = ability.get_target_searcher()
	if searcher != null and searcher.requires_target and not preferred_targets.is_empty():
		context.targets.assign(preferred_targets)
	return context


static func _is_enemy_cast_context_ok(controller: AbilityController) -> bool:
	if controller.entity == null or not is_instance_valid(controller.entity):
		return false
	if not controller.entity is Enemy:
		return false
	if controller.entity.get("is_dead") != null and controller.entity.is_dead:
		return false
	if _is_active_ability_casting(controller):
		return false
	return true


static func _is_active_ability_casting(controller: AbilityController) -> bool:
	var active: Ability = controller._active_ability
	if active == null or not is_instance_valid(active):
		return false
	return active.is_casting


static func _enemy_has_energy_for_ability(controller: AbilityController, ability: Ability) -> bool:
	if controller.entity == null or not controller.entity.has_method("get_component"):
		return true
	var energy_comp: Node = controller.entity.get_component(EnergyComponentScript)
	if energy_comp == null:
		return true
	if ability == controller.basic_attack:
		return true
	var energy_cost: float = 0.0
	if ability.stats:
		energy_cost = float(ability.stats.energy_cost)
	return energy_comp.can_consume(energy_cost)


static func _enemy_auto_skill_self_buff_already_active(
	controller: AbilityController,
	ability: Ability
) -> bool:
	if controller.entity == null or not controller.entity.has_method("get_component"):
		return false
	var buff_comp: BuffComponent = controller.entity.get_component(BuffComponentScript) as BuffComponent
	if buff_comp == null:
		return false
	return _ability_has_active_self_buff(ability, buff_comp)


static func _ability_has_active_self_buff(ability: Ability, buff_comp: BuffComponent) -> bool:
	if ability == null or buff_comp == null:
		return false
	return _node_has_active_self_buff(ability, buff_comp)


static func _node_has_active_self_buff(node: Node, buff_comp: BuffComponent) -> bool:
	for child: Node in node.get_children():
		if is_instance_of(child, AbilityApplyBuffScript):
			var buff_id: StringName = child.get("buff_id")
			var target_type: int = int(child.get("target_type"))
			if target_type == _SELF_BUFF_TARGET_TYPE and not buff_id.is_empty() and buff_comp.has_buff(buff_id):
				return true
		if _node_has_active_self_buff(child, buff_comp):
			return true
	return false


static func _is_profile_usable_for_entity(profile: Resource, entity: Node) -> bool:
	if profile == null or profile.get_script() != _PROFILE_SCRIPT:
		return false
	if profile.monster_id <= 0:
		return true
	if not entity is Enemy:
		return false
	var enemy: Enemy = entity as Enemy
	return enemy.enemy_stats != null and enemy.enemy_stats.monster_id == profile.monster_id


static func _find_active_slot_ability_by_skill_id(
	controller: AbilityController,
	skill_id: StringName
) -> Ability:
	var ba: Ability = controller.basic_attack
	if ba != null and ba.stats != null and ba.stats.skill_id == skill_id:
		return ba
	for ability: Ability in [
		controller.slot_1,
		controller.slot_2,
		controller.slot_3,
		controller.slot_4,
	]:
		if ability == null or ability.stats == null:
			continue
		if ability.stats.skill_id == skill_id:
			return ability
	return null


static func _append_unique_ability(ordered: Array, seen: Dictionary, ability: Ability) -> void:
	if ability == null:
		return
	var key: int = ability.get_instance_id()
	if seen.has(key):
		return
	seen[key] = true
	ordered.append(ability)
