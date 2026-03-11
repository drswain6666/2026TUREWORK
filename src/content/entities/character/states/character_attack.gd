class_name CharacterAttackState
extends State

var command_receiver: CommandReceiverComponent
var ability_controller: AbilityController
var _current_ability: Ability = null

func enter() -> void:
	if entity:
		command_receiver = entity.get_component(CommandReceiverComponent)
		ability_controller = entity.get_component(AbilityController) as AbilityController
	
	_perform_attack()

func physics_update(_delta: float) -> void:
	# 允许移动指令中断攻击
	if command_receiver and command_receiver.has_command():
		var cmd = command_receiver.current_command
		if cmd.type == PlayerCommand.Type.MOVE_TO_POS:
			if ability_controller and not ability_controller.try_interrupt_recovery_for_move():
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

func _perform_attack() -> void:
	if not command_receiver or not ability_controller:
		fsm.change_state("idle")
		return
		
	var target := command_receiver.get_target_entity()
	if not is_instance_valid(target):
		fsm.change_state("idle")
		return
	if "is_dead" in target and target.is_dead:
		fsm.change_state("idle")
		return

	# MOBA 框架：触发核心普攻 (Basic Attack)
	if ability_controller.basic_attack:
		# print("[State] CharacterAttackState: Triggering Basic Attack")
		# 注意：朝向逻辑现在由技能内部的目标搜索组件（如 AbilityTargetNearest）自动处理
		_current_ability = ability_controller.basic_attack
		ability_controller.trigger_ability(_current_ability)
	else:
		fsm.change_state("idle")
