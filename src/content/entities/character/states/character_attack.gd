class_name CharacterAttackState
extends State

const VisionQueryScript = preload("res://src/content/scenes/play_scene/vision/vision_query.gd")

var _ability_controller: AbilityController
var _current_ability: Ability = null


func enter() -> void:
	if entity:
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	_perform_attack()


func physics_update(_delta: float) -> void:
	var command_type: int = _combat_command_type()
	if command_type == CombatCommand.Type.MOVE_TO_POSITION:
		if _ability_controller and not _ability_controller.try_interrupt_recovery_for_move():
			return
		fsm.change_state("move")
		return

	if _current_ability:
		if not _current_ability.is_casting and not entity.is_acting:
			fsm.change_state("chase")
	else:
		if not entity.is_acting:
			fsm.change_state("chase")


func _perform_attack() -> void:
	if _ability_controller == null:
		fsm.change_state("idle")
		return
	var target: Node2D = _target_entity_from_combat_state()
	if not is_instance_valid(target):
		fsm.change_state("idle")
		return
	if target.is_in_group("enemy") and not VisionQueryScript.is_entity_visible_for_player(self, target):
		CombatInputGateway.submit_intent(CombatIntent.stop(entity.get_instance_id(), CombatIntent.Source.SYSTEM))
		fsm.change_state("idle")
		return
	if "is_dead" in target and target.is_dead:
		fsm.change_state("idle")
		return

	if _ability_controller.basic_attack == null:
		fsm.change_state("idle")
		return

	_current_ability = _ability_controller.basic_attack
	CombatInputGateway.submit_intent(
		CombatIntent.cast_ability_by_instance(
			entity.get_instance_id(),
			_current_ability.get_instance_id(),
			CombatIntent.Source.SYSTEM,
			target.get_instance_id()
		)
	)


func _combat_command_type() -> int:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return CombatCommand.Type.NONE
	var st: CombatActorState = entity.get_combat_actor_state() as CombatActorState
	if st == null:
		return CombatCommand.Type.NONE
	return st.current_command


func _target_entity_from_combat_state() -> Node2D:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return null
	var st: CombatActorState = entity.get_combat_actor_state() as CombatActorState
	if st == null or st.target_id == 0:
		return null
	return CombatEntityRegistry.get_entity(st.target_id) as Node2D
