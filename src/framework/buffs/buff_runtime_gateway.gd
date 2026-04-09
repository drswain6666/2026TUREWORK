class_name BuffRuntimeGateway
extends RefCounted

enum RejectReason {
	NONE,
	INVALID_TARGET,
	MISSING_COMPONENT,
	INVALID_BUFF_DATA,
	INVALID_BUFF_ID,
}


static func get_buff_component(target: Node) -> BuffComponent:
	if target == null or not is_instance_valid(target):
		return null
	if not target.has_method("get_component"):
		return null
	return target.get_component(BuffComponent) as BuffComponent


static func has_buff(target: Node, buff_id: StringName) -> bool:
	if buff_id.is_empty():
		return false
	var buff_comp: BuffComponent = get_buff_component(target)
	if buff_comp == null:
		return false
	return buff_comp.has_buff(buff_id)


static func try_apply(
	target: Node,
	buff_data: BuffData,
	source: Node = null,
	caller: String = "BuffRuntimeGateway"
) -> Dictionary:
	var result := {"ok": false, "reason": RejectReason.NONE, "instance": null, "component": null}
	if buff_data == null or buff_data.buff_id.is_empty():
		result.reason = RejectReason.INVALID_BUFF_DATA
		push_warning("[%s] Invalid buff data" % caller)
		return result
	var buff_comp: BuffComponent = get_buff_component(target)
	if buff_comp == null:
		result.reason = RejectReason.MISSING_COMPONENT
		push_warning("[%s] Target missing BuffComponent" % caller)
		return result
	var instance: BuffInstance = buff_comp.apply_buff(buff_data, source)
	result.ok = instance != null
	result.instance = instance
	result.component = buff_comp
	if not result.ok:
		result.reason = RejectReason.INVALID_BUFF_DATA
	return result


static func try_remove(
	target: Node,
	buff_id: StringName,
	caller: String = "BuffRuntimeGateway"
) -> Dictionary:
	var result := {"ok": false, "reason": RejectReason.NONE, "component": null}
	if buff_id.is_empty():
		result.reason = RejectReason.INVALID_BUFF_ID
		push_warning("[%s] Invalid buff_id" % caller)
		return result
	var buff_comp: BuffComponent = get_buff_component(target)
	if buff_comp == null:
		result.reason = RejectReason.MISSING_COMPONENT
		return result
	if not buff_comp.has_buff(buff_id):
		result.reason = RejectReason.NONE
		result.ok = true
		result.component = buff_comp
		return result
	buff_comp.remove_buff(buff_id)
	result.ok = true
	result.component = buff_comp
	return result


static func remove_by_source(
	target: Node,
	source: Node,
	caller: String = "BuffRuntimeGateway"
) -> Dictionary:
	var result := {"ok": false, "reason": RejectReason.NONE, "component": null}
	if target == null or not is_instance_valid(target):
		result.reason = RejectReason.INVALID_TARGET
		push_warning("[%s] Invalid target" % caller)
		return result
	var buff_comp: BuffComponent = get_buff_component(target)
	if buff_comp == null:
		result.reason = RejectReason.MISSING_COMPONENT
		return result
	buff_comp.remove_buffs_by_source(source)
	result.ok = true
	result.component = buff_comp
	return result
