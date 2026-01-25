class_name PlayerAttackState
extends State

var command_receiver: CommandReceiverComponent
var ability_controller: AbilityController
var attack_timer: float = 0.0

func enter() -> void:
	if entity:
		command_receiver = entity.get_component(CommandReceiverComponent)
		ability_controller = entity.get_component(AbilityController) as AbilityController
	
	attack_timer = 0.5 # 设定一个基础后摇时间
	_perform_attack()

func physics_update(delta: float) -> void:
	# 允许移动指令中断攻击后摇
	if command_receiver and command_receiver.has_command():
		var cmd = command_receiver.current_command
		if cmd.type == PlayerCommand.Type.MOVE_TO_POS:
			fsm.change_state("move")
			return
	
	attack_timer -= delta
	if attack_timer <= 0:
		fsm.change_state("chase")

func _perform_attack() -> void:
	if not command_receiver or not ability_controller:
		fsm.change_state("idle")
		return
		
	var target = command_receiver.get_target_entity() as Node
	if not target or target.is_dead:
		fsm.change_state("idle")
		return

	# MOBA 框架：触发核心普攻 (Basic Attack)
	if ability_controller.basic_attack:
		# print("[State] PlayerAttackState: Triggering Basic Attack")
		# 注意：朝向逻辑现在由技能内部的目标搜索组件（如 AbilityTargetNearest）自动处理
		ability_controller.trigger_ability(ability_controller.basic_attack)
	else:
		fsm.change_state("idle")
