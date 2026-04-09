class_name AbilityApplyBuff
extends AbilityComponent

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const BuffRuntimeGatewayScript = preload("res://src/framework/buffs/buff_runtime_gateway.gd")

enum TargetType {
	SELF,
	TARGET,
}

@export var buff_id: StringName = &""
@export var target_type: TargetType = TargetType.TARGET
@export var notify_ability_finish_on_buff_removed: bool = true

var _buff_comp: BuffComponent = null
var _buff_id: StringName = &""
var _ability: Ability = null


func _activate(context: AbilityContext) -> void:
	var resolved_buff_data: BuffData = _resolve_buff_data()
	if resolved_buff_data == null:
		return

	var target: Node = null
	var source: Node = context.caster
	match target_type:
		TargetType.SELF:
			target = context.caster
		TargetType.TARGET:
			if context.targets.size() > 0 and context.targets[0] is Node:
				target = context.targets[0] as Node

	if target == null:
		if target_type == TargetType.SELF:
			target = context.caster
		else:
			push_warning("[AbilityApplyBuff] Failed to resolve buff target")
			return

	var apply_result: Dictionary = BuffRuntimeGatewayScript.try_apply(
		target,
		resolved_buff_data,
		source,
		"AbilityApplyBuff"
	)
	if not bool(apply_result.get("ok", false)):
		return

	var buff_comp: BuffComponent = apply_result.get("component") as BuffComponent
	var buff_instance: BuffInstance = apply_result.get("instance") as BuffInstance

	if notify_ability_finish_on_buff_removed and buff_instance != null and buff_comp != null:
		_ability = context.ability
		_buff_comp = buff_comp
		_buff_id = resolved_buff_data.buff_id
		if not buff_comp.buff_removed.is_connected(_on_buff_removed):
			buff_comp.buff_removed.connect(_on_buff_removed)


func _exit_tree() -> void:
	if _buff_comp != null and _buff_comp.buff_removed.is_connected(_on_buff_removed):
		_buff_comp.buff_removed.disconnect(_on_buff_removed)
	_buff_comp = null
	_buff_id = &""
	_ability = null


func _on_buff_removed(removed_buff_id: StringName) -> void:
	if removed_buff_id != _buff_id or _ability == null:
		return
	_ability.finish()
	if _buff_comp != null and _buff_comp.buff_removed.is_connected(_on_buff_removed):
		_buff_comp.buff_removed.disconnect(_on_buff_removed)
	_buff_comp = null
	_buff_id = &""
	_ability = null


func _resolve_buff_data() -> BuffData:
	if buff_id.is_empty():
		push_warning("[AbilityApplyBuff] Missing buff_id")
		return null
	var data: BuffData = GameDataScript.get_buff_data(buff_id)
	if data == null:
		push_warning("[AbilityApplyBuff] BuffRepository missing buff_id: %s" % String(buff_id))
	return data
