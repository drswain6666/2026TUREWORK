## 玩家攻击状态
##
## 进入时触发一次普攻技能，随后等待技能施放与动作结束，
## 再切回 chase 继续追击/寻找下次攻击窗口。
class_name CharacterAttackState
extends State

## 组件与当前触发技能缓存
var _ability_controller: AbilityController
var _current_ability: Ability = null

## 进入攻击态：准备组件并立即执行一次攻击尝试。
func enter() -> void:
	if entity:
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	
	_perform_attack()

## 攻击态更新：
## - 移动指令可在允许窗口中断后摇
## - 技能和动作结束后回到追击态
func physics_update(_delta: float) -> void:
	# 允许移动指令中断攻击
	var command_type: int = _combat_command_type()
	if command_type == CombatCommand.Type.MOVE_TO_POSITION:
		if _ability_controller and not _ability_controller.try_interrupt_recovery_for_move():
			return
		fsm.change_state("move")
		return
	
	# 等待技能真正结束（检查 is_casting 状态和动画状态）
	if _current_ability:
		# 技能已结束（不再施放中）且动画已结束，可以切换到追击状态
		if not _current_ability.is_casting and not entity.is_acting:
			fsm.change_state("chase")
	else:
		# 如果没有能力引用，检查动画状态
		if not entity.is_acting:
			fsm.change_state("chase")

## 执行普攻触发前的目标有效性校验。
func _perform_attack() -> void:
	if not _ability_controller:
		fsm.change_state("idle")
		return
		
	var target: Node2D = _target_entity_from_combat_state()
	if not is_instance_valid(target):
		fsm.change_state("idle")
		return
	if "is_dead" in target and target.is_dead:
		fsm.change_state("idle")
		return

	# MOBA 框架：触发核心普攻 (Basic Attack)
	if _ability_controller.basic_attack:
		# print("[State] CharacterAttackState: Triggering Basic Attack")
		# 注意：朝向逻辑现在由技能内部的目标搜索组件（如 AbilityTargetNearest）自动处理
		_current_ability = _ability_controller.basic_attack
		CombatInputGateway.submit_intent(
			CombatIntent.cast_ability_by_instance(
				entity.get_instance_id(),
				_current_ability.get_instance_id(),
				CombatIntent.Source.SYSTEM,
				target.get_instance_id()
			)
		)
	else:
		fsm.change_state("idle")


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
