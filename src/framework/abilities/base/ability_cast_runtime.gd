## Ability cast helpers.
##
## Keeps cast-adjacent support logic outside the main controller while the
## main trigger flow is still being decomposed.
class_name AbilityCastRuntime
extends RefCounted

const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")
const _AmmoReloadScr = preload("res://src/framework/components/ammo_reload_component.gd")


static func trigger_ability_by_idx(controller: AbilityController, idx: int) -> void:
	if idx < 0 or idx >= controller.abilities.size():
		push_warning("[AbilityController] Ability index %d out of range!" % idx)
		return

	var ability: Ability = controller.abilities[idx]
	if ability == null:
		return
	if controller.entity == null or not is_instance_valid(controller.entity):
		return
	CombatInputGateway.submit_intent(
		CombatIntent.cast_ability_by_instance(
			controller.entity.get_instance_id(),
			ability.get_instance_id(),
			_resolve_default_cast_source(controller)
		)
	)


static func trigger_ability_by_slot(controller: AbilityController, slot: AbilityController.Slot) -> void:
	var ability: Ability = controller.get_ability_by_slot(slot)
	if ability == null:
		return
	if controller.entity == null or not is_instance_valid(controller.entity):
		return
	CombatInputGateway.submit_intent(
		CombatIntent.cast_ability_by_slot(
			controller.entity.get_instance_id(),
			int(slot),
			_resolve_default_cast_source(controller)
		)
	)


static func execute_cast_internal(
	controller: AbilityController,
	ability: Ability,
	injected_context: AbilityContext = null
) -> void:
	if ability == null:
		push_warning("[AbilityController] Ability is null!")
		return

	if injected_context == null:
		controller._cancel_pending_approach_cast()

	if controller._is_basic_attack_ability(ability) and controller._get_basic_attack_lock_remaining() > 0.0:
		return

	if controller._is_basic_attack_ability(ability) and controller.entity:
		var ammo_gate: Node = controller.entity.get_component(_AmmoReloadScr)
		if ammo_gate:
			if ammo_gate.is_reloading():
				controller._emit_cast_failed(AbilityController.CastFailReason.RELOADING, ability, 0, true)
				return
			if ammo_gate.get_current_magazine() <= 0:
				controller._emit_cast_failed(AbilityController.CastFailReason.NO_AMMO, ability, 0, true)
				return

	if ability.stats:
		var current_skill_level: int = controller.get_skill_level(ability.stats.skill_id)
		if current_skill_level <= 0 and not controller._is_basic_attack_ability(ability):
			controller._emit_cast_failed(AbilityController.CastFailReason.SKILL_NOT_ACTIVATED, ability, 0, true)
			return

	if controller._is_passive_ability(ability):
		return

	if controller._try_handle_sustained_skill_trigger(ability, injected_context):
		return

	if controller.cooldowns.get(ability, 0.0) > 0.0:
		controller._emit_cast_failed(AbilityController.CastFailReason.COOLDOWN, ability, 0, false)
		return

	if ability.is_casting:
		return

	if controller._active_ability and controller._active_ability != ability and controller._active_ability.is_casting:
		var active_is_basic_attack: bool = controller._is_basic_attack_ability(controller._active_ability)
		if active_is_basic_attack:
			controller._active_ability.interrupt(true)
		else:
			if controller._active_ability.is_in_windup_or_active():
				return
			if controller._active_ability.is_in_recovery():
				controller._active_ability.interrupt(true)

	if injected_context == null and controller._try_start_approach_ground_cast(ability):
		return

	var context: AbilityContext = build_cast_context(controller, ability, injected_context)
	if context == null:
		return

	if not controller._try_consume_energy_for_ability(ability):
		controller._emit_cast_failed(AbilityController.CastFailReason.ENERGY_NOT_ENOUGH, ability, 0, false)
		return

	controller._active_ability = ability
	var finished_cb: Callable = controller._on_ability_finished.bind(ability)
	if ability.ability_finished.is_connected(finished_cb):
		ability.ability_finished.disconnect(finished_cb)
	ability.ability_finished.connect(finished_cb, CONNECT_ONE_SHOT)
	ability.activate(controller.entity, context)
	if not is_instance_valid(ability):
		return
	if not ability.is_casting and ability.ability_finished.is_connected(finished_cb):
		ability.ability_finished.disconnect(finished_cb)
		controller._on_ability_finished(ability)


static func _resolve_default_cast_source(controller: AbilityController) -> CombatIntent.Source:
	if controller == null or controller.entity == null:
		return CombatIntent.Source.SYSTEM
	if controller.entity.is_in_group("enemy"):
		return CombatIntent.Source.AI
	if controller.entity.is_in_group("character"):
		return CombatIntent.Source.PLAYER_INPUT
	return CombatIntent.Source.SYSTEM


static func validate_prefilled_targets_for_cast(
	_controller: AbilityController,
	ability: Ability,
	context: AbilityContext
) -> bool:
	var searcher: AbilityTargetSearcher = ability.get_target_searcher()
	if searcher == null or not searcher.requires_target or not context.has_targets():
		return true
	return searcher.are_prefilled_targets_in_cast_range(context)


static func build_cast_context(
	controller: AbilityController,
	ability: Ability,
	injected_context: AbilityContext
) -> AbilityContext:
	if injected_context != null:
		injected_context.caster = controller.entity
		injected_context.ability = ability
		if not validate_prefilled_targets_for_cast(controller, ability, injected_context):
			if controller.entity is Enemy:
				return null
			controller._emit_cast_failed(AbilityController.CastFailReason.TARGET_OUT_OF_RANGE, ability, 0, true)
			return null
		return injected_context

	var context := AbilityContext.new(controller.entity, ability)
	var searcher: AbilityTargetSearcher = ability.get_target_searcher()
	if searcher == null or not searcher.requires_target:
		return context
	if searcher.has_target_out_of_range(context):
		controller._emit_cast_failed(AbilityController.CastFailReason.TARGET_OUT_OF_RANGE, ability, 0, true)
		return null
	var found: Array = searcher.search_targets(context)
	if found.is_empty():
		controller._emit_cast_failed(AbilityController.CastFailReason.NO_TARGET, ability, searcher.target_type, false)
		return null
	context.targets.assign(found)
	return context


## 敌人 AI：当前技能轴（含普攻）只要仍在施法（前摇/生效/后摇任一段），则不应再切入攻击态、也不应再发起自动槽位。
## [br]若对普攻豁免推迟：动画先结束会切回追击，但时间轴未结束时会反复进 attack 而 [method AbilityController.trigger_ability] 因 [member Ability.is_casting] 早退，
## 表现为围着目标转圈却不出手；非普攻施法期间同样需要推迟，避免互斥吞请求。
static func try_consume_energy_for_ability(controller: AbilityController, ability: Ability) -> bool:
	if controller.entity == null or ability == null:
		return true
	if not controller.entity.has_method("get_component"):
		return true

	var energy_comp: Node = controller.entity.get_component(EnergyComponentScript)
	if energy_comp == null:
		return true

	if ability == controller.basic_attack:
		energy_comp.set_reference_cost(0.0)
		return true

	var energy_cost: float = 0.0
	if ability.stats:
		energy_cost = float(ability.stats.energy_cost)

	energy_comp.set_reference_cost(energy_cost)
	return energy_comp.try_consume(energy_cost)


static func is_in_locked_cast_phase(controller: AbilityController) -> bool:
	return (
		controller._active_ability != null
		and controller._active_ability.is_casting
		and controller._active_ability.is_in_windup_or_active()
	)


static func can_move_now(controller: AbilityController) -> bool:
	if controller._active_ability == null or not controller._active_ability.is_casting:
		return true
	if controller._active_ability.is_in_windup_or_active():
		return false
	if controller._active_ability.is_in_recovery():
		return controller._active_ability.can_move_during_recovery()
	return true


static func try_interrupt_recovery_for_move(controller: AbilityController) -> bool:
	if controller._active_ability == null or not controller._active_ability.is_casting:
		return true

	if controller._is_basic_attack_ability(controller._active_ability):
		if controller._active_ability.get_current_phase() == Ability.CastPhase.ACTIVE:
			return false
		if controller._active_ability.is_in_windup_or_active():
			return false
		return controller._active_ability.can_move_during_recovery()

	if controller._active_ability.is_in_windup_or_active():
		return false
	if controller._active_ability.is_in_recovery():
		if not controller._active_ability.can_move_during_recovery():
			return false
		controller._active_ability.interrupt(true)
	return true


static func emit_cast_failed(
	controller: AbilityController,
	reason: int,
	ability: Ability,
	hint: int,
	debounce: bool
) -> void:
	if debounce:
		var now: int = Time.get_ticks_msec()
		match reason:
			AbilityController.CastFailReason.TARGET_OUT_OF_RANGE:
				if now - controller._last_out_of_range_warning_time < controller._warning_debounce_ms:
					return
				controller._last_out_of_range_warning_time = now
			AbilityController.CastFailReason.SKILL_NOT_ACTIVATED:
				if now - controller._last_not_activated_warning_time < controller._warning_debounce_ms:
					return
				controller._last_not_activated_warning_time = now
			AbilityController.CastFailReason.NO_AMMO:
				if now - controller._last_ammo_gate_warning_time < controller._warning_debounce_ms:
					return
				controller._last_ammo_gate_warning_time = now
			AbilityController.CastFailReason.RELOADING:
				var ammo_reload: Node = null
				if controller.entity != null and controller.entity.has_method("get_component"):
					ammo_reload = controller.entity.get_component(_AmmoReloadScr)
				if ammo_reload and ammo_reload.has_method("consume_reload_cast_fail_float_pending"):
					if not ammo_reload.consume_reload_cast_fail_float_pending():
						return
				elif now - controller._last_ammo_gate_warning_time < controller._warning_debounce_ms:
					return
				controller._last_ammo_gate_warning_time = now
			AbilityController.CastFailReason.NO_RESERVE_AMMO:
				if now - controller._last_ammo_gate_warning_time < controller._warning_debounce_ms:
					return
				controller._last_ammo_gate_warning_time = now
	controller.cast_failed.emit(reason, ability, hint)
