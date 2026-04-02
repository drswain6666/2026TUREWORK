## 开关型 Buff：已有该 buff_id 则移除，否则施加（适合无 CD 耗蓝 stance）。
class_name AbilityToggleBuff
extends AbilityComponent


@export var buff_id: StringName = &""


func should_execute_in_phase(phase: Ability.CastPhase) -> bool:
	return phase == Ability.CastPhase.ACTIVE


func _activate(context: AbilityContext) -> void:
	if buff_id.is_empty():
		push_warning("[AbilityToggleBuff] 未配置 buff_id")
		return
	if not is_instance_valid(BuffRepository):
		push_warning("[AbilityToggleBuff] 未找到 BuffRepository 自动加载")
		return
	var data: BuffData = BuffRepository.get_buff_data(buff_id)
	if data == null:
		push_warning("[AbilityToggleBuff] BuffRepository 找不到 buff_id: %s" % buff_id)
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
		buff_comp.apply_buff(data, caster)
