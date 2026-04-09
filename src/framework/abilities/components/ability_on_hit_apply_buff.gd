class_name AbilityOnHitApplyBuff
extends AbilityComponent

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const BuffRuntimeGatewayScript = preload("res://src/framework/buffs/buff_runtime_gateway.gd")

@export var buff_id: StringName = &""

enum TargetType {
	HIT_TARGET,
	SELF,
}

@export var target_type: TargetType = TargetType.HIT_TARGET

var _cached_context: AbilityContext = null
var _parent_ability: Ability = null


func _ready() -> void:
	_parent_ability = _find_parent_ability()
	if _parent_ability != null and not _parent_ability.ability_hit.is_connected(_on_ability_hit):
		_parent_ability.ability_hit.connect(_on_ability_hit)


func _exit_tree() -> void:
	if _parent_ability != null and is_instance_valid(_parent_ability):
		if _parent_ability.ability_hit.is_connected(_on_ability_hit):
			_parent_ability.ability_hit.disconnect(_on_ability_hit)
	_parent_ability = null


func _find_parent_ability() -> Ability:
	var parent: Node = get_parent()
	while parent != null:
		if parent is Ability:
			return parent as Ability
		parent = parent.get_parent()
	return null


func _on_ability_hit(hit_target: Node, context: AbilityContext) -> void:
	var resolved: BuffData = _resolve_buff_data()
	if resolved == null:
		return

	var buff_target: Node = null
	var source: Node = context.caster
	match target_type:
		TargetType.HIT_TARGET:
			buff_target = hit_target
		TargetType.SELF:
			buff_target = context.caster

	if buff_target == null:
		push_warning("[AbilityOnHitApplyBuff] Failed to resolve buff target")
		return

	BuffRuntimeGatewayScript.try_apply(
		buff_target,
		resolved,
		source,
		"AbilityOnHitApplyBuff"
	)


func _resolve_buff_data() -> BuffData:
	if buff_id.is_empty():
		push_warning("[AbilityOnHitApplyBuff] Missing buff_id")
		return null
	var data: BuffData = GameDataScript.get_buff_data(buff_id)
	if data == null:
		push_warning("[AbilityOnHitApplyBuff] BuffRepository missing buff_id: %s" % String(buff_id))
	return data


func _activate(context: AbilityContext) -> void:
	_cached_context = context
