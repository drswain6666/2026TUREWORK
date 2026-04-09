class_name CombatBlackboard
extends RefCounted

var actor_id: int = 0
var current_target_id: int = 0
var selected_target_id: int = 0
var sensed_primary_target_id: int = 0
var locked_ability_instance_id: int = 0
var pending_approach_point: Vector2 = Vector2.ZERO
var last_reject_reason: int = 0
var blocked_until_msec: int = 0


func clear_runtime_fields() -> void:
	current_target_id = 0
	locked_ability_instance_id = 0
	pending_approach_point = Vector2.ZERO
	last_reject_reason = 0
