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

var _command_receiver: CommandReceiverComponent
var _pathfinding: PathfindingComponent
var _sensor: SensorComponent
var _mover: MoverComponent
var _ability_controller: AbilityController

func enter() -> void:
	if entity:
		_command_receiver = entity.get_component(CommandReceiverComponent)
		_pathfinding = entity.get_component(PathfindingComponent)
		_sensor = entity.get_component(SensorComponent)
		_mover = entity.get_component(MoverComponent) as MoverComponent
		_ability_controller = entity.get_component(AbilityController) as AbilityController
		
		entity.is_acting = false 
		entity.play_anim("run")

func physics_update(_delta: float) -> void:
	if _ability_controller and not _ability_controller.can_move_now():
		entity.velocity = Vector2.ZERO
		if _mover:
			_mover.stop()
		entity.play_anim("idle")
		return

	if not _command_receiver or not _command_receiver.has_command():
		fsm.change_state("idle")
		return
		
	var current_command: PlayerCommand = _command_receiver.current_command
	
	if current_command.type != PlayerCommand.Type.MOVE_TO_POS and current_command.type != PlayerCommand.Type.ATTACK_MOVE_TO_POS:
		fsm.change_state("idle")
		return

	if current_command.type == PlayerCommand.Type.ATTACK_MOVE_TO_POS and _sensor:
		var target: Node = _sensor.get_nearest_enemy()
		if is_instance_valid(target) and not ("is_dead" in target and target.is_dead):
			_command_receiver.current_command = PlayerCommand.attack_target(target)
			fsm.change_state("chase")
			return

	var target_pos: Vector2 = current_command.target_position
	if _pathfinding:
		_pathfinding.set_target_position(target_pos)
		
		# 到达判定与移动方向均以 PhysicsCollision 为锚点（与 NavigationAgent2D 挂载一致）
		if _pathfinding.is_navigation_finished() or entity.get_physics_position().distance_to(target_pos) < 15.0:
			_command_receiver.clear_command()
			entity.velocity = Vector2.ZERO
			if _mover:
				_mover.stop()
			fsm.change_state("idle")
			return
			
		var next_pos: Vector2 = _pathfinding.get_next_path_position()
		var direction: Vector2 = entity.get_physics_position().direction_to(next_pos)
		
		if _mover:
			_mover.move_in_direction(direction)

func exit() -> void:
	if entity:
		entity.velocity = Vector2.ZERO
		if _mover:
			_mover.stop()
