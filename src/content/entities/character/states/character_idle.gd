## 玩家待机状态
##
## 主要职责：
## - 清理移动残留，保持静止待机
## - 消费玩家指令并切换到 move/chase
## - 无指令时执行自动普攻起手判定
class_name CharacterIdleState
extends State

## 组件缓存（enter 时获取，tick 中做防御性重取）
var _sensor: SensorComponent
var _ability_controller: AbilityController

## 进入待机：播放待机动画并强制清零速度状态。
func enter() -> void:
	if entity:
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
	var command_type: int = _combat_command_type()
	if command_type != CombatCommand.Type.NONE:
		match command_type:
			CombatCommand.Type.MOVE_TO_POSITION, CombatCommand.Type.ATTACK_MOVE_TO_POSITION:
				fsm.change_state("move")
				return
			CombatCommand.Type.CHASE_TARGET:
				fsm.change_state("chase")
				return
	
	# 2. 自动攻击逻辑 (Auto Attack) - 仅在没有指令时触发
	if _sensor and command_type == CombatCommand.Type.NONE:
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
					CombatInputGateway.submit_intent(
						CombatIntent.attack_target(
							entity.get_instance_id(),
							target.get_instance_id(),
							CombatIntent.Source.SYSTEM
						)
					)
					if ac.is_basic_attack_ready():
						# 可以直接攻击，切换到攻击状态
						fsm.change_state("attack")
					else:
						# 攻击冷却中，切换到追击状态等待
						fsm.change_state("chase")


func _combat_command_type() -> int:
	if entity == null or not entity.has_method("get_combat_actor_state"):
		return CombatCommand.Type.NONE
	var st: CombatActorState = entity.get_combat_actor_state() as CombatActorState
	if st == null:
		return CombatCommand.Type.NONE
	return st.current_command
