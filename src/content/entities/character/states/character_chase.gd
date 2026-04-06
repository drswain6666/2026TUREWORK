## 角色追击状态 (Character Chase State)
##
## 角色追击目标敌人的状态。
## [br]使用寻路组件追踪目标，到达攻击范围后切换到攻击状态。
## [br][br]
## [b]状态转换：[/b]
## [br]• → idle: 无命令或目标无效
## [br]• → move: 命令变为移动
## [br]• → attack: 进入攻击范围
class_name CharacterChaseState
extends State

var _command_receiver: CommandReceiverComponent
var _pathfinding: PathfindingComponent
var _ability_controller: AbilityController
var _mover: MoverComponent

func enter() -> void:
	if entity:
		_command_receiver = entity.get_component(CommandReceiverComponent)
		_pathfinding = entity.get_component(PathfindingComponent)
		_ability_controller = entity.get_component(AbilityController) as AbilityController
		_mover = entity.get_component(MoverComponent) as MoverComponent
		
		entity.play_anim("run")

func physics_update(_delta: float) -> void:
	if _ability_controller and not _ability_controller.can_move_now():
		if _mover:
			_mover.stop()
		entity.play_anim("idle")
		return

	if not _command_receiver or not _command_receiver.has_command():
		fsm.change_state("idle")
		return
		
	var current_command: PlayerCommand = _command_receiver.current_command
	if current_command.type == PlayerCommand.Type.MOVE_TO_POS:
		fsm.change_state("move")
		return
		
	var target := _command_receiver.get_target_entity()
	if not is_instance_valid(target) or target == entity:
		_command_receiver.clear_command()
		fsm.change_state("idle")
		return
	if "is_dead" in target and target.is_dead:
		_command_receiver.clear_command()
		fsm.change_state("idle")
		return
	
	var attack_range := 100.0

	if _ability_controller:
		attack_range = _ability_controller.get_basic_attack_range()
	
	var dist: float = entity.get_physics_position().distance_to(target.get_physics_position())
	if dist <= attack_range:
		var can_attack: bool = _ability_controller.is_basic_attack_ready()

		if can_attack:
			fsm.change_state("attack")
			return
		else:
			AbilityCooldownRuntime.try_emit_basic_attack_ammo_gate_feedback(_ability_controller)
			entity.play_anim("idle")
			if _mover:
				_mover.stop()
			return
		
	if _pathfinding:
		entity.play_anim("run")
		_pathfinding.set_target_position(target.get_physics_position())
		var next_pos: Vector2 = _pathfinding.get_next_path_position()
		var direction: Vector2 = entity.get_physics_position().direction_to(next_pos)
		
		if _mover:
			_mover.move_in_direction(direction)

func exit() -> void:
	if entity:
		entity.velocity = Vector2.ZERO
		if _mover:
			_mover.stop()
