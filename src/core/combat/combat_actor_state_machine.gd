class_name CombatActorStateMachine
extends Node

signal control_state_changed(actor_id: int, new_state: int, old_state: int)

var _entity: Entity = null
var _state: CombatActorState = CombatActorState.new()


func bind_entity(entity: Entity) -> void:
	_entity = entity
	if _entity == null:
		return
	_state.actor_id = _entity.get_instance_id()
	_state.control_state = CombatActorState.ControlState.IDLE
	_state.control_owner = &"system"
	_state.current_command = CombatCommand.Type.NONE


func get_state() -> CombatActorState:
	return _state


func apply_command(intent: CombatIntent, command: CombatCommand) -> void:
	if command == null:
		return
	if _state.actor_id == 0:
		_state.actor_id = command.actor_id
	var old_state: CombatActorState.ControlState = _state.control_state
	if command.type == CombatCommand.Type.STOP or command.type == CombatCommand.Type.CLEAR_TARGET:
		_state.current_command = CombatCommand.Type.NONE
		_state.target_id = 0
		_state.target_position = Vector2.ZERO
		_state.locked_ability_instance_id = 0
	else:
		_state.current_command = command.type
		_state.target_id = command.target_id
		_state.target_position = command.target_position
		_state.locked_ability_instance_id = command.ability_instance_id
	_sync_blackboard_from_state()
	_state.control_owner = _owner_from_source(intent.source if intent != null else CombatIntent.Source.SYSTEM)
	_state.control_state = _map_command_to_control_state(_state.current_command)
	_sync_motion_capability()
	if old_state != _state.control_state:
		control_state_changed.emit(_state.actor_id, _state.control_state, old_state)


func sync_from_runtime() -> void:
	if _entity == null:
		return
	var ac: AbilityController = _entity.get_component(AbilityController) as AbilityController
	if ac == null:
		_state.can_move = true
		_state.can_interrupt = true
		if _state.current_command == CombatCommand.Type.CAST_ABILITY:
			_state.current_command = CombatCommand.Type.NONE
			_state.target_id = 0
			_state.target_position = Vector2.ZERO
			_state.locked_ability_instance_id = 0
			_sync_blackboard_from_state()
		return
	_state.can_move = ac.can_move_now()
	_state.can_interrupt = not ac.is_in_locked_cast_phase()
	if _state.current_command == CombatCommand.Type.CAST_ABILITY and not _is_command_casting(ac):
		_state.current_command = CombatCommand.Type.NONE
		_state.target_id = 0
		_state.target_position = Vector2.ZERO
		_state.locked_ability_instance_id = 0
		_sync_blackboard_from_state()
	if ac.is_in_locked_cast_phase():
		_set_control_state(CombatActorState.ControlState.CAST_LOCKED)
	elif not _state.can_move:
		_set_control_state(CombatActorState.ControlState.RECOVERY)
	elif _state.current_command == CombatCommand.Type.NONE:
		_set_control_state(CombatActorState.ControlState.IDLE)


func _set_control_state(next_state: CombatActorState.ControlState) -> void:
	if _state.control_state == next_state:
		return
	var old_state: CombatActorState.ControlState = _state.control_state
	_state.control_state = next_state
	control_state_changed.emit(_state.actor_id, _state.control_state, old_state)


func _sync_motion_capability() -> void:
	if _entity == null:
		_state.can_move = true
		_state.can_interrupt = true
		return
	var ac: AbilityController = _entity.get_component(AbilityController) as AbilityController
	if ac == null:
		_state.can_move = true
		_state.can_interrupt = true
		return
	_state.can_move = ac.can_move_now()
	_state.can_interrupt = not ac.is_in_locked_cast_phase()


func _is_command_casting(ac: AbilityController) -> bool:
	if ac == null:
		return false
	var active: Ability = ac._active_ability
	if active == null or not is_instance_valid(active):
		return false
	return active.is_casting


func _owner_from_source(source: int) -> StringName:
	match source:
		CombatIntent.Source.PLAYER_INPUT:
			return &"player_input"
		CombatIntent.Source.UI:
			return &"ui"
		CombatIntent.Source.AI:
			return &"ai"
		_:
			return &"system"


func _map_command_to_control_state(command_type: int) -> CombatActorState.ControlState:
	match command_type:
		CombatCommand.Type.MOVE_TO_POSITION, CombatCommand.Type.ATTACK_MOVE_TO_POSITION:
			return CombatActorState.ControlState.MOVE
		CombatCommand.Type.CHASE_TARGET:
			return CombatActorState.ControlState.CHASE
		CombatCommand.Type.CAST_ABILITY:
			return CombatActorState.ControlState.ATTACK_COMMIT
		CombatCommand.Type.STOP, CombatCommand.Type.CLEAR_TARGET, CombatCommand.Type.NONE:
			return CombatActorState.ControlState.IDLE
		_:
			return CombatActorState.ControlState.IDLE


func _sync_blackboard_from_state() -> void:
	if _entity == null or not _entity.has_method("get_combat_blackboard"):
		return
	var bb: CombatBlackboard = _entity.get_combat_blackboard() as CombatBlackboard
	if bb == null:
		return
	bb.set_current_target_id(_state.target_id, CombatBlackboard.Writer.STATE_MACHINE)
	bb.set_locked_ability_instance_id(_state.locked_ability_instance_id, CombatBlackboard.Writer.STATE_MACHINE)
