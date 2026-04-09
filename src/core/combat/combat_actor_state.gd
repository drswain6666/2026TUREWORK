class_name CombatActorState
extends RefCounted

enum ControlState {
	IDLE,
	MOVE,
	CHASE,
	ATTACK_COMMIT,
	CAST_LOCKED,
	RECOVERY,
	CONTROLLED,
	DISABLED,
}

var actor_id: int = 0
var control_state: ControlState = ControlState.IDLE
var control_owner: StringName = &"system"
var current_command: int = 0
var target_id: int = 0
var target_position: Vector2 = Vector2.ZERO
var locked_ability_instance_id: int = 0
var can_interrupt: bool = true
var can_move: bool = true
