## 3 选 1 属性：开启条件、扣点、施加 modifier
class_name AttributeProgressionRuntime
extends RefCounted

const AbilityControllerScript = preload("res://src/framework/abilities/base/ability_controller.gd")
const StatContainerScript = preload("res://src/framework/components/stat_container.gd")
const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const AttributePoolRuntimeScript = preload("res://src/framework/stats/attribute/attribute_pool_runtime.gd")
const ProgressionRejectReasonScript = preload("res://src/core/progression/progression_reject_reason.gd")

const ATTRIBUTE_PICK_COST: int = 1


static func can_open_attribute_select(entity: Entity) -> bool:
	if entity == null or not entity.is_in_group("character"):
		return false
	var unlock: int = GameDataScript.get_attribute_select_unlock_level()
	if unlock > 0 and entity.current_level < unlock:
		return false
	if entity.get_available_skill_points() < ATTRIBUTE_PICK_COST:
		return false
	var pool: Array = _get_pool_entries()
	if pool.is_empty():
		return false
	var cid: StringName = _entity_character_id(entity)
	var filtered: Array = AttributePoolRuntimeScript.filter_entries(cid, entity.current_level, pool)
	return not filtered.is_empty()


static func try_open_attribute_select(entity: Entity) -> bool:
	if entity == null or not entity.is_in_group("character"):
		_emit_reject(entity, ProgressionRejectReasonScript.Type.INVALID_ENTITY, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_OPEN)
		return false
	var unlock: int = GameDataScript.get_attribute_select_unlock_level()
	if unlock > 0 and entity.current_level < unlock:
		_emit_reject(entity, ProgressionRejectReasonScript.Type.ATTRIBUTE_NOT_UNLOCKED, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_OPEN)
		return false
	if entity.get_available_skill_points() < ATTRIBUTE_PICK_COST:
		_emit_reject(entity, ProgressionRejectReasonScript.Type.SKILL_POINTS_NOT_ENOUGH, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_OPEN)
		return false
	var pool: Array = _get_pool_entries()
	if pool.is_empty():
		_emit_reject(entity, ProgressionRejectReasonScript.Type.ATTRIBUTE_POOL_EMPTY, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_OPEN)
		return false
	var cid: StringName = _entity_character_id(entity)
	var filtered: Array = AttributePoolRuntimeScript.filter_entries(cid, entity.current_level, pool)
	if filtered.is_empty():
		_emit_reject(entity, ProgressionRejectReasonScript.Type.ATTRIBUTE_OPTIONS_EMPTY, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_OPEN)
		return false
	var opts: Array = AttributePoolRuntimeScript.roll_options(cid, entity.current_level, 3, pool)
	if opts.is_empty():
		_emit_reject(entity, ProgressionRejectReasonScript.Type.ATTRIBUTE_OPTIONS_EMPTY, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_OPEN)
		return false
	ProgressionEventBus.emit_attribute_select_requested(entity, opts)
	return true


static func apply_attribute_option(entity: Entity, option: Variant) -> bool:
	if entity == null or option == null:
		push_warning("[AttributeProgressionRuntime] apply_attribute_option: entity or option is null")
		_emit_reject(entity, ProgressionRejectReasonScript.Type.INVALID_OPTION, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_APPLY)
		return false
	var ac: Node = entity.get_component(AbilityControllerScript)
	if ac == null or not ac.has_method("try_spend_skill_points"):
		push_warning("[AttributeProgressionRuntime] apply_attribute_option: missing AbilityController or try_spend_skill_points")
		_emit_reject(entity, ProgressionRejectReasonScript.Type.MISSING_CONTROLLER, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_APPLY)
		return false
	if not ac.try_spend_skill_points(ATTRIBUTE_PICK_COST):
		push_warning("[AttributeProgressionRuntime] apply_attribute_option: insufficient skill points")
		_emit_reject(entity, ProgressionRejectReasonScript.Type.SKILL_POINTS_NOT_ENOUGH, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_APPLY)
		return false
	var sc: Node = entity.get_component(StatContainerScript)
	if sc == null or not sc.has_method("add_modifier"):
		push_warning("[AttributeProgressionRuntime] apply_attribute_option: missing StatContainer, refunding points")
		ac.call("grant_skill_points", ATTRIBUTE_PICK_COST)
		_emit_reject(entity, ProgressionRejectReasonScript.Type.MISSING_STAT_CONTAINER, ProgressionRejectReasonScript.RequestKind.ATTRIBUTE_SELECT_APPLY)
		return false
	var o: Variant = option
	var mod := StatModifier.create(
		o.stat_type,
		o.value,
		o.modify_layer,
		o.source_id,
		-1.0
	)
	sc.add_modifier(mod)
	ProgressionEventBus.emit_attribute_selected(entity, option)
	return true


static func _emit_reject(entity: Entity, reason: int, request_kind: int) -> void:
	if entity == null:
		return
	ProgressionEventBus.emit_progression_request_rejected(entity.get_instance_id(), reason, request_kind)


static func _entity_character_id(entity: Entity) -> StringName:
	if entity.stats == null:
		return &""
	return entity.stats.profession_id


static func _get_pool_entries() -> Array:
	if not is_instance_valid(AttributePoolRepository):
		return []
	return AttributePoolRepository.get_entries()
