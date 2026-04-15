class_name CharacterIdleState
extends State

const VisionQueryScript = preload("res://src/content/scenes/play_scene/vision/vision_query.gd")

var _sensor: SensorComponent
var _ability_controller: AbilityController


func enter() -> void:
	if entity:
		_sensor = entity.get_component(SensorComponent)
		_ability_controller = entity.get_component(AbilityController) as AbilityController
		entity.play_anim("idle")
		entity.velocity = Vector2.ZERO
		var mover: MoverComponent = entity.get_component(MoverComponent) as MoverComponent
		if mover:
			mover.input_direction = Vector2.ZERO
			mover.stop()


func physics_update(_delta: float) -> void:
	if _ability_controller == null and entity:
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller and not _ability_controller.can_move_now():
		return
	if _sensor == null and entity:
		_sensor = entity.get_component(SensorComponent)
	if not fsm or not fsm.states.has("move"):
		return

	var command_type: int = _combat_command_type()
	if command_type != CombatCommand.Type.NONE:
		match command_type:
			CombatCommand.Type.MOVE_TO_POSITION, CombatCommand.Type.ATTACK_MOVE_TO_POSITION:
				fsm.change_state("move")
				return
			CombatCommand.Type.CHASE_TARGET:
				fsm.change_state("chase")
				return

	if _sensor and command_type == CombatCommand.Type.NONE:
		var target: Node = _sensor.get_nearest_enemy()
		if not is_instance_valid(target) or target == entity:
			return
		if "is_dead" in target and target.is_dead:
			return
		if not VisionQueryScript.is_entity_visible_for_player(self, target):
			return

		var ac: AbilityController = _ability_controller
		if ac == null or ac.basic_attack == null:
			return
		var target_pos: Vector2 = target.global_position
		if target.has_method("get_physics_position"):
			target_pos = target.get_physics_position()
		var attack_range: float = ac.get_basic_attack_range()
		var dist: float = entity.get_physics_position().distance_to(target_pos)
		if dist > attack_range:
			return

		CombatInputGateway.submit_intent(
			CombatIntent.attack_target(entity.get_instance_id(), target.get_instance_id(), CombatIntent.Source.SYSTEM)
		)
		if ac.is_basic_attack_ready():
			fsm.change_state("attack")
		else:
			fsm.change_state("chase")


func _combat_command_type() -> int:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return CombatCommand.Type.NONE
	var st: CombatActorState = entity.get_combat_actor_state() as CombatActorState
	if st == null:
		return CombatCommand.Type.NONE
	return st.current_command
