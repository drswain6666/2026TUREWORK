## Unified runtime inventory boundary for gameplay and UI callers.
class_name InventoryRuntime
extends RefCounted

static var _runtime: Node = null


static func bind_runtime(runtime: Node) -> void:
	if runtime == null:
		_runtime = null
		return
	if not _is_compatible_runtime(runtime):
		push_warning("[InventoryRuntime] Ignored incompatible runtime binding")
		return
	_runtime = runtime


static func unbind_runtime(runtime: Node = null) -> void:
	if runtime == null or runtime == _runtime:
		_runtime = null


static func has_active_runtime() -> bool:
	return _get_runtime() != null


static func get_bound_runtime() -> Node:
	return _get_runtime()


static func _get_runtime() -> Node:
	if is_instance_valid(_runtime):
		return _runtime
	return null


static func _is_compatible_runtime(runtime: Node) -> bool:
	if runtime == null:
		return false
	var required_methods: Array[StringName] = [
		&"add_item",
		&"clear",
		&"set_owner_entity",
		&"try_use_slot",
		&"try_merge_or_move",
		&"discard_slot",
		&"get_slot_item_id",
		&"get_slot_count",
		&"get_slot_cooldown_remaining",
		&"get_slot_cooldown_max_for_slot",
		&"get_debug_dump",
	]
	for method_name: StringName in required_methods:
		if not runtime.has_method(method_name):
			return false
	return true


static func add_item(item_id: StringName, count: int) -> int:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return count
	return runtime.add_item(item_id, count)


static func clear() -> void:
	var runtime: Node = _get_runtime()
	if runtime != null:
		runtime.clear()


static func set_owner_entity(entity: Node) -> void:
	var runtime: Node = _get_runtime()
	if runtime != null:
		runtime.set_owner_entity(entity)


static func try_use_slot(slot_index: int) -> bool:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return false
	return bool(runtime.try_use_slot(slot_index))


static func try_merge_or_move(from_slot: int, to_slot: int) -> bool:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return false
	return bool(runtime.try_merge_or_move(from_slot, to_slot))


static func discard_slot(slot_index: int, world_position: Vector2) -> bool:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return false
	return bool(runtime.discard_slot(slot_index, world_position))


static func get_slot_item_id(slot_index: int) -> StringName:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return &""
	return runtime.get_slot_item_id(slot_index)


static func get_slot_count(slot_index: int) -> int:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return 0
	return runtime.get_slot_count(slot_index)


static func get_slot_cooldown_remaining(slot_index: int) -> float:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return 0.0
	return runtime.get_slot_cooldown_remaining(slot_index)


static func get_slot_cooldown_max_for_slot(slot_index: int) -> float:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return 0.0
	return runtime.get_slot_cooldown_max_for_slot(slot_index)


static func get_hotbar_size() -> int:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return 0
	return runtime.HOTBAR_SIZE


static func get_total_slots() -> int:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return 0
	return runtime.TOTAL_SLOTS


static func get_debug_dump() -> String:
	var runtime: Node = _get_runtime()
	if runtime == null:
		return ""
	return runtime.get_debug_dump()
