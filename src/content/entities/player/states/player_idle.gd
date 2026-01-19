class_name PlayerIdleState
extends State

var command_receiver: CommandReceiverComponent
var sensor: SensorComponent

func enter() -> void:
	if not command_receiver:
		command_receiver = entity.get_node_or_null("CommandReceiverComponent")
	if not sensor:
		sensor = entity.get_node_or_null("SensorComponent")
		
	if entity:
		entity.play_anim("idle")
		# 强制清零所有速度相关状态
		entity.velocity = Vector2.ZERO
		if entity.mover_component:
			entity.mover_component.input_direction = Vector2.ZERO
			entity.mover_component.stop()

func physics_update(_delta: float) -> void:
	# 1. 检查是否有主动指令
	if command_receiver and command_receiver.has_command():
		var type = command_receiver.get_command_type()
		match type:
			PlayerCommand.Type.MOVE_TO_POS, PlayerCommand.Type.ATTACK_MOVE_TO_POS:
				fsm.change_state("move")
				return
			PlayerCommand.Type.ATTACK_TARGET:
				fsm.change_state("chase")
				return
	
	# 2. 自动攻击逻辑 (Auto Attack) - 仅在没有指令时触发
	if sensor and command_receiver and not command_receiver.has_command():
		var target = sensor.get_nearest_enemy()
		# 确保 target 不是自己
		if target and target != entity and not target.is_dead:
			# MOBA 框架：围绕普攻进行判断
			var ac = entity.get_node_or_null("AbilityController")
			if ac and ac.basic_attack:
				var attack_range = ac.get_basic_attack_range()
				var dist = entity.global_position.distance_to(target.global_position)
				
				# 只有在普攻范围内才自动进入追击/攻击状态
				if dist <= attack_range:
					print("[State] PlayerIdleState: Auto-targeting ", target.name)
					command_receiver.current_command = PlayerCommand.attack_target(target)
					fsm.change_state("chase")
