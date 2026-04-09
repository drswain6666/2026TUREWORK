class_name CombatBlackboard
extends RefCounted

enum Writer {
	SYSTEM,
	INPUT,
	AI,
	ARBITER,
	STATE_MACHINE,
	EXECUTOR,
}

var actor_id: int = 0
var current_target_id: int = 0
var selected_target_id: int = 0
var sensed_primary_target_id: int = 0
var locked_ability_instance_id: int = 0
var pending_approach_point: Vector2 = Vector2.ZERO
var last_reject_reason: int = 0
var blocked_until_msec: int = 0


func set_current_target_id(value: int, writer: Writer) -> void:
	_require_writer("current_target_id", writer, [Writer.STATE_MACHINE, Writer.SYSTEM])
	current_target_id = max(value, 0)


func set_selected_target_id(value: int, writer: Writer) -> void:
	_require_writer("selected_target_id", writer, [Writer.INPUT, Writer.SYSTEM])
	selected_target_id = max(value, 0)


func set_sensed_primary_target_id(value: int, writer: Writer) -> void:
	_require_writer("sensed_primary_target_id", writer, [Writer.AI, Writer.SYSTEM])
	sensed_primary_target_id = max(value, 0)


func set_locked_ability_instance_id(value: int, writer: Writer) -> void:
	_require_writer("locked_ability_instance_id", writer, [Writer.AI, Writer.STATE_MACHINE, Writer.SYSTEM])
	locked_ability_instance_id = max(value, 0)


func set_pending_approach_point(value: Vector2, writer: Writer) -> void:
	_require_writer("pending_approach_point", writer, [Writer.EXECUTOR, Writer.SYSTEM])
	pending_approach_point = value


func consume_pending_approach_point(writer: Writer) -> Vector2:
	_require_writer("pending_approach_point", writer, [Writer.EXECUTOR, Writer.SYSTEM])
	var point: Vector2 = pending_approach_point
	pending_approach_point = Vector2.ZERO
	return point


func set_last_reject_reason(value: int, writer: Writer) -> void:
	_require_writer("last_reject_reason", writer, [Writer.ARBITER, Writer.SYSTEM])
	last_reject_reason = max(value, 0)


func set_blocked_until_msec(value: int, writer: Writer) -> void:
	_require_writer("blocked_until_msec", writer, [Writer.AI, Writer.STATE_MACHINE, Writer.SYSTEM])
	blocked_until_msec = max(value, 0)


func clear_blocked_until_msec(writer: Writer) -> void:
	set_blocked_until_msec(0, writer)


func clear_runtime_fields() -> void:
	current_target_id = 0
	locked_ability_instance_id = 0
	pending_approach_point = Vector2.ZERO
	last_reject_reason = 0
	blocked_until_msec = 0


func _require_writer(field_name: String, writer: Writer, allowed: Array[int]) -> void:
	if allowed.has(writer):
		return
	if OS.is_debug_build():
		push_warning("[CombatBlackboard] Unauthorized writer for %s: %s" % [field_name, Writer.keys()[int(writer)]])
