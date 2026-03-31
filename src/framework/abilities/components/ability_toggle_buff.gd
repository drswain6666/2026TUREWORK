## 开关型 Buff：已有该 buff_id 则移除，否则施加（适合无 CD 耗蓝 stance）。
class_name AbilityToggleBuff
extends AbilityComponent


@export var buff_id: StringName = &""
@export var buff_data: BuffData


func should_execute_in_phase(phase: Ability.CastPhase) -> bool:
	return phase == Ability.CastPhase.ACTIVE


func _activate(context: AbilityContext) -> void:
	if buff_id.is_empty() or buff_data == null:
		push_warning("[AbilityToggleBuff] 缺少 buff_id 或 buff_data")
		return
	var caster: Node = context.caster
	if caster == null or not caster.has_method("get_component"):
		return
	var buff_comp: BuffComponent = caster.get_component(BuffComponent) as BuffComponent
	if buff_comp == null:
		push_warning("[AbilityToggleBuff] 施法者无 BuffComponent")
		return
	if buff_comp.has_buff(buff_id):
		buff_comp.remove_buff(buff_id)
	else:
		buff_comp.apply_buff(buff_data, caster)
