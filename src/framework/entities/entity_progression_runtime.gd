## Entity progression runtime helpers.
##
## Keeps level initialization and exp progression out of Entity so the
## base class stays focused on orchestration and public API.
class_name EntityProgressionRuntime
extends RefCounted

const AbilityControllerScript: Script = preload("res://src/framework/abilities/base/ability_controller.gd")
const SkillCatalogScript = preload("res://src/core/skill_catalog.gd")
const _EntityProgressionResolverScript = preload("res://src/framework/entities/entity_progression_resolver.gd")
const _EntityProgressionApplierScript = preload("res://src/framework/entities/entity_progression_applier.gd")


static func initialize(entity: Entity, level_override: int = -1) -> void:
	if entity.stats == null or not ("profession_id" in entity.stats):
		return
	var profession_id: StringName = entity.stats.profession_id
	if profession_id.is_empty():
		return
	var entries: Array[LevelBaseStatsEntry] = _EntityProgressionResolverScript.get_level_entries(entity.stats)
	if entries.is_empty():
		return

	entity.current_level = _EntityProgressionResolverScript.resolve_initial_level(entries)
	entity.max_level = _EntityProgressionResolverScript.resolve_max_level(entries)
	if level_override < 1 and ("level" in entity.stats):
		level_override = maxi(1, int(entity.stats.level))
	if level_override >= 1:
		entity.current_level = clampi(level_override, 1, entity.max_level)

	entity.current_exp = 0
	entity.required_exp = _EntityProgressionResolverScript.get_required_exp(
		entity.stats,
		entity.current_level,
		entity.current_level,
		entity.max_level
	)

	var initial_skill_points: int = 0
	var upgrade_cost_constant: int = 1
	var skill_repo: Node = _get_skill_repository()
	if skill_repo:
		initial_skill_points = SkillCatalogScript.get_initial_skill_points()
		upgrade_cost_constant = SkillCatalogScript.get_upgrade_cost_constant()

	_EntityProgressionApplierScript.apply_level(entity, entity.stats, entity.current_level, false)
	var ac: Node = entity.get_component(AbilityControllerScript)
	if ac and ac.has_method("initialize_skill_progression"):
		ac.initialize_skill_progression(initial_skill_points, upgrade_cost_constant)

	ProgressionEventBus.emit_progression_initialized(
		entity,
		entity.current_level,
		entity.max_level,
		entity.current_exp,
		entity.required_exp
	)
	ProgressionEventBus.emit_experience_changed(
		entity,
		entity.current_exp,
		entity.required_exp,
		entity.get_exp_fill_ratio()
	)
	if ac == null:
		ProgressionEventBus.emit_skill_points_changed(entity, initial_skill_points)


static func add_experience(entity: Entity, amount: int) -> void:
	if amount <= 0 or entity.current_level >= entity.max_level:
		return

	entity.current_exp = maxi(0, entity.current_exp + amount)
	ProgressionEventBus.emit_experience_changed(
		entity,
		entity.current_exp,
		entity.required_exp,
		entity.get_exp_fill_ratio()
	)

	while (
		entity.current_level < entity.max_level
		and entity.required_exp > 0
		and entity.current_exp >= entity.required_exp
	):
		var old_level: int = entity.current_level
		entity.current_exp = maxi(0, entity.current_exp - entity.required_exp) if entity.CARRY_OVERFLOW_EXP else 0
		entity.current_level = mini(entity.max_level, entity.current_level + 1)
		_EntityProgressionApplierScript.apply_level(entity, entity.stats, entity.current_level, true)
		_grant_level_skill_points(entity)
		entity.required_exp = _EntityProgressionResolverScript.get_required_exp(
			entity.stats,
			entity.current_level,
			entity.current_level,
			entity.max_level
		)
		ProgressionEventBus.emit_level_up(entity, old_level, entity.current_level)
		ProgressionEventBus.emit_experience_changed(
			entity,
			entity.current_exp,
			entity.required_exp,
			entity.get_exp_fill_ratio()
		)
		if entity.current_level >= entity.max_level:
			entity.current_exp = 0
			entity.required_exp = 0
			ProgressionEventBus.emit_experience_changed(
				entity,
				entity.current_exp,
				entity.required_exp,
				entity.get_exp_fill_ratio()
			)
			break


static func _grant_level_skill_points(entity: Entity) -> void:
	var gain: int = 0
	var skill_repo: Node = _get_skill_repository()
	if skill_repo:
		gain = SkillCatalogScript.get_skill_points_per_level()
	if gain <= 0:
		return

	var ac: Node = entity.get_component(AbilityControllerScript)
	if ac and ac.has_method("grant_skill_points"):
		ac.grant_skill_points(gain)


static func _get_skill_repository() -> Node:
	return SkillCatalogScript.get_repository()
