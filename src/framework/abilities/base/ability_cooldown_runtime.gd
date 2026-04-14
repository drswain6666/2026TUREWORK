## Ability cooldown helpers.
##
## Keeps cooldown timers, basic attack lock bookkeeping, and owner-death
## cleanup outside the main controller.
class_name AbilityCooldownRuntime
extends RefCounted

const _AmmoReloadScr = preload("res://src/framework/components/ammo_reload_component.gd")


static func process(controller: AbilityController, delta: float) -> void:
	controller._tick_sustained_energy_drains(delta)

	var now_msec: int = Time.get_ticks_msec()
	for ability_any in controller._cooldown_end_msec.keys():
		var ability: Ability = ability_any as Ability
		if not is_instance_valid(ability):
			continue
		var remaining: float = maxf(0.0, (int(controller._cooldown_end_msec[ability_any]) - now_msec) / 1000.0)
		controller.cooldowns[ability] = remaining
		ability.current_cooldown = remaining

	if controller.basic_attack and is_instance_valid(controller.basic_attack):
		var ba: Ability = controller.basic_attack
		if ba.stats != null and ba.stats.is_basic_attack_skill():
			var basic_lock_remaining: float = get_basic_attack_lock_remaining(controller)
			controller.cooldowns[ba] = basic_lock_remaining
			ba.current_cooldown = basic_lock_remaining

	if not needs_cooldown_display_process(controller):
		controller.set_process(false)


static func needs_cooldown_display_process(controller: AbilityController) -> bool:
	if not controller._sustained_drain_accum_sec.is_empty():
		return true
	if get_basic_attack_lock_remaining(controller) > 0.0:
		return true

	var now_msec: int = Time.get_ticks_msec()
	for ability_any in controller._cooldown_end_msec.keys():
		if not is_instance_valid(ability_any):
			continue
		var end_msec: int = int(controller._cooldown_end_msec[ability_any])
		if now_msec < end_msec:
			return true
	return false


static func on_ability_finished(controller: AbilityController, ability: Ability) -> void:
	if controller._active_ability == ability:
		controller._active_ability = null
	apply_cooldown(controller, ability)


static func apply_cooldown(controller: AbilityController, ability: Ability) -> void:
	if not ability:
		return

	# 仅 stats 为 basic_attack 的普攻槽走锁；active_skill 误挂在 basic_attack 上时仍写技能 CD。
	if (
		ability == controller.basic_attack
		and ability.stats != null
		and ability.stats.is_basic_attack_skill()
	):
		controller.cooldowns[ability] = 0.0
		ability.current_cooldown = 0.0
		controller._cooldown_end_msec.erase(ability)
		return

	var cd: float = 1.0
	if ability.stats:
		cd = ability.stats.cooldown
	else:
		push_error("[%s] Ability %s has no AbilityStats resource!" % [controller.entity.name, ability.name])

	if cd < 0.0:
		controller.cooldowns[ability] = 0.0
		ability.current_cooldown = 0.0
		controller._cooldown_end_msec.erase(ability)
		return

	controller.cooldowns[ability] = cd
	ability.current_cooldown = cd
	controller._cooldown_end_msec[ability] = Time.get_ticks_msec() + int(cd * 1000.0)
	controller.set_process(true)
	controller.get_tree().create_timer(cd, false).timeout.connect(
		controller._on_cooldown_expired.bind(ability),
		CONNECT_ONE_SHOT
	)


static func on_cooldown_expired(controller: AbilityController, ability: Ability) -> void:
	if not is_instance_valid(ability):
		return
	controller.cooldowns[ability] = 0.0
	ability.current_cooldown = 0.0
	controller._cooldown_end_msec.erase(ability)
	if not needs_cooldown_display_process(controller):
		controller.set_process(false)


static func on_owner_died(controller: AbilityController) -> void:
	controller._stop_all_sustained_skills_on_death()
	for ability in [
		controller.basic_attack,
		controller.slot_1,
		controller.slot_2,
		controller.slot_3,
		controller.slot_4,
		controller.slot_reload,
	]:
		if ability:
			ability.unregister_embedded_passives()

	for ability in controller._get_all_abilities():
		if ability and ability.is_casting:
			ability.interrupt(true)

	controller._active_ability = null
	controller._basic_attack_lock_end_msec = 0
	if not needs_cooldown_display_process(controller):
		controller.set_process(false)


static func get_basic_attack_lock_duration(controller: AbilityController) -> float:
	if controller.basic_attack == null or controller.basic_attack.stats == null:
		return 0.0

	var recovery: float = controller.basic_attack.stats.get_clamped_recovery_duration()
	if controller.basic_attack.stats.is_basic_attack_skill() and controller.entity and controller.entity.has_method("get_stat"):
		var attack_speed: float = maxf(0.01, float(controller.entity.get_stat(StatType.Type.ATTACK_SPEED)))
		recovery /= attack_speed
	return maxf(0.0, recovery)


static func get_basic_attack_lock_remaining(controller: AbilityController) -> float:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec >= controller._basic_attack_lock_end_msec:
		return 0.0
	return float(controller._basic_attack_lock_end_msec - now_msec) / 1000.0


## 已在普攻射程内但 [method is_basic_attack_ready] 为 false 时由追击态调用：若仅因弹药/换弹（且职业启用弹药，[method AmmoReloadComponent.get_magazine_max] > 0），则走 [signal AbilityController.cast_failed] 飘字（与门控共用防抖）。
static func try_emit_basic_attack_ammo_gate_feedback(controller: AbilityController) -> void:
	if controller.basic_attack == null or not is_instance_valid(controller.basic_attack):
		return
	if controller.entity == null or not is_instance_valid(controller.entity):
		return
	if controller.basic_attack.is_casting:
		return
	if get_basic_attack_lock_remaining(controller) > 0.0:
		return
	if controller.cooldowns.get(controller.basic_attack, 0.0) > 0.0:
		return
	var ammo: Node = controller.entity.get_component(_AmmoReloadScr)
	if ammo == null:
		return
	if ammo.get_magazine_max() <= 0:
		return
	if ammo.is_reloading():
		controller._emit_cast_failed(AbilityController.CastFailReason.RELOADING, controller.basic_attack, 0, true)
		return
	if ammo.has_method("is_jam_waiting") and ammo.is_jam_waiting():
		controller._emit_cast_failed(AbilityController.CastFailReason.JAMMED, controller.basic_attack, 0, true)
		return
	if ammo.get_current_magazine() <= 0:
		controller._emit_cast_failed(AbilityController.CastFailReason.NO_AMMO, controller.basic_attack, 0, true)


static func is_basic_attack_ready(controller: AbilityController) -> bool:
	if controller.basic_attack == null:
		return false
	if controller.basic_attack.is_casting:
		return false
	if get_basic_attack_lock_remaining(controller) > 0.0:
		return false
	if controller.entity:
		var ammo: Node = controller.entity.get_component(_AmmoReloadScr)
		if ammo:
			if ammo.is_reloading():
				return false
			if ammo.has_method("is_jam_waiting") and ammo.is_jam_waiting():
				return false
			if ammo.get_current_magazine() <= 0:
				return false
	return controller.cooldowns.get(controller.basic_attack, 0.0) <= 0.0


static func get_basic_attack_cooldown_remaining(controller: AbilityController) -> float:
	if controller.basic_attack == null:
		return 0.0
	return maxf(
		get_basic_attack_lock_remaining(controller),
		maxf(0.0, controller.cooldowns.get(controller.basic_attack, 0.0))
	)
