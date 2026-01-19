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
		# MOBA 核心逻辑：右键移动强制打断普攻后摇
		entity.is_acting = false 
		entity.play_anim("run")

func physics_update(_delta: float) -> void:
	if not command_receiver or not command_receiver.has_command():
		fsm.change_state("idle")
		return
		
	var cmd = command_receiver.current_command
	
	# 如果切换到了非移动指令（例如点击了敌人），如果是右键点击导致的转变，InputController 已经改了 cmd
	if cmd.type != PlayerCommand.Type.MOVE_TO_POS and cmd.type != PlayerCommand.Type.ATTACK_MOVE_TO_POS:
		fsm.change_state("idle") # 让挂载逻辑重新分配状态
		return

	# 1. 如果是攻击移动，检查途中是否有敌人
	if cmd.type == PlayerCommand.Type.ATTACK_MOVE_TO_POS and sensor:
		var target = sensor.get_nearest_enemy()
		if target:
			command_receiver.current_command = PlayerCommand.attack_target(target)
			fsm.change_state("chase")
			return

	# 2. 寻路移动逻辑
	var target_pos = cmd.target_position
	if pathfinding:
		pathfinding.set_target_position(target_pos)
		
		if pathfinding.is_navigation_finished() or entity.global_position.distance_to(target_pos) < 15.0:
			# print("[State] PlayerMoveState: reached destination")
			command_receiver.clear_command()
			fsm.change_state("idle")
			return
			
		var next_pos = pathfinding.get_next_path_position()
		var direction = (next_pos - entity.global_position).normalized()
		
		# print("[State] PlayerMoving toward: ", target_pos, " next: ", next_pos)
			
		if entity.mover_component:
			entity.mover_component.move_in_direction(direction)
	
func exit() -> void:
	pass
