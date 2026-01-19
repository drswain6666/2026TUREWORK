class_name PlayerAttackState
extends State

var command_receiver: CommandReceiverComponent
var ability_controller: AbilityController
var attack_timer: float = 0.0

func enter() -> void:
	if not command_receiver: command_receiver = entity.get_node_or_null("CommandReceiverComponent")
	if not ability_controller: ability_controller = entity.get_node_or_null("AbilityController")
	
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
		
	var target = command_receiver.get_target_entity() as Entity
	if not target or target.is_dead:
		fsm.change_state("idle")
		return

	# MOBA 框架：触发核心普攻 (Basic Attack)
	if ability_controller.basic_attack:
		# 逻辑朝向对准目标
		entity.facing_direction = (target.global_position - entity.global_position).normalized()
		# print("[State] PlayerAttackState: Triggering Basic Attack")
		ability_controller.trigger_ability(ability_controller.basic_attack)
	else:
		fsm.change_state("idle")
