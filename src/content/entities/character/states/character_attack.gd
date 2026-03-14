## 玩家攻击状态
##
## 进入时触发一次普攻技能，随后等待技能施放与动作结束，
## 再切回 chase 继续追击/寻找下次攻击窗口。
class_name CharacterAttackState
extends State

## 组件与当前触发技能缓存
var _command_receiver: CommandReceiverComponent
var _ability_controller: AbilityController
var _current_ability: Ability = null

## 进入攻击态：准备组件并立即执行一次攻击尝试。
func enter() -> void:
	if entity:
		_command_receiver = entity.get_component(CommandReceiverComponent)
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	
	_perform_attack()

## 攻击态更新：
## - 移动指令可在允许窗口中断后摇
## - 技能和动作结束后回到追击态
func physics_update(_delta: float) -> void:
	# 允许移动指令中断攻击
	if _command_receiver and _command_receiver.has_command():
		var current_command: PlayerCommand = _command_receiver.current_command
		if current_command.type == PlayerCommand.Type.MOVE_TO_POS:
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
	if not _command_receiver or not _ability_controller:
		fsm.change_state("idle")
		return
		
	var target := _command_receiver.get_target_entity()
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
		_ability_controller.trigger_ability(_current_ability)
	else:
		fsm.change_state("idle")
