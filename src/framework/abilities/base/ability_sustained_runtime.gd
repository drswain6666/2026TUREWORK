## Ability sustained-mode helpers.
##
## Keeps sustained-skill detection, energy/stamina drain, and basic-attack-linked
## sustained side effects outside the main controller.
class_name AbilitySustainedRuntime
extends RefCounted

const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")
const StaminaComponentScript = preload("res://src/framework/components/stamina_component.gd")


## 持续技开关成功时头顶飘字（经 [CombatEventBus] 由 BattleHUD 表现层展示，与换弹飘字同路径）。
static func _emit_sustained_toggle_float_text(entity: Node, ability: Ability, opened: bool) -> void:
	if entity == null or ability == null:
		return
	var display: String = ability.name
	if ability.stats != null:
		var n: String = String(ability.stats.ability_name).strip_edges()
		if not n.is_empty():
			display = n
	var msg: String = ("开启：%s" % display) if opened else ("关闭：%s" % display)
	var caster2d: Node2D = entity as Node2D
	if caster2d == null:
		return
	var float_pos: Vector2 = caster2d.global_position + Vector2(0.0, -18.0)
	var vis: Node = caster2d.get_node_or_null("Visual")
	if vis is Node2D:
		float_pos = (vis as Node2D).global_position + Vector2(0.0, -10.0)
	CombatEventBus.emit_combat_ui_float_text(float_pos, msg, FloatTextStyleTypes.Id.COMBAT_UI_NEUTRAL)


static func is_sustained_skill(controller: AbilityController, ability: Ability) -> bool:
	if ability == null or ability.stats == null:
		return false
	return (
		controller._resolve_skill_type(ability.stats, controller._get_skill_repository(), ability.stats.skill_id)
		== &"sustained_skill"
	)


static func try_sustained_open_energy(controller: AbilityController, ability: Ability) -> bool:
	return try_sustained_open_resources(controller, ability)


static func try_sustained_open_resources(controller: AbilityController, ability: Ability) -> bool:
	if controller.entity == null or ability.stats == null:
		return true
	var st_dps: float = maxf(0.0, float(ability.stats.sustained_stamina_drain_per_second))
	var en_dps: float = maxf(0.0, float(ability.stats.sustained_energy_drain_per_second))
	if st_dps > 0.0:
		var stamina_comp: Node = controller.entity.get_component(StaminaComponentScript)
		if stamina_comp == null:
			return false
		if stamina_comp.get_current_stamina() < st_dps:
			return false
	elif en_dps > 0.0:
		var energy_comp: Node = controller.entity.get_component(EnergyComponentScript)
		if energy_comp == null:
			return true
		if energy_comp.get_current_energy() < en_dps:
			return false
	var upfront: float = maxf(0.0, float(ability.stats.energy_cost))
	if upfront > 0.0:
		var energy_up: Node = controller.entity.get_component(EnergyComponentScript)
		if energy_up == null:
			return false
		energy_up.set_reference_cost(upfront)
		return energy_up.try_consume(upfront)
	return true


static func try_consume_sustained_energy(controller: AbilityController, amount: float) -> bool:
	if controller.entity == null:
		return true
	var energy_comp: Node = controller.entity.get_component(EnergyComponentScript)
	if energy_comp == null:
		return true
	var cost: float = maxf(0.0, amount)
	if cost <= 0.0:
		return true
	energy_comp.set_reference_cost(cost)
	return energy_comp.try_consume(cost)


static func try_consume_sustained_stamina(controller: AbilityController, amount: float) -> bool:
	if controller.entity == null:
		return true
	var stamina_comp: Node = controller.entity.get_component(StaminaComponentScript)
	if stamina_comp == null:
		return false
	var cost: float = maxf(0.0, amount)
	if cost <= 0.0:
		return true
	return stamina_comp.try_consume(cost)


static func stop_sustained_skill_due_to_energy(controller: AbilityController, ability: Ability) -> void:
	var toggle: Node = ability.find_sustained_toggle_component()
	if toggle == null or controller.entity == null:
		return
	toggle.turn_off(controller.entity)
	ability.sustained_state_changed.emit(false)
	controller._sustained_drain_accum_sec.erase(ability)
	_sync_stamina_component_drain(controller, ability, false)
	controller._apply_cooldown(ability)
	_emit_sustained_toggle_float_text(controller.entity, ability, false)


static func _sync_stamina_component_drain(controller: AbilityController, ability: Ability, draining: bool) -> void:
	if controller.entity == null or ability == null or ability.stats == null:
		return
	var st_dps: float = maxf(0.0, float(ability.stats.sustained_stamina_drain_per_second))
	if st_dps <= 0.0:
		return
	var sc: Node = controller.entity.get_component(StaminaComponentScript)
	if sc == null:
		return
	if draining:
		if sc.has_method("begin_sustained_stamina_drain"):
			sc.call("begin_sustained_stamina_drain", st_dps)
	else:
		if sc.has_method("end_sustained_stamina_drain"):
			sc.call("end_sustained_stamina_drain")


static func _slotted_sustained_abilities(controller: AbilityController) -> Array[Ability]:
	var out: Array[Ability] = [
		controller.slot_1,
		controller.slot_2,
		controller.slot_3,
		controller.slot_4,
	]
	if controller.slot_interaction != null:
		out.append(controller.slot_interaction)
	if controller.slot_d != null:
		out.append(controller.slot_d)
	return out


static func tick_sustained_energy_drains(controller: AbilityController, delta: float) -> void:
	if delta <= 0.0:
		return
	if controller._sustained_drain_accum_sec.is_empty():
		return

	var keys: Array = controller._sustained_drain_accum_sec.keys()
	for ability_any in keys:
		var ability: Ability = ability_any as Ability
		if ability == null or not is_instance_valid(ability):
			controller._sustained_drain_accum_sec.erase(ability_any)
			continue
		if ability.stats == null:
			continue

		var en_dps: float = maxf(0.0, float(ability.stats.sustained_energy_drain_per_second))
		var st_dps: float = maxf(0.0, float(ability.stats.sustained_stamina_drain_per_second))
		if st_dps > 0.0:
			controller._sustained_drain_accum_sec.erase(ability)
			continue

		var dps: float = en_dps
		if dps <= 0.0:
			controller._sustained_drain_accum_sec.erase(ability)
			continue

		var toggle: Node = ability.find_sustained_toggle_component()
		if toggle == null or not toggle.is_active(controller.entity):
			controller._sustained_drain_accum_sec.erase(ability)
			continue

		var acc: float = float(controller._sustained_drain_accum_sec.get(ability, 0.0)) + delta
		while acc >= 1.0:
			acc -= 1.0
			var ok: bool = try_consume_sustained_energy(controller, dps)
			if not ok:
				stop_sustained_skill_due_to_energy(controller, ability)
				acc = 0.0
				break
		if is_instance_valid(ability) and controller._sustained_drain_accum_sec.has(ability):
			controller._sustained_drain_accum_sec[ability] = acc


static func drain_sustained_skills_on_basic_attack_active(controller: AbilityController) -> void:
	if controller.entity == null:
		return
	for ability in _slotted_sustained_abilities(controller):
		if ability == null or not is_instance_valid(ability):
			continue
		if not is_sustained_skill(controller, ability) or ability.stats == null:
			continue
		var per_hit: float = maxf(0.0, float(ability.stats.sustained_energy_drain_per_basic_attack))
		if per_hit <= 0.0:
			continue
		if ability.stats.sustained_stamina_drain_per_second > 0.0:
			continue
		var toggle: Node = ability.find_sustained_toggle_component()
		if toggle == null or not toggle.is_active(controller.entity):
			continue
		if not try_consume_sustained_energy(controller, per_hit):
			stop_sustained_skill_due_to_energy(controller, ability)


static func stop_all_sustained_skills_on_death(controller: AbilityController) -> void:
	if controller.entity == null:
		controller._sustained_drain_accum_sec.clear()
		return

	for ability in _slotted_sustained_abilities(controller):
		if ability == null or not is_instance_valid(ability):
			continue
		if not is_sustained_skill(controller, ability):
			continue
		var toggle: Node = ability.find_sustained_toggle_component()
		if toggle and toggle.is_active(controller.entity):
			toggle.turn_off(controller.entity)
			ability.sustained_state_changed.emit(false)
			_sync_stamina_component_drain(controller, ability, false)
		controller._sustained_drain_accum_sec.erase(ability)


static func try_handle_sustained_skill_trigger(
	controller: AbilityController,
	ability: Ability,
	injected_context: AbilityContext
) -> bool:
	if not is_sustained_skill(controller, ability):
		return false

	var toggle: Node = ability.find_sustained_toggle_component()
	if toggle == null:
		push_warning("[AbilityController] sustained_skill missing AbilitySustainedToggle: %s" % ability.name)
		return false

	if toggle.is_active(controller.entity):
		toggle.turn_off(controller.entity)
		ability.sustained_state_changed.emit(false)
		controller._sustained_drain_accum_sec.erase(ability)
		_sync_stamina_component_drain(controller, ability, false)
		controller._apply_cooldown(ability)
		_emit_sustained_toggle_float_text(controller.entity, ability, false)
		if not controller._needs_cooldown_display_process():
			controller.set_process(false)
		else:
			controller.set_process(true)
		return true

	if controller.cooldowns.get(ability, 0.0) > 0.0:
		controller._emit_cast_failed(AbilityController.CastFailReason.COOLDOWN, ability, 0, false)
		return true
	if ability.is_casting:
		return true

	if controller._active_ability and controller._active_ability != ability and controller._active_ability.is_casting:
		var active_is_basic_attack: bool = controller._is_basic_attack_ability(controller._active_ability)
		if active_is_basic_attack:
			controller._active_ability.interrupt(true)
		else:
			if controller._active_ability.is_in_windup_or_active():
				return true
			if controller._active_ability.is_in_recovery():
				controller._active_ability.interrupt(true)

	if injected_context == null and controller._pending_approach_ability != null and controller._pending_approach_ability != ability:
		controller._cancel_pending_approach_cast()
	if injected_context == null and controller._try_start_approach_ground_cast(ability):
		return true

	if injected_context != null:
		injected_context.caster = controller.entity
		injected_context.ability = ability
		if not controller._validate_prefilled_targets_for_cast(ability, injected_context):
			if controller.entity is Enemy:
				return true
			controller._emit_cast_failed(AbilityController.CastFailReason.TARGET_OUT_OF_RANGE, ability, 0, true)
			return true
	else:
		var context := AbilityContext.new(controller.entity, ability)
		var searcher: AbilityTargetSearcher = ability.get_target_searcher()
		if searcher and searcher.requires_target:
			if searcher.has_target_out_of_range(context):
				controller._emit_cast_failed(AbilityController.CastFailReason.TARGET_OUT_OF_RANGE, ability, 0, true)
				return true
			var found: Array = searcher.search_targets(context)
			if found.is_empty():
				controller._emit_cast_failed(AbilityController.CastFailReason.NO_TARGET, ability, searcher.target_type, false)
				return true
			context.targets.assign(found)
		injected_context = context

	if not try_sustained_open_resources(controller, ability):
		var fail_reason: int = AbilityController.CastFailReason.ENERGY_NOT_ENOUGH
		if ability.stats.sustained_stamina_drain_per_second > 0.0:
			var st_need: float = maxf(0.0, float(ability.stats.sustained_stamina_drain_per_second))
			var sc: Node = controller.entity.get_component(StaminaComponentScript)
			if sc == null or (st_need > 0.0 and sc.get_current_stamina() < st_need):
				fail_reason = AbilityController.CastFailReason.STAMINA_NOT_ENOUGH
		controller._emit_cast_failed(fail_reason, ability, 0, false)
		return true

	toggle.turn_on(controller.entity)
	ability.sustained_state_changed.emit(true)
	_emit_sustained_toggle_float_text(controller.entity, ability, true)
	var en_dps: float = maxf(0.0, float(ability.stats.sustained_energy_drain_per_second))
	var st_dps: float = maxf(0.0, float(ability.stats.sustained_stamina_drain_per_second))
	_sync_stamina_component_drain(controller, ability, st_dps > 0.0)
	if en_dps > 0.0:
		controller._sustained_drain_accum_sec[ability] = 0.0
	else:
		controller._sustained_drain_accum_sec.erase(ability)
	controller.set_process(true)
	return true


static func bind_basic_attack_phase_signal(controller: AbilityController) -> void:
	if controller.basic_attack == null:
		return
	if not controller.basic_attack.cast_phase_changed.is_connected(controller._on_basic_attack_cast_phase_changed):
		controller.basic_attack.cast_phase_changed.connect(controller._on_basic_attack_cast_phase_changed)


static func on_basic_attack_cast_phase_changed(
	controller: AbilityController,
	new_phase: Ability.CastPhase,
	_old_phase: Ability.CastPhase
) -> void:
	if new_phase != Ability.CastPhase.ACTIVE:
		return
	drain_sustained_skills_on_basic_attack_active(controller)
	var lock_duration: float = controller._get_basic_attack_lock_duration()
	if lock_duration <= 0.0:
		return
	var now_msec: int = Time.get_ticks_msec()
	controller._basic_attack_lock_end_msec = maxi(
		controller._basic_attack_lock_end_msec,
		now_msec + int(lock_duration * 1000.0)
	)
	controller.set_process(true)
