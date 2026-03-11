## 角色移动状态 (Character Move State)
##
## 角色向目标位置移动的状态。
## [br]使用寻路组件导航到目标点，到达后切换到待机状态。
## [br][br]
## [b]状态转换：[/b]
## [br]• → idle: 到达目标或无命令
## [br]• → chase: 攻击移动模式下发现敌人
class_name CharacterMoveState
extends State

var command_receiver: CommandReceiverComponent
var pathfinding: PathfindingComponent
var sensor: SensorComponent
var mover: MoverComponent
var ability_controller: AbilityController

func enter() -> void:
	if entity:
		command_receiver = entity.get_component(CommandReceiverComponent)
		pathfinding = entity.get_component(PathfindingComponent)
		sensor = entity.get_component(SensorComponent)
		mover = entity.get_component(MoverComponent) as MoverComponent
		ability_controller = entity.get_component(AbilityController) as AbilityController
		
		entity.is_acting = false 
		entity.play_anim("run")

func physics_update(_delta: float) -> void:
	if ability_controller and not ability_controller.can_move_now():
		entity.velocity = Vector2.ZERO
		if mover:
			mover.stop()
		entity.play_anim("idle")
		return

	if not command_receiver or not command_receiver.has_command():
		fsm.change_state("idle")
		return
		
	var cmd = command_receiver.current_command
	
	if cmd.type != PlayerCommand.Type.MOVE_TO_POS and cmd.type != PlayerCommand.Type.ATTACK_MOVE_TO_POS:
		fsm.change_state("idle")
		return

	if cmd.type == PlayerCommand.Type.ATTACK_MOVE_TO_POS and sensor:
		var target = sensor.get_nearest_enemy()
		if is_instance_valid(target) and not ("is_dead" in target and target.is_dead):
			command_receiver.current_command = PlayerCommand.attack_target(target)
			fsm.change_state("chase")
			return

	var target_pos = cmd.target_position
	if pathfinding:
		pathfinding.set_target_position(target_pos)
		
		# 到达判定用 PhysicsCollision（更准确），但路径点和方向计算用根节点
		if pathfinding.is_navigation_finished() or entity.get_physics_position().distance_to(target_pos) < 15.0:
			command_receiver.clear_command()
			entity.velocity = Vector2.ZERO
			if mover:
				mover.stop()
			fsm.change_state("idle")
			return
			
		var next_pos = pathfinding.get_next_path_position()
		var direction = (next_pos - entity.global_position).normalized()
		
		if mover:
			mover.move_in_direction(direction)

func exit() -> void:
	if entity:
		entity.velocity = Vector2.ZERO
		if mover:
			mover.stop()
