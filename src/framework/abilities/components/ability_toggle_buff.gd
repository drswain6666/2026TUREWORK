class_name AbilityToggleBuff
extends AbilityComponent

const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const BuffRuntimeGatewayScript = preload("res://src/framework/buffs/buff_runtime_gateway.gd")

@export var buff_id: StringName = &""


func should_execute_in_phase(phase: Ability.CastPhase) -> bool:
	return phase == Ability.CastPhase.ACTIVE


func _activate(context: AbilityContext) -> void:
	if buff_id.is_empty():
		push_warning("[AbilityToggleBuff] Missing buff_id")
		return
	var data: BuffData = GameDataScript.get_buff_data(buff_id)
	if data == null:
		push_warning("[AbilityToggleBuff] BuffRepository missing buff_id: %s" % String(buff_id))
		return

	var caster: Node = context.caster
	if caster == null:
		return

	if BuffRuntimeGatewayScript.has_buff(caster, buff_id):
		BuffRuntimeGatewayScript.try_remove(caster, buff_id, "AbilityToggleBuff")
	else:
		BuffRuntimeGatewayScript.try_apply(caster, data, caster, "AbilityToggleBuff")
