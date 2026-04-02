## 持续开关技能：由 AbilityController 驱动，不走 Ability 三阶段时间轴。
class_name AbilitySustainedToggle
extends Node

@export var buff_id: StringName = &""


func is_active(caster: Node) -> bool:
	if caster == null or not caster.has_method("get_component"):
		return false
	var buff_comp: BuffComponent = caster.get_component(BuffComponent) as BuffComponent
	if buff_comp == null:
		return false
	return buff_comp.has_buff(buff_id)


func turn_on(caster: Node) -> void:
	if buff_id.is_empty():
		push_warning("[AbilitySustainedToggle] 未配置 buff_id")
		return
	if not is_instance_valid(BuffRepository):
		push_warning("[AbilitySustainedToggle] 未找到 BuffRepository 自动加载")
		return
	var data: BuffData = BuffRepository.get_buff_data(buff_id)
	if data == null:
		push_warning("[AbilitySustainedToggle] BuffRepository 找不到 buff_id: %s" % buff_id)
		return
	if caster == null or not caster.has_method("get_component"):
		return
	var buff_comp: BuffComponent = caster.get_component(BuffComponent) as BuffComponent
	if buff_comp == null:
		push_warning("[AbilitySustainedToggle] 施法者无 BuffComponent")
		return
	if buff_comp.has_buff(buff_id):
		return
	buff_comp.apply_buff(data, caster)
	_play_toggle_sound(caster)


func turn_off(caster: Node) -> void:
	if buff_id.is_empty() or caster == null or not caster.has_method("get_component"):
		return
	var buff_comp: BuffComponent = caster.get_component(BuffComponent) as BuffComponent
	if buff_comp == null:
		return
	if buff_comp.has_buff(buff_id):
		buff_comp.remove_buff(buff_id)
	_play_toggle_sound(caster)


func _play_toggle_sound(caster: Node) -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	for child in parent.get_children():
		if child is AbilityPlaySound:
			var cfg: AudioConfig = (child as AbilityPlaySound).audio_config
			if cfg == null or not (caster is Node2D):
				continue
			AudioController.play(cfg, (caster as Node2D).global_position)
			return