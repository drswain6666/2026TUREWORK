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

var _pathfinding: PathfindingComponent
var _ability_controller: AbilityController
var _mover: MoverComponent

func enter() -> void:
	if entity:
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

	var command_type: int = _combat_command_type()
	if command_type == CombatCommand.Type.NONE:
		fsm.change_state("idle")
		return
	
	if command_type == CombatCommand.Type.MOVE_TO_POSITION:
		fsm.change_state("move")
		return
		
	var target: Node2D = _target_entity_from_combat_state()
	if not is_instance_valid(target) or target == entity:
		CombatInputGateway.submit_intent(
			CombatIntent.stop(entity.get_instance_id(), CombatIntent.Source.SYSTEM)
		)
		fsm.change_state("idle")
		return
	if "is_dead" in target and target.is_dead:
		CombatInputGateway.submit_intent(
			CombatIntent.stop(entity.get_instance_id(), CombatIntent.Source.SYSTEM)
		)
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
	var n: Node = CombatEntityRegistry.get_entity(st.target_id)
	return n as Node2D
