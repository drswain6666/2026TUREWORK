## 实体等级数值应用到运行时组件（无状态）
##
## 将 [LevelBaseStatsEntry] / 资源字段同步到 [EntityStats]、[StatContainer]、生命/护盾/能量等组件。
## [br]调用方须传入已实现 [method Node.get_component] 的实体节点（通常为 [Entity]）。
class_name EntityProgressionApplier
extends RefCounted

const ShieldComponentScript: Script = preload("res://src/framework/components/shield_component.gd")
const EnergyComponentScript: Script = preload("res://src/framework/components/energy_component.gd")
const AbilityControllerScript: Script = preload("res://src/framework/abilities/base/ability_controller.gd")
const _EntityProgressionResolverScript = preload("res://src/framework/entities/entity_progression_resolver.gd")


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
	stats.health_regen_per_second = entry.health_regen_per_second
	stats.attack_range_points = entry.attack_range_points


static func apply_level(
	entity: Node,
	stats: EntityStats,
	level: int,
	preserve_current_vitals: bool
) -> void:
	var stats_entry: LevelBaseStatsEntry = _EntityProgressionResolverScript.get_level_entry(stats, level)
	if stats_entry == null:
		return
	var hp: HealthComponent = entity.get_component(HealthComponent) as HealthComponent
	var shield: Node = entity.get_component(ShieldComponentScript) as Node
	var energy: Node = entity.get_component(EnergyComponentScript) as Node
	var preserved_hp_current: float = hp.current_health if (preserve_current_vitals and hp) else 0.0
	var preserved_energy_current: float = energy.get_current_energy() if (preserve_current_vitals and energy and energy.has_method("get_current_energy")) else 0.0
	sync_stats_resource(stats, stats_entry)
	var stat_container: StatContainer = entity.get_component(StatContainer) as StatContainer
	if stat_container:
		stat_container.set_base_stat(StatType.Type.MAX_HEALTH, stats_entry.max_health)
		stat_container.set_base_stat(StatType.Type.MAX_ENERGY, stats_entry.energy_max)
		var current_energy_base: float = stats_entry.energy_current
		if preserve_current_vitals and energy:
			current_energy_base = preserved_energy_current
		stat_container.set_base_stat(StatType.Type.CURRENT_ENERGY, current_energy_base)
		stat_container.set_base_stat(StatType.Type.ENERGY_REGEN, stats_entry.energy_regen_per_second)
		stat_container.set_base_stat(StatType.Type.HEALTH_REGEN, stats_entry.health_regen_per_second)
		stat_container.set_base_stat(StatType.Type.MOVE_SPEED, stats_entry.speed)
		stat_container.set_base_stat(StatType.Type.ATTACK_POWER, stats_entry.attack_power)
		stat_container.set_base_stat(StatType.Type.ATTACK_SPEED, stats_entry.attack_speed)
		stat_container.set_base_stat(StatType.Type.DEFENSE, stats_entry.defense)
		stat_container.set_base_stat(StatType.Type.CRIT_RATE, stats_entry.crit_rate)
		stat_container.set_base_stat(StatType.Type.CRIT_DAMAGE, stats_entry.crit_damage)
		stat_container.set_base_stat(StatType.Type.ATTACK_RANGE_POINTS, stats_entry.attack_range_points)
		ProgressionEventBus.emit_character_stat_changed(StatType.Type.MAX_HEALTH, 0.0, stats_entry.max_health)
	if hp:
		hp.max_health = maxf(1.0, stats_entry.max_health)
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
