## 玩家待机状态
##
## 主要职责：
## - 清理移动残留，保持静止待机
## - 消费玩家指令并切换到 move/chase
## - 无指令时执行自动普攻起手判定
class_name CharacterIdleState
extends State

## 组件缓存（enter 时获取，tick 中做防御性重取）
var _command_receiver: CommandReceiverComponent
var _sensor: SensorComponent
var _ability_controller: AbilityController

## 进入待机：播放待机动画并强制清零速度状态。
func enter() -> void:
	if entity:
		_command_receiver = entity.get_component(CommandReceiverComponent)
		_sensor = entity.get_component(SensorComponent)
		_ability_controller = entity.get_component(AbilityController) as AbilityController
		
		entity.play_anim("idle")
		# 强制清零所有速度相关状态
		entity.velocity = Vector2.ZERO
		if entity.get_component(MoverComponent):
			entity.get_component(MoverComponent).input_direction = Vector2.ZERO
			entity.get_component(MoverComponent).stop()

## 待机帧逻辑：指令优先，其次自动攻击判定。
func physics_update(_delta: float) -> void:
	# 防御性检查：确保组件已初始化
	if not _command_receiver:
		if entity:
			_command_receiver = entity.get_component(CommandReceiverComponent)
		else:
			_command_receiver = null
	if not _command_receiver:
		return
	if _ability_controller == null and entity:
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller and not _ability_controller.can_move_now():
		return
	# 关键修复：SensorComponent 可能在状态 enter 后才通过 deferred 加入树，
	# 需要在 idle tick 中重取一次，避免一直持有 null。
	if _sensor == null and entity:
		_sensor = entity.get_component(SensorComponent)
	
	# 防御性检查：确保状态机已初始化
	if not fsm or not fsm.states.has("move"):
		return

	# 1. 检查是否有主动指令
	if _command_receiver.has_command():
		var command_type: int = _command_receiver.get_command_type()
		match command_type:
			PlayerCommand.Type.MOVE_TO_POS, PlayerCommand.Type.ATTACK_MOVE_TO_POS:
				fsm.change_state("move")
				return
			PlayerCommand.Type.ATTACK_TARGET:
				fsm.change_state("chase")
				return
	
	# 2. 自动攻击逻辑 (Auto Attack) - 仅在没有指令时触发
	if _sensor and _command_receiver and not _command_receiver.has_command():
		var target: Node = _sensor.get_nearest_enemy()
		# 确保 target 不是自己
		if is_instance_valid(target) and target != entity and not ("is_dead" in target and target.is_dead):
			# MOBA 框架：围绕普攻进行判断
			var ac: AbilityController = _ability_controller
			if ac and ac.basic_attack:
				var attack_range: float = ac.get_basic_attack_range()
				var target_pos: Vector2 = target.global_position
				if target.has_method("get_physics_position"):
					target_pos = target.get_physics_position()
				var dist: float = entity.get_physics_position().distance_to(target_pos)
				
				# 如果敌人在攻击范围内，自动开始攻击
				if dist <= attack_range:
					_command_receiver.current_command = PlayerCommand.attack_target(target)
					if ac.is_basic_attack_ready():
						# 可以直接攻击，切换到攻击状态
						fsm.change_state("attack")
					else:
						# 攻击冷却中，切换到追击状态等待
						fsm.change_state("chase")
