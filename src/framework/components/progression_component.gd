## 成长组件：等级、经验、技能点、技能等级
class_name ProgressionComponent
extends Node

const AbilityControllerScript = preload("res://src/framework/abilities/base/ability_controller.gd")
const StatContainerScript = preload("res://src/framework/components/stat_container.gd")
const HealthComponentScript = preload("res://src/framework/components/health_component.gd")
const ShieldComponentScript = preload("res://src/framework/components/shield_component.gd")
const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")

signal progression_initialized(entity: Node, level: int, max_level: int)
signal experience_changed(current_exp: int, required_exp: int, fill_ratio: float)
signal level_changed(old_level: int, new_level: int)
signal skill_points_changed(points: int)
signal skill_level_changed(skill_id: StringName, old_level: int, new_level: int)
signal skill_upgrade_state_changed(skill_id: StringName, can_upgrade: bool, level: int, max_level: int)
signal global_skill_upgrade_state_changed(can_upgrade_any: bool)

var profile: Resource = null
var current_level: int = 1
var max_level: int = 1
var current_exp: int = 0
var required_exp: int = 0
var available_skill_points: int = 0
var global_can_upgrade: bool = false
var _profession_id: StringName = &""

## key=skill_id, value={current_level,max_level,can_upgrade}
var _skill_states: Dictionary = {}


func initialize_from_entity(level_override: int = -1) -> void:
	var entity := get_parent()
	if entity == null:
		return
	if not ("stats" in entity):
		return
	var entity_stats = entity.stats
	if entity_stats == null:
		return
	if not ("profession_id" in entity_stats):
		return
	var profession_id: StringName = entity_stats.profession_id
	if profession_id.is_empty():
		return
	_profession_id = profession_id
	var effective_level_override: int = level_override
	if effective_level_override < 1 and ("level" in entity_stats):
		effective_level_override = maxi(1, int(entity_stats.level))
	var repo := _get_progression_repository()
	if repo == null:
		return
	if not repo.has_profile(profession_id):
		push_warning("[ProgressionComponent] profile not found: %s" % str(profession_id))
		return
	var loaded_profile: Resource = repo.get_profile(profession_id)
	initialize_with_profile(loaded_profile, effective_level_override)


func initialize_with_profile(target_profile: Resource, level_override: int = -1) -> void:
	profile = target_profile
	if profile == null:
		return
	if profile.character_base == null:
		push_warning("[ProgressionComponent] profile.character_base is null")
		return

	current_level = _resolve_initial_level()
	max_level = _resolve_max_level()
	if level_override >= 1:
		current_level = clampi(level_override, 1, max_level)
	current_exp = 0
	required_exp = _get_required_exp_for_level(current_level)

	available_skill_points = 0
	if profile.skill_points:
		available_skill_points = maxi(0, profile.skill_points.initial_skill_points)

	_apply_level_stats(current_level)
	_build_skill_states_from_ability_controller()
	_recompute_upgrade_states(false)
	_emit_all_status()


func add_experience(amount: int) -> void:
	if profile == null:
		return
	if amount <= 0:
		return
	if _is_max_level():
		return

	current_exp = maxi(0, current_exp + amount)
	_emit_experience_changed()
	_try_level_up_loop()


func try_upgrade_skill(skill_id: StringName) -> bool:
	if profile == null or profile.skill_growth == null:
		return false
	if skill_id.is_empty():
		return false
	if not _skill_states.has(skill_id):
		return false

	var state: Dictionary = _skill_states[skill_id]
	var current_skill_level: int = int(state.get("current_level", 1))
	var skill_max_level: int = int(state.get("max_level", 1))
	if current_skill_level >= skill_max_level:
		return false

	var skill_cfg = profile.skill_growth.get_skill_config(skill_id)
	if skill_cfg == null:
		return false

	var cost: int = maxi(0, skill_cfg.get_upgrade_cost(current_skill_level))
	if available_skill_points < cost:
		return false

	available_skill_points = maxi(0, available_skill_points - cost)
	var old_level: int = current_skill_level
	var new_level: int = clampi(current_skill_level + 1, 1, skill_max_level)
	state["current_level"] = new_level
	_skill_states[skill_id] = state

	_apply_skill_level_stats(skill_id, new_level)
	skill_level_changed.emit(skill_id, old_level, new_level)
	_emit_event_bus("skill_level_changed", [get_parent(), skill_id, old_level, new_level])
	skill_points_changed.emit(available_skill_points)
	_emit_event_bus("skill_points_changed", [get_parent(), available_skill_points])
	_recompute_upgrade_states(true)
	return true


func get_skill_state(skill_id: StringName) -> Dictionary:
	return _skill_states.get(skill_id, {})


func get_all_skill_states() -> Dictionary:
	return _skill_states.duplicate(true)


func get_exp_fill_ratio() -> float:
	if required_exp <= 0:
		return 0.0
	return clampf(float(current_exp) / float(required_exp), 0.0, 1.0)


func _try_level_up_loop() -> void:
	while not _is_max_level() and required_exp > 0 and current_exp >= required_exp:
		var old_level := current_level
		if profile.carry_overflow_exp:
			current_exp = maxi(0, current_exp - required_exp)
		else:
			current_exp = 0
		current_level = mini(max_level, current_level + 1)

		_apply_level_stats(current_level)
		_grant_level_skill_points()
		required_exp = _get_required_exp_for_level(current_level)
		level_changed.emit(old_level, current_level)
		_emit_event_bus("level_up", [get_parent(), old_level, current_level])
		_emit_experience_changed()
		if _is_max_level():
			current_exp = 0
			required_exp = 0
			_emit_experience_changed()
			break

	_recompute_upgrade_states(true)


func _grant_level_skill_points() -> void:
	var gain: int = 0
	if profile.skill_points:
		gain = maxi(0, profile.skill_points.skill_points_per_level)
	if gain <= 0:
		return
	available_skill_points += gain
	available_skill_points = maxi(0, available_skill_points)
	skill_points_changed.emit(available_skill_points)
	_emit_event_bus("skill_points_changed", [get_parent(), available_skill_points])


func _build_skill_states_from_ability_controller() -> void:
	_skill_states.clear()
	if profile.skill_growth == null:
		return
	var entity := get_parent()
	if entity == null:
		return
	if not entity.has_method("get_component"):
		return
	var ac = entity.get_component(AbilityControllerScript)
	if ac == null:
		return

	var slot_data: Array[Dictionary] = ac.get_ui_slot_data()
	for item in slot_data:
		var ability = item.get("ability", null)
		if ability == null or ability.stats == null:
			continue
		var skill_id: StringName = ability.stats.skill_id
		if skill_id.is_empty():
			continue
		var cfg = profile.skill_growth.get_skill_config(skill_id)
		if cfg == null:
			continue
		var init_level: int = cfg.get_initial_level()
		var max_skill_level: int = cfg.get_max_level()
		_skill_states[skill_id] = {
			"current_level": init_level,
			"max_level": max_skill_level,
			"can_upgrade": false
		}
		_apply_skill_level_stats(skill_id, init_level)


func _apply_skill_level_stats(skill_id: StringName, level: int) -> void:
	var entity := get_parent()
	if entity == null or not entity.has_method("get_component"):
		return
	var ac = entity.get_component(AbilityControllerScript)
	if ac == null:
		return
	if ac.has_method("apply_skill_level_stats"):
		ac.apply_skill_level_stats(skill_id, profile.skill_growth, level)


func _apply_level_stats(level: int) -> void:
	var entity := get_parent()
	if entity == null:
		return
	if not entity.has_method("get_component"):
		return

	var stats_entry := _get_level_entry_from_stats(level)
	if stats_entry:
		_sync_stats_resource(entity, stats_entry)
		var stat_container_from_stats = entity.get_component(StatContainerScript)
		if stat_container_from_stats:
			stat_container_from_stats.set_base_stat(StatType.Type.MAX_HEALTH, stats_entry.max_health)
			stat_container_from_stats.set_base_stat(StatType.Type.MAX_ENERGY, stats_entry.energy_max)
			stat_container_from_stats.set_base_stat(StatType.Type.CURRENT_ENERGY, stats_entry.energy_current)
			stat_container_from_stats.set_base_stat(StatType.Type.ENERGY_REGEN, stats_entry.energy_regen_per_second)
			stat_container_from_stats.set_base_stat(StatType.Type.MOVE_SPEED, stats_entry.speed)
			stat_container_from_stats.set_base_stat(StatType.Type.ATTACK_POWER, stats_entry.attack_power)
			stat_container_from_stats.set_base_stat(StatType.Type.ATTACK_SPEED, stats_entry.attack_speed)
			stat_container_from_stats.set_base_stat(StatType.Type.DEFENSE, stats_entry.defense)
			stat_container_from_stats.set_base_stat(StatType.Type.CRIT_RATE, stats_entry.crit_rate)
			stat_container_from_stats.set_base_stat(StatType.Type.CRIT_DAMAGE, stats_entry.crit_damage)
		_emit_event_bus("character_stat_changed", [StatType.Type.MAX_HEALTH, 0.0, stats_entry.max_health])
		var hp_stats_entry = entity.get_component(HealthComponentScript)
		if hp_stats_entry:
			var ratio: float = 1.0
			if hp_stats_entry.max_health > 0.0:
				ratio = clampf(hp_stats_entry.current_health / hp_stats_entry.max_health, 0.0, 1.0)
			hp_stats_entry.max_health = maxf(1.0, stats_entry.max_health)
			hp_stats_entry.current_health = clampf(hp_stats_entry.max_health * ratio, 0.0, hp_stats_entry.max_health)
			hp_stats_entry.health_changed.emit(hp_stats_entry.current_health, hp_stats_entry.max_health)
		var shield_stats_entry = entity.get_component(ShieldComponentScript)
		if shield_stats_entry and entity.stats:
			shield_stats_entry.initialize_from_stats(entity.stats)
		var energy_stats_entry = entity.get_component(EnergyComponentScript)
		if energy_stats_entry and entity.stats:
			energy_stats_entry.initialize_from_stats(entity.stats)
		return

	var base_row: Dictionary = _get_level_base_row_from_table(level)
	if not base_row.is_empty():
		_apply_level_stats_from_row(entity, base_row)
		return

	if profile == null or profile.level_base_stats == null:
		return
	var entry = profile.level_base_stats.get_entry(level)
	if entry == null:
		push_warning("[ProgressionComponent] missing level base stats, level=%d" % level)
		return

	_sync_stats_resource(entity, entry)
	var stat_container = entity.get_component(StatContainerScript)
	if stat_container:
		stat_container.set_base_stat(StatType.Type.MAX_HEALTH, entry.max_health)
		stat_container.set_base_stat(StatType.Type.MAX_ENERGY, entry.energy_max)
		stat_container.set_base_stat(StatType.Type.CURRENT_ENERGY, entry.energy_current)
		stat_container.set_base_stat(StatType.Type.ENERGY_REGEN, entry.energy_regen_per_second)
		stat_container.set_base_stat(StatType.Type.MOVE_SPEED, entry.speed)
		stat_container.set_base_stat(StatType.Type.ATTACK_POWER, entry.attack_power)
		stat_container.set_base_stat(StatType.Type.ATTACK_SPEED, entry.attack_speed)
		stat_container.set_base_stat(StatType.Type.DEFENSE, entry.defense)
		stat_container.set_base_stat(StatType.Type.CRIT_RATE, entry.crit_rate)
		stat_container.set_base_stat(StatType.Type.CRIT_DAMAGE, entry.crit_damage)

	_emit_event_bus("character_stat_changed", [StatType.Type.MAX_HEALTH, 0.0, entry.max_health])

	var hp = entity.get_component(HealthComponentScript)
	if hp:
		var ratio: float = 1.0
		if hp.max_health > 0.0:
			ratio = clampf(hp.current_health / hp.max_health, 0.0, 1.0)
		hp.max_health = maxf(1.0, entry.max_health)
		hp.current_health = clampf(hp.max_health * ratio, 0.0, hp.max_health)
		hp.health_changed.emit(hp.current_health, hp.max_health)

	var shield = entity.get_component(ShieldComponentScript)
	if shield and entity.stats:
		shield.initialize_from_stats(entity.stats)

	var energy = entity.get_component(EnergyComponentScript)
	if energy and entity.stats:
		energy.initialize_from_stats(entity.stats)


func _apply_level_stats_from_row(entity: Node, row: Dictionary) -> void:
	var st = entity.stats
	if st == null:
		return
	st.max_health = float(row.get("max_health", st.max_health))
	st.speed = float(row.get("speed", st.speed))
	st.attack_power = float(row.get("attack_power", st.attack_power))
	st.attack_speed = float(row.get("attack_speed", st.attack_speed))
	st.defense = float(row.get("defense", st.defense))
	st.crit_rate = float(row.get("crit_rate", st.crit_rate))
	st.crit_damage = float(row.get("crit_damage", st.crit_damage))
	st.shield_max = float(row.get("shield_max", st.shield_max))
	st.shield_current = float(row.get("shield_current", st.shield_current))
	st.shield_regen_per_second = float(row.get("shield_regen_per_second", st.shield_regen_per_second))
	st.shield_unbroken_recovery_delay = float(row.get("shield_unbroken_recovery_delay", st.shield_unbroken_recovery_delay))
	st.shield_broken_recovery_delay = float(row.get("shield_broken_recovery_delay", st.shield_broken_recovery_delay))
	st.shield_type = int(row.get("shield_type", st.shield_type))
	st.shield_priority = int(row.get("shield_priority", st.shield_priority))
	st.energy_max = float(row.get("energy_max", st.energy_max))
	st.energy_current = float(row.get("energy_current", st.energy_current))
	st.energy_regen_per_second = float(row.get("energy_regen_per_second", st.energy_regen_per_second))

	var stat_container = entity.get_component(StatContainerScript)
	if stat_container:
		stat_container.set_base_stat(StatType.Type.MAX_HEALTH, st.max_health)
		stat_container.set_base_stat(StatType.Type.MAX_ENERGY, st.energy_max)
		stat_container.set_base_stat(StatType.Type.CURRENT_ENERGY, st.energy_current)
		stat_container.set_base_stat(StatType.Type.ENERGY_REGEN, st.energy_regen_per_second)
		stat_container.set_base_stat(StatType.Type.MOVE_SPEED, st.speed)
		stat_container.set_base_stat(StatType.Type.ATTACK_POWER, st.attack_power)
		stat_container.set_base_stat(StatType.Type.ATTACK_SPEED, st.attack_speed)
		stat_container.set_base_stat(StatType.Type.DEFENSE, st.defense)
		stat_container.set_base_stat(StatType.Type.CRIT_RATE, st.crit_rate)
		stat_container.set_base_stat(StatType.Type.CRIT_DAMAGE, st.crit_damage)
	_emit_event_bus("character_stat_changed", [StatType.Type.MAX_HEALTH, 0.0, st.max_health])

	var hp = entity.get_component(HealthComponentScript)
	if hp:
		var ratio: float = 1.0
		if hp.max_health > 0.0:
			ratio = clampf(hp.current_health / hp.max_health, 0.0, 1.0)
		hp.max_health = maxf(1.0, st.max_health)
		hp.current_health = clampf(hp.max_health * ratio, 0.0, hp.max_health)
		hp.health_changed.emit(hp.current_health, hp.max_health)

	var shield = entity.get_component(ShieldComponentScript)
	if shield:
		shield.initialize_from_stats(st)
	var energy = entity.get_component(EnergyComponentScript)
	if energy:
		energy.initialize_from_stats(st)


func _sync_stats_resource(entity: Node, entry: Resource) -> void:
	if not ("stats" in entity):
		return
	var st = entity.stats
	if st == null:
		return
	st.max_health = entry.max_health
	st.speed = entry.speed
	st.attack_power = entry.attack_power
	st.attack_speed = entry.attack_speed
	st.defense = entry.defense
	st.crit_rate = entry.crit_rate
	st.crit_damage = entry.crit_damage
	st.shield_max = entry.shield_max
	st.shield_current = entry.shield_current
	st.shield_regen_per_second = entry.shield_regen_per_second
	st.shield_unbroken_recovery_delay = entry.shield_unbroken_recovery_delay
	st.shield_broken_recovery_delay = entry.shield_broken_recovery_delay
	st.shield_type = entry.shield_type
	st.shield_priority = entry.shield_priority
	st.energy_max = entry.energy_max
	st.energy_current = entry.energy_current
	st.energy_regen_per_second = entry.energy_regen_per_second


func _recompute_upgrade_states(should_emit: bool) -> void:
	var any_can_upgrade: bool = false
	for skill_id in _skill_states.keys():
		var state: Dictionary = _skill_states[skill_id]
		var current_skill_level: int = int(state.get("current_level", 1))
		var skill_max_level: int = int(state.get("max_level", 1))
		var can_upgrade: bool = false
		if profile and profile.skill_growth:
			var cfg = profile.skill_growth.get_skill_config(skill_id)
			if cfg and current_skill_level < skill_max_level:
				var need_cost: int = maxi(0, cfg.get_upgrade_cost(current_skill_level))
				can_upgrade = available_skill_points >= need_cost
		state["can_upgrade"] = can_upgrade
		_skill_states[skill_id] = state
		any_can_upgrade = any_can_upgrade or can_upgrade
		if should_emit:
			skill_upgrade_state_changed.emit(skill_id, can_upgrade, current_skill_level, skill_max_level)
			_emit_event_bus("skill_upgrade_state_changed", [
				get_parent(), skill_id, can_upgrade, current_skill_level, skill_max_level
			])

	if global_can_upgrade != any_can_upgrade:
		global_can_upgrade = any_can_upgrade
		global_skill_upgrade_state_changed.emit(global_can_upgrade)
		_emit_event_bus("global_skill_upgrade_state_changed", [get_parent(), global_can_upgrade])


func _is_max_level() -> bool:
	return current_level >= max_level


func _get_required_exp_for_level(level: int) -> int:
	if _is_max_level():
		return 0
	var entry := _get_level_entry_from_stats(level)
	if entry and entry.required_exp > 0:
		return maxi(0, int(entry.required_exp))
	var from_table: int = _get_required_exp_from_table(level)
	if from_table > 0:
		return from_table
	if profile == null or profile.level_exp == null:
		return 0
	return maxi(0, profile.level_exp.get_required_exp(level))


func _emit_experience_changed() -> void:
	var ratio := get_exp_fill_ratio()
	experience_changed.emit(current_exp, required_exp, ratio)
	_emit_event_bus("experience_changed", [get_parent(), current_exp, required_exp, ratio])


func _emit_all_status() -> void:
	progression_initialized.emit(get_parent(), current_level, max_level)
	_emit_event_bus("progression_initialized", [get_parent(), current_level, max_level, current_exp, required_exp])
	_emit_experience_changed()
	skill_points_changed.emit(available_skill_points)
	_emit_event_bus("skill_points_changed", [get_parent(), available_skill_points])
	_recompute_upgrade_states(true)


func _get_progression_repository() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("ProgressionRepository")


func _get_character_level_repository() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("CharacterLevelRepository")


func _resolve_initial_level() -> int:
	var repo = _get_character_level_repository()
	if repo and repo.has_method("get_initial_level"):
		var v: int = int(repo.get_initial_level(_profession_id))
		if v >= 1:
			return v
	if profile and profile.character_base:
		return profile.character_base.get_initial_level()
	return 1


func _resolve_max_level() -> int:
	var stats_entries: Array[LevelBaseStatsEntry] = _get_stats_level_entries()
	if not stats_entries.is_empty():
		var max_from_entries: int = 1
		for entry in stats_entries:
			if entry and entry.level > max_from_entries:
				max_from_entries = entry.level
		return max_from_entries
	var repo = _get_character_level_repository()
	if repo and repo.has_method("get_max_level"):
		var v: int = int(repo.get_max_level(_profession_id))
		if v >= 1:
			return v
	if profile and profile.character_base:
		return profile.character_base.get_max_level()
	return 1


func _get_required_exp_from_table(level: int) -> int:
	var repo = _get_character_level_repository()
	if repo and repo.has_method("get_required_exp"):
		return maxi(0, int(repo.get_required_exp(_profession_id, level)))
	return 0


func _get_level_base_row_from_table(level: int) -> Dictionary:
	var repo = _get_character_level_repository()
	if repo and repo.has_method("get_base_stats_row"):
		var row_variant = repo.get_base_stats_row(_profession_id, level)
		if typeof(row_variant) == TYPE_DICTIONARY:
			return row_variant
	return {}


func _get_stats_level_entries() -> Array[LevelBaseStatsEntry]:
	var entity := get_parent()
	if entity == null:
		return []
	if not ("stats" in entity):
		return []
	var st = entity.stats
	if st == null:
		return []
	if not ("level_entries" in st):
		return []
	var entries_variant = st.level_entries
	if typeof(entries_variant) != TYPE_ARRAY:
		return []
	var result: Array[LevelBaseStatsEntry] = []
	for item in entries_variant:
		var entry := item as LevelBaseStatsEntry
		if entry:
			result.append(entry)
	return result


func _get_level_entry_from_stats(level: int) -> LevelBaseStatsEntry:
	var entries := _get_stats_level_entries()
	if entries.is_empty():
		return null
	var exact: LevelBaseStatsEntry = null
	var fallback: LevelBaseStatsEntry = null
	for entry in entries:
		if entry.level == level:
			exact = entry
			break
		if entry.level <= level:
			if fallback == null or entry.level > fallback.level:
				fallback = entry
	if exact:
		return exact
	return fallback


func _emit_event_bus(signal_name: String, args: Array = []) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var bus := tree.root.get_node_or_null("EventBus")
	if bus == null or not bus.has_signal(signal_name):
		return
	match args.size():
		0:
			bus.emit_signal(signal_name)
		1:
			bus.emit_signal(signal_name, args[0])
		2:
			bus.emit_signal(signal_name, args[0], args[1])
		3:
			bus.emit_signal(signal_name, args[0], args[1], args[2])
		4:
			bus.emit_signal(signal_name, args[0], args[1], args[2], args[3])
		5:
			bus.emit_signal(signal_name, args[0], args[1], args[2], args[3], args[4])
		_:
			push_warning("[ProgressionComponent] unsupported EventBus arg count: %d" % args.size())
