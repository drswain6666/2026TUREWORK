## 寻路组件 (Pathfinding Component)
##
## 封装 [NavigationAgent2D]，提供目标设置、路径点追踪以及自动避障逻辑。
## [br]挂载在需要寻路功能的实体上。
class_name PathfindingComponent
extends Node2D

## 内部导航代理
var agent: NavigationAgent2D

func _ready() -> void:
	# 创建 NavigationAgent2D 用于寻路（避障由NavigationObstacle2D处理）
	agent = NavigationAgent2D.new()
	agent.path_desired_distance = 5.0
	agent.target_desired_distance = 10.0
	# agent.debug_enabled = true
	add_child(agent)

func set_target_position(target_pos: Vector2) -> void:
	agent.target_position = target_pos

## 检查是否已到达目标点
func is_navigation_finished() -> bool:
	if not agent: return true
	return agent.is_navigation_finished()

## 检查目标是否可达
func is_target_reachable() -> bool:
	if not agent: return false
	return agent.is_target_reachable()

func get_next_path_position() -> Vector2:
	# NavigationAgent2D 基于 Entity 根节点工作，路径点也是相对于根节点的
	# 所以这里用 global_position（PathfindingComponent 的位置，通常是 Entity 根节点位置）
	# 如果目标就在附近，直接走过去，不需要经过复杂的路径规划，这有助于解决在小范围 NavMesh 上的卡顿
	var dist_to_target = global_position.distance_to(agent.target_position)
	if dist_to_target < 20.0:
		return agent.target_position
	
	# 确保在第一帧不会报错，或者如果路径未就绪直接返回当前位置
	if not agent.is_target_reachable():
		# 后退一步逻辑：如果目标不可达但距离很近，尝试直供
		if dist_to_target < 100.0:
			return agent.target_position
		return global_position
		
	return agent.get_next_path_position()
