class_name PlayerMoveState
extends State

var command_receiver: CommandReceiverComponent
var pathfinding: PathfindingComponent
var sensor: SensorComponent

func enter() -> void:
	if not command_receiver: command_receiver = entity.get_node_or_null("CommandReceiverComponent")
	if not pathfinding: pathfinding = entity.get_node_or_null("PathfindingComponent")
	if not sensor: sensor = entity.get_node_or_null("SensorComponent")
	
	if entity:
		entity.is_acting = false 
		entity.play_anim("run")

func physics_update(_delta: float) -> void:
	if not command_receiver or not command_receiver.has_command():
		fsm.change_state("idle")
		return
		
	var cmd = command_receiver.current_command
	
	if cmd.type != PlayerCommand.Type.MOVE_TO_POS and cmd.type != PlayerCommand.Type.ATTACK_MOVE_TO_POS:
		fsm.change_state("idle")
		return

	if cmd.type == PlayerCommand.Type.ATTACK_MOVE_TO_POS and sensor:
		var target = sensor.get_nearest_enemy()
		if target:
			command_receiver.current_command = PlayerCommand.attack_target(target)
			fsm.change_state("chase")
			return

	var target_pos = cmd.target_position
	if pathfinding:
		pathfinding.set_target_position(target_pos)
		
		if pathfinding.is_navigation_finished() or entity.global_position.distance_to(target_pos) < 15.0:
			command_receiver.clear_command()
			if entity:
				entity.velocity = Vector2.ZERO
				if entity.mover_component:
					entity.mover_component.stop()
			fsm.change_state("idle")
			return
			
		var next_pos = pathfinding.get_next_path_position()
		var direction = (next_pos - entity.global_position).normalized()
		
		if entity.mover_component:
			entity.mover_component.move_in_direction(direction)

func exit() -> void:
	if entity:
		entity.velocity = Vector2.ZERO
		if entity.mover_component:
			entity.mover_component.stop()
			entity.mover_component.stop()
