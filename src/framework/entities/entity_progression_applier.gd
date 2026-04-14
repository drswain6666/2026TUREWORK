## 实体等级数值应用到运行时组件（无状态）
##
## 将 [LevelBaseStatsEntry] / 资源字段同步到 [EntityStats]、[StatContainer]、生命/护盾/能量等组件。
## [br]调用方须传入已实现 [method Node.get_component] 的实体节点（通常为 [Entity]）。
class_name EntityProgressionApplier
extends RefCounted

const ShieldComponentScript: Script = preload("res://src/framework/components/shield_component.gd")
const EnergyComponentScript: Script = preload("res://src/framework/components/energy_component.gd")
const StaminaComponentScript: Script = preload("res://src/framework/components/stamina_component.gd")
const AbilityControllerScript: Script = preload("res://src/framework/abilities/base/ability_controller.gd")
const _EntityProgressionResolverScript = preload("res://src/framework/entities/entity_progression_resolver.gd")


## 英雄等级表行常为「增量覆盖」：未写的字段会落在 [LevelBaseStatsEntry] 脚本默认值上（与 [code]level_base_stats_entry.gd[/code] 一致，如 max_health=100、attack_power=10、speed=0）。
## [br]若直接 [method sync_stats_resource] 会把 [CharacterStats] 根上已配好的攻击/生命等整表冲掉，表现为攻击力变 10、血条 100、弹药与能量被清零等。
## [br]规则：当本行某字段仍等于等级行脚本默认值、且 [CharacterStats] 当前值与该默认值不同，则保留资源基线（根或上一级已写入 [member EntityStats] 的值）。
## [br]弹药/能量：若根与本行均为 0，再尝试从 [member CharacterStats.level_entries] 中扫描非零行作为后备（仍全 0 则需补表）。
## [br]仅对 [CharacterStats] 生效；敌人仍完全信任表行（见 [method _debug_validate_enemy_level_stats]）。
static func _effective_level_entry_for_character(stats: EntityStats, entry: LevelBaseStatsEntry) -> LevelBaseStatsEntry:
	var eff: LevelBaseStatsEntry = entry.duplicate() as LevelBaseStatsEntry
	if stats == null or not (stats is CharacterStats):
		return eff
	var cs: CharacterStats = stats as CharacterStats
	_merge_character_sparse_level_row_from_stats_baseline(cs, eff)
	_fill_character_ammo_baseline_from_level_table(cs, eff)
	_fill_character_energy_baseline_from_level_table(cs, eff)
	_fill_character_stamina_baseline_from_level_table(cs, eff)
	return eff


static func _merge_character_sparse_level_row_from_stats_baseline(cs: CharacterStats, eff: LevelBaseStatsEntry) -> void:
	if is_equal_approx(eff.max_health, 100.0) and not is_equal_approx(cs.max_health, eff.max_health):
		eff.max_health = cs.max_health
	if is_equal_approx(eff.speed, 0.0) and not is_equal_approx(cs.speed, eff.speed):
		eff.speed = cs.speed
	if is_equal_approx(eff.attack_power, 10.0) and not is_equal_approx(cs.attack_power, eff.attack_power):
		eff.attack_power = cs.attack_power
	if is_equal_approx(eff.attack_speed, 1.0) and not is_equal_approx(cs.attack_speed, eff.attack_speed):
		eff.attack_speed = cs.attack_speed
	if is_equal_approx(eff.defense, 0.0) and not is_equal_approx(cs.defense, eff.defense):
		eff.defense = cs.defense
	if is_equal_approx(eff.crit_rate, 0.0) and not is_equal_approx(cs.crit_rate, eff.crit_rate):
		eff.crit_rate = cs.crit_rate
	if is_equal_approx(eff.crit_damage, 1.5) and not is_equal_approx(cs.crit_damage, eff.crit_damage):
		eff.crit_damage = cs.crit_damage
	if is_equal_approx(eff.shield_max, 0.0) and not is_equal_approx(cs.shield_max, eff.shield_max):
		eff.shield_max = cs.shield_max
	if is_equal_approx(eff.shield_current, 0.0) and not is_equal_approx(cs.shield_current, eff.shield_current):
		eff.shield_current = cs.shield_current
	if is_equal_approx(eff.shield_regen_per_second, 0.0) and not is_equal_approx(
		cs.shield_regen_per_second, eff.shield_regen_per_second
	):
		eff.shield_regen_per_second = cs.shield_regen_per_second
	if is_equal_approx(eff.shield_unbroken_recovery_delay, 0.0) and not is_equal_approx(
		cs.shield_unbroken_recovery_delay, eff.shield_unbroken_recovery_delay
	):
		eff.shield_unbroken_recovery_delay = cs.shield_unbroken_recovery_delay
	if is_equal_approx(eff.shield_broken_recovery_delay, 0.0) and not is_equal_approx(
		cs.shield_broken_recovery_delay, eff.shield_broken_recovery_delay
	):
		eff.shield_broken_recovery_delay = cs.shield_broken_recovery_delay
	if eff.shield_type == 0 and cs.shield_type != 0:
		eff.shield_type = cs.shield_type
	if eff.shield_priority == 0 and cs.shield_priority != 0:
		eff.shield_priority = cs.shield_priority
	if is_equal_approx(eff.attack_range_points, 0.0) and not is_equal_approx(
		cs.attack_range_points, eff.attack_range_points
	):
		eff.attack_range_points = cs.attack_range_points
	if is_equal_approx(eff.magazine_max, 0.0) and not is_equal_approx(cs.magazine_max, eff.magazine_max):
		eff.magazine_max = cs.magazine_max
	if is_equal_approx(eff.reserve_ammo_max, 0.0) and not is_equal_approx(cs.reserve_ammo_max, eff.reserve_ammo_max):
		eff.reserve_ammo_max = cs.reserve_ammo_max
	if is_equal_approx(eff.reload_time_seconds, 0.0) and not is_equal_approx(
		cs.reload_time_seconds, eff.reload_time_seconds
	):
		eff.reload_time_seconds = cs.reload_time_seconds
	if is_equal_approx(eff.jam_chance, 0.0) and not is_equal_approx(cs.jam_chance, eff.jam_chance):
		eff.jam_chance = cs.jam_chance
	if is_equal_approx(eff.jam_auto_reload_delay_seconds, 0.0) and not is_equal_approx(
		cs.jam_auto_reload_delay_seconds, eff.jam_auto_reload_delay_seconds
	):
		eff.jam_auto_reload_delay_seconds = cs.jam_auto_reload_delay_seconds
	if is_equal_approx(eff.energy_max, 0.0) and not is_equal_approx(cs.energy_max, eff.energy_max):
		eff.energy_max = cs.energy_max
	if is_equal_approx(eff.energy_current, 0.0) and not is_equal_approx(cs.energy_current, eff.energy_current):
		eff.energy_current = cs.energy_current
	if is_equal_approx(eff.energy_regen_per_second, 0.0) and not is_equal_approx(
		cs.energy_regen_per_second, eff.energy_regen_per_second
	):
		eff.energy_regen_per_second = cs.energy_regen_per_second
	if is_equal_approx(eff.stamina_max, 0.0) and not is_equal_approx(cs.stamina_max, eff.stamina_max):
		eff.stamina_max = cs.stamina_max
	if is_equal_approx(eff.stamina_current, 0.0) and not is_equal_approx(cs.stamina_current, eff.stamina_current):
		eff.stamina_current = cs.stamina_current
	if is_equal_approx(eff.stamina_regen_per_second, 0.0) and not is_equal_approx(
		cs.stamina_regen_per_second, eff.stamina_regen_per_second
	):
		eff.stamina_regen_per_second = cs.stamina_regen_per_second
	if is_equal_approx(eff.health_regen_per_second, 0.0) and not is_equal_approx(
		cs.health_regen_per_second, eff.health_regen_per_second
	):
		eff.health_regen_per_second = cs.health_regen_per_second


static func _fill_character_ammo_baseline_from_level_table(cs: CharacterStats, eff: LevelBaseStatsEntry) -> void:
	var best_m: float = 0.0
	var best_r: float = 0.0
	var best_reload: float = 0.0
	for item: Variant in _EntityProgressionResolverScript.get_level_entries(cs):
		var row: LevelBaseStatsEntry = item as LevelBaseStatsEntry
		if row == null:
			continue
		if row.magazine_max > best_m:
			best_m = row.magazine_max
		if row.reserve_ammo_max > best_r:
			best_r = row.reserve_ammo_max
		if row.reload_time_seconds > best_reload:
			best_reload = row.reload_time_seconds
	if eff.magazine_max <= 0.0 and best_m > 0.0:
		eff.magazine_max = best_m
	if eff.reserve_ammo_max <= 0.0 and best_r > 0.0:
		eff.reserve_ammo_max = best_r
	if eff.reload_time_seconds <= 0.0 and best_reload > 0.0:
		eff.reload_time_seconds = best_reload


static func _fill_character_energy_baseline_from_level_table(cs: CharacterStats, eff: LevelBaseStatsEntry) -> void:
	if eff.energy_max > 0.0 or cs.energy_max > 0.0:
		return
	var best_row: LevelBaseStatsEntry = null
	for item: Variant in _EntityProgressionResolverScript.get_level_entries(cs):
		var row: LevelBaseStatsEntry = item as LevelBaseStatsEntry
		if row == null or row.energy_max <= 0.0:
			continue
		if best_row == null or row.energy_max > best_row.energy_max:
			best_row = row
	if best_row == null:
		return
	eff.energy_max = best_row.energy_max
	if best_row.energy_current > 0.0:
		eff.energy_current = best_row.energy_current
	else:
		eff.energy_current = best_row.energy_max
	if best_row.energy_regen_per_second > 0.0:
		eff.energy_regen_per_second = best_row.energy_regen_per_second


static func _fill_character_stamina_baseline_from_level_table(cs: CharacterStats, eff: LevelBaseStatsEntry) -> void:
	if eff.stamina_max > 0.0 or cs.stamina_max > 0.0:
		return
	var best_row: LevelBaseStatsEntry = null
	for item: Variant in _EntityProgressionResolverScript.get_level_entries(cs):
		var row: LevelBaseStatsEntry = item as LevelBaseStatsEntry
		if row == null or row.stamina_max <= 0.0:
			continue
		if best_row == null or row.stamina_max > best_row.stamina_max:
			best_row = row
	if best_row == null:
		return
	eff.stamina_max = best_row.stamina_max
	if best_row.stamina_current > 0.0:
		eff.stamina_current = best_row.stamina_current
	else:
		eff.stamina_current = best_row.stamina_max
	if best_row.stamina_regen_per_second > 0.0:
		eff.stamina_regen_per_second = best_row.stamina_regen_per_second


static func sync_stats_resource(stats: EntityStats, entry: LevelBaseStatsEntry) -> void:
	if stats == null:
		return
	stats.max_health = entry.max_health
	stats.speed = entry.speed
	stats.attack_power = entry.attack_power
	stats.attack_speed = entry.attack_speed
	stats.defense = entry.defense
	stats.crit_rate = entry.crit_rate
	stats.crit_damage = entry.crit_damage
	stats.shield_max = entry.shield_max
	stats.shield_current = entry.shield_current
	stats.shield_regen_per_second = entry.shield_regen_per_second
	stats.shield_unbroken_recovery_delay = entry.shield_unbroken_recovery_delay
	stats.shield_broken_recovery_delay = entry.shield_broken_recovery_delay
	stats.shield_type = entry.shield_type
	stats.shield_priority = entry.shield_priority
	stats.energy_max = entry.energy_max
	stats.energy_current = entry.energy_current
	stats.energy_regen_per_second = entry.energy_regen_per_second
	stats.stamina_max = entry.stamina_max
	stats.stamina_current = entry.stamina_current
	stats.stamina_regen_per_second = entry.stamina_regen_per_second
	stats.health_regen_per_second = entry.health_regen_per_second
	stats.attack_range_points = entry.attack_range_points
	stats.magazine_max = entry.magazine_max
	stats.reserve_ammo_max = entry.reserve_ammo_max
	stats.reload_time_seconds = entry.reload_time_seconds
	stats.jam_chance = entry.jam_chance
	stats.jam_auto_reload_delay_seconds = entry.jam_auto_reload_delay_seconds


static func apply_level(
	entity: Node,
	stats: EntityStats,
	level: int,
	preserve_current_vitals: bool
) -> void:
	var stats_entry: LevelBaseStatsEntry = _EntityProgressionResolverScript.get_level_entry(stats, level)
	if stats_entry == null:
		return
	var eff_entry: LevelBaseStatsEntry = _effective_level_entry_for_character(stats, stats_entry)
	var hp: HealthComponent = entity.get_component(HealthComponent) as HealthComponent
	var shield: Node = entity.get_component(ShieldComponentScript) as Node
	var energy: Node = entity.get_component(EnergyComponentScript) as Node
	var stamina: Node = entity.get_component(StaminaComponentScript) as Node
	var preserved_hp_current: float = hp.current_health if (preserve_current_vitals and hp) else 0.0
	var preserved_energy_current: float = energy.get_current_energy() if (preserve_current_vitals and energy and energy.has_method("get_current_energy")) else 0.0
	sync_stats_resource(stats, eff_entry)
	var stat_container: StatContainer = entity.get_component(StatContainer) as StatContainer
	if stat_container:
		stat_container.set_base_stat(StatType.Type.MAX_HEALTH, eff_entry.max_health)
		stat_container.set_base_stat(StatType.Type.MAX_ENERGY, eff_entry.energy_max)
		var current_energy_base: float = eff_entry.energy_current
		if preserve_current_vitals and energy:
			current_energy_base = preserved_energy_current
		stat_container.set_base_stat(StatType.Type.CURRENT_ENERGY, current_energy_base)
		stat_container.set_base_stat(StatType.Type.ENERGY_REGEN, eff_entry.energy_regen_per_second)
		stat_container.set_base_stat(StatType.Type.HEALTH_REGEN, eff_entry.health_regen_per_second)
		stat_container.set_base_stat(StatType.Type.MOVE_SPEED, eff_entry.speed)
		stat_container.set_base_stat(StatType.Type.ATTACK_POWER, eff_entry.attack_power)
		stat_container.set_base_stat(StatType.Type.ATTACK_SPEED, eff_entry.attack_speed)
		stat_container.set_base_stat(StatType.Type.DEFENSE, eff_entry.defense)
		stat_container.set_base_stat(StatType.Type.CRIT_RATE, eff_entry.crit_rate)
		stat_container.set_base_stat(StatType.Type.CRIT_DAMAGE, eff_entry.crit_damage)
		stat_container.set_base_stat(StatType.Type.ATTACK_RANGE_POINTS, eff_entry.attack_range_points)
		stat_container.set_base_stat(StatType.Type.MAGAZINE_MAX, eff_entry.magazine_max)
		stat_container.set_base_stat(StatType.Type.RESERVE_AMMO_MAX, eff_entry.reserve_ammo_max)
		stat_container.set_base_stat(StatType.Type.RELOAD_TIME_SECONDS, eff_entry.reload_time_seconds)
		stat_container.set_base_stat(StatType.Type.JAM_CHANCE, eff_entry.jam_chance)
		stat_container.set_base_stat(
			StatType.Type.JAM_AUTO_RELOAD_DELAY_SECONDS, eff_entry.jam_auto_reload_delay_seconds
		)
		ProgressionEventBus.emit_character_stat_changed(StatType.Type.MAX_HEALTH, 0.0, eff_entry.max_health)
	if hp:
		hp.max_health = maxf(1.0, eff_entry.max_health)
		if preserve_current_vitals:
			hp.current_health = clampf(preserved_hp_current, 0.0, hp.max_health)
		else:
			hp.current_health = clampf(hp.max_health, 0.0, hp.max_health)
		hp.health_changed.emit(hp.current_health, hp.max_health)
	if shield and stats:
		if preserve_current_vitals and shield.has_method("apply_level_stats_preserve_current"):
			shield.apply_level_stats_preserve_current(stats)
		else:
			shield.initialize_from_stats(stats)
	if energy and stats:
		if preserve_current_vitals and energy.has_method("apply_level_stats_preserve_current"):
			energy.apply_level_stats_preserve_current(stats)
		else:
			energy.initialize_from_stats(stats)
	if stamina and stats:
		if preserve_current_vitals and stamina.has_method("apply_level_stats_preserve_current"):
			stamina.apply_level_stats_preserve_current(stats)
		else:
			stamina.initialize_from_stats(stats)
	var ability_controller: Node = entity.get_component(AbilityControllerScript) as Node
	if ability_controller and ability_controller.has_method("_sync_sensor_range"):
		ability_controller._sync_sensor_range()
	_debug_validate_enemy_level_stats(stats, stats_entry, level)


## Debug 构建下：敌人应用 LevelEntry 后做哨兵检查，避免坏 .tres 静默落回脚本默认值后才在玩法里暴露。
static func _debug_validate_enemy_level_stats(stats: EntityStats, entry: LevelBaseStatsEntry, applied_level: int) -> void:
	if not OS.is_debug_build():
		return
	if stats == null or entry == null:
		return
	if not (stats is EnemyStats):
		return
	var es: EnemyStats = stats as EnemyStats
	if es.monster_id <= 0:
		return
	if entry.max_health <= 0.0:
		push_error(
			"Enemy LevelEntry 异常：monster_id=%s 应用等级=%s max_health=%s（<=0）。请检查 resources/stats/enemies 与导表同步。"
			% [es.monster_id, applied_level, entry.max_health]
		)
	if entry.speed < 0.0:
		push_error(
			"Enemy LevelEntry 异常：monster_id=%s 应用等级=%s speed=%s（<0）。请检查 resources/stats/enemies 与导表同步。"
			% [es.monster_id, applied_level, entry.speed]
		)
	## LevelBaseStatsEntry 默认 speed=0，与「表配移速 0」（宝箱等静止单位）在数值上相同，无法区分是否缺字段。
	## 仅对非宝箱职业做哨兵：移速为 0 时提示可能未跑 sync_stats_json_to_tres。
	if is_zero_approx(entry.speed) and es.profession_id != &"chest_basic":
		push_error(
			"Enemy 移速为 0（可能未同步）monster_id=%s 应用等级=%s。若 LevelEntry 缺 speed 字段请运行 sync_stats_json_to_tres.py。"
			% [es.monster_id, applied_level]
		)
