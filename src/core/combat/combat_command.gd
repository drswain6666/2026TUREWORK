class_name CombatCommand
extends RefCounted

enum Type {
	NONE,
	MOVE_TO_POSITION,
	ATTACK_MOVE_TO_POSITION,
	CHASE_TARGET,
	CAST_ABILITY,
	STOP,
	CLEAR_TARGET,
}

var actor_id: int = 0
var type: Type = Type.NONE
var target_position: Vector2 = Vector2.ZERO
var target_id: int = 0
var ability_instance_id: int = 0
var ability_id: StringName = &""
var ability_slot: int = -1
var meta: Dictionary = {}
