class_name EnemyChaseState
extends State

var _last_path_update_time: float = 0.0
const PATH_UPDATE_INTERVAL: float = 0.2

func enter() -> void:
	if entity:
		entity.play_anim("run")
	
	# 怪物不使用避障系统，直接追击
	# var enemy = entity as Enemy  # 不再需要类型转换
	
	_last_path_update_time = randf_range(0, PATH_UPDATE_INTERVAL) # 随机化初始时间，防止大量怪合同帧寻路

func physics_update(delta: float) -> void:
	if not entity or entity.is_dead or not entity.get_component(AbilityController):
		fsm.change_state("idle")
		return

	# 获取当前技能的目标
	var target = entity.get_component(AbilityController).get_basic_attack_target()
	if not target:
		fsm.change_state("idle")
		return

	# 1. 距离检查：使用技能组件定义的范围
	var dist_sq = entity.get_physics_position().distance_squared_to(target.get_physics_position())
	var attack_range = entity.get_component(AbilityController).get_basic_attack_range()
	var tracking_range = entity.get_component(AbilityController).get_basic_attack_tracking_range()
	
	# 如果目标超出了追踪范围，放弃追击，回到待机
	if dist_sq > tracking_range * tracking_range:
		fsm.change_state("idle")
		return
		
	if dist_sq <= attack_range * attack_range:
		fsm.change_state("attack")
		return

	# 2. 寻路/移动逻辑：追击该目标
	if entity.get_component(PathfindingComponent):
		_last_path_update_time += delta
		if _last_path_update_time >= PATH_UPDATE_INTERVAL:
			# 设置目标位置用 PhysicsCollision（更准确），但路径点和方向计算用根节点
			entity.get_component(PathfindingComponent).set_target_position(target.get_physics_position())
			_last_path_update_time = 0.0
		
		var next_pos = entity.get_component(PathfindingComponent).get_next_path_position()
		# NavigationAgent2D 路径点基于根节点，方向计算也用根节点
		var direction = (next_pos - entity.global_position).normalized()
		if entity.get_component(MoverComponent):
			entity.get_component(MoverComponent).move_in_direction(direction)
	else:
		# 无寻路时直接追击：用根节点位置计算方向（保持一致性）
		var direction = (target.global_position - entity.global_position).normalized()
		if entity.get_component(MoverComponent):
			entity.get_component(MoverComponent).move_in_direction(direction)
