class_name CombatIntent
extends RefCounted

enum Kind {
	NONE,
	MOVE_TO_POSITION,
	ATTACK_MOVE_TO_POSITION,
	ATTACK_TARGET,
	CAST_ABILITY_SLOT,
	CAST_ABILITY_ID,
	CAST_ABILITY_INSTANCE,
	STOP,
	AI_SELECT_SKILL,
}

enum Source {
	UNKNOWN,
	PLAYER_INPUT,
	UI,
	AI,
	SYSTEM,
}

var actor_id: int = 0
var kind: Kind = Kind.NONE
var source: Source = Source.UNKNOWN
var target_position: Vector2 = Vector2.ZERO
var target_id: int = 0
var ability_slot: int = -1
var ability_id: StringName = &""
var ability_instance_id: int = 0
var payload: Dictionary = {}


static func move_to_position(actor_instance_id: int, pos: Vector2, intent_source: Source = Source.PLAYER_INPUT) -> CombatIntent:
	var intent := CombatIntent.new()
	intent.actor_id = actor_instance_id
	intent.kind = Kind.MOVE_TO_POSITION
	intent.source = intent_source
	intent.target_position = pos
	return intent


static func attack_move_to_position(actor_instance_id: int, pos: Vector2, intent_source: Source = Source.PLAYER_INPUT) -> CombatIntent:
	var intent := CombatIntent.new()
	intent.actor_id = actor_instance_id
	intent.kind = Kind.ATTACK_MOVE_TO_POSITION
	intent.source = intent_source
	intent.target_position = pos
	return intent


static func attack_target(actor_instance_id: int, target_instance_id: int, intent_source: Source = Source.PLAYER_INPUT) -> CombatIntent:
	var intent := CombatIntent.new()
	intent.actor_id = actor_instance_id
	intent.kind = Kind.ATTACK_TARGET
	intent.source = intent_source
	intent.target_id = target_instance_id
	return intent


static func cast_ability_by_slot(actor_instance_id: int, slot: int, intent_source: Source = Source.UI, target_instance_id: int = 0) -> CombatIntent:
	var intent := CombatIntent.new()
	intent.actor_id = actor_instance_id
	intent.kind = Kind.CAST_ABILITY_SLOT
	intent.source = intent_source
	intent.ability_slot = slot
	intent.target_id = target_instance_id
	return intent


static func cast_ability_by_id(actor_instance_id: int, id: StringName, intent_source: Source = Source.UI, target_instance_id: int = 0) -> CombatIntent:
	var intent := CombatIntent.new()
	intent.actor_id = actor_instance_id
	intent.kind = Kind.CAST_ABILITY_ID
	intent.source = intent_source
	intent.ability_id = id
	intent.target_id = target_instance_id
	return intent


static func cast_ability_by_instance(actor_instance_id: int, ability_instance: int, intent_source: Source = Source.UI, target_instance_id: int = 0) -> CombatIntent:
	var intent := CombatIntent.new()
	intent.actor_id = actor_instance_id
	intent.kind = Kind.CAST_ABILITY_INSTANCE
	intent.source = intent_source
	intent.ability_instance_id = ability_instance
	intent.target_id = target_instance_id
	return intent


static func stop(actor_instance_id: int, intent_source: Source = Source.PLAYER_INPUT) -> CombatIntent:
	var intent := CombatIntent.new()
	intent.actor_id = actor_instance_id
	intent.kind = Kind.STOP
	intent.source = intent_source
	return intent
