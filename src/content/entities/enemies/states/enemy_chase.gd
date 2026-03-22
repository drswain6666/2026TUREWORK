## 敌人追击状态
##
## 基于 AbilityController 的“普攻目标/范围”进行追击：
## - 超出追踪范围 -> 回 idle
## - 进入攻击范围 -> 切 attack
## - 其余情况持续寻路逼近
class_name EnemyChaseState
extends State

## 限频路径刷新，避免大量敌人同帧重算路径
var _last_path_update_time: float = 0.0
const PATH_UPDATE_INTERVAL: float = 0.2
## 常用组件缓存
var _ability_controller: AbilityController = null
var _pathfinding: PathfindingComponent = null
var _mover: MoverComponent = null

## 进入追击态：缓存组件并随机化首次寻路更新时间。
func enter() -> void:
	if entity:
		entity.play_anim("run")
		_ability_controller = entity.get_component(AbilityController) as AbilityController
		_pathfinding = entity.get_component(PathfindingComponent) as PathfindingComponent
		_mover = entity.get_component(MoverComponent) as MoverComponent

	_last_path_update_time = randf_range(0, PATH_UPDATE_INTERVAL) # 随机化初始时间，防止大量怪合同帧寻路

## 追击态主循环：目标校验 -> 范围判定 -> 移动求解。
func physics_update(delta: float) -> void:
	if not entity or entity.is_dead:
		fsm.change_state("idle")
		return

	if _ability_controller == null:
		_ability_controller = entity.get_component(AbilityController) as AbilityController
	if _ability_controller == null:
		fsm.change_state("idle")
		return

	# 获取当前技能的目标
	var target: Node2D = _ability_controller.get_basic_attack_target() as Node2D
	if target == null or not is_instance_valid(target):
		fsm.change_state("idle")
		return

	# 1. 距离检查：使用技能组件定义的范围
	var dist_sq = entity.get_physics_position().distance_squared_to(target.get_physics_position())
	var attack_range = _ability_controller.get_basic_attack_range()
	var tracking_range = _ability_controller.get_basic_attack_tracking_range()
	
	# 如果目标超出了追踪范围，放弃追击，回到待机
	if dist_sq > tracking_range * tracking_range:
		fsm.change_state("idle")
		return
		
	if dist_sq <= attack_range * attack_range:
		fsm.change_state("attack")
		return

	# 2. 寻路/移动逻辑：追击该目标
	if _pathfinding:
		_last_path_update_time += delta
		if _last_path_update_time >= PATH_UPDATE_INTERVAL:
			# 设置目标位置用 PhysicsCollision（更准确），但路径点和方向计算用根节点
			_pathfinding.set_target_position(target.get_physics_position())
			_last_path_update_time = 0.0
		
		var next_pos = _pathfinding.get_next_path_position()
		# NavigationAgent2D 路径点基于根节点，方向计算也用根节点
		var direction = (next_pos - entity.global_position).normalized()
		if _mover:
			_mover.move_in_direction(direction)
	else:
		# 无寻路时直接追击：用根节点位置计算方向（保持一致性）
		var direction = (target.global_position - entity.global_position).normalized()
		if _mover:
			_mover.move_in_direction(direction)
