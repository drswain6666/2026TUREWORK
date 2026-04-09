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

var _pathfinding: PathfindingComponent
var _sensor: SensorComponent
var _mover: MoverComponent
var _ability_controller: AbilityController

func enter() -> void:
	if entity:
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

	var command_type: int = _combat_command_type()
	if command_type == CombatCommand.Type.NONE:
		fsm.change_state("idle")
		return
	
	if (
		command_type != CombatCommand.Type.MOVE_TO_POSITION
		and command_type != CombatCommand.Type.ATTACK_MOVE_TO_POSITION
	):
		fsm.change_state("idle")
		return

	if command_type == CombatCommand.Type.ATTACK_MOVE_TO_POSITION and _sensor:
		var target: Node = _sensor.get_nearest_enemy()
		if is_instance_valid(target) and not ("is_dead" in target and target.is_dead):
			CombatInputGateway.submit_intent(
				CombatIntent.attack_target(
					entity.get_instance_id(),
					target.get_instance_id(),
					CombatIntent.Source.SYSTEM
				)
			)
			fsm.change_state("chase")
			return

	var target_pos: Vector2 = _target_position_from_combat_state()
	if _pathfinding:
		_pathfinding.set_target_position(target_pos)
		
		# 到达判定与移动方向均以 PhysicsCollision 为锚点（与 NavigationAgent2D 挂载一致）
		if _pathfinding.is_navigation_finished() or entity.get_physics_position().distance_to(target_pos) < 15.0:
			CombatInputGateway.submit_intent(
				CombatIntent.stop(entity.get_instance_id(), CombatIntent.Source.SYSTEM)
			)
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


func _combat_command_type() -> int:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return CombatCommand.Type.NONE
	var st: CombatActorState = entity.get_combat_actor_state() as CombatActorState
	if st == null:
		return CombatCommand.Type.NONE
	return st.current_command


func _target_position_from_combat_state() -> Vector2:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return Vector2.ZERO
	var st: CombatActorState = entity.get_combat_actor_state() as CombatActorState
	if st == null:
		return Vector2.ZERO
	return st.target_position
