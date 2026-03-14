## 敌对实体 (Enemy Entity)
## 继承自 Entity，专门用于处理敌对目标的逻辑，如 AI 行为、自动寻路等。
class_name Enemy
extends Entity


var enemy_stats: EnemyStats:
	get: return stats as EnemyStats

## 目标玩家引用（默认追击 character 组首个节点）
var character: Node2D

## 限频更新寻路目标，避免每帧重算路径造成性能尖峰
var _last_path_update_time: float = 0.0
const PATH_UPDATE_INTERVAL: float = 0.2

## 初始化敌人基础状态并加入 enemy 分组。
func _ready() -> void:
	super._ready()
	
	character = get_tree().get_first_node_in_group("character") as Node2D
	add_to_group("enemy")

## 配置敌人碰撞层与传感器掩码。
func _setup_collision_identity() -> void:
	# 怪物身份：第 4 格
	collision_layer = CollisionConfig.layer(CollisionConfig.LAYER_ENEMY)
	
	# 怪物需要被墙(1)阻挡，且被其他怪物(4)阻挡防止堆叠
	# 同时也可以被角色(2)阻挡（可选，取决于是否允许穿过角色）
	collision_mask = CollisionConfig.mask([
		CollisionConfig.LAYER_WORLD,
		CollisionConfig.LAYER_ENEMY,
		CollisionConfig.LAYER_CHARACTER
	])
	
	# 怪物的传感器视力：看英雄(2)
	var sensor = get_component(SensorComponent)
	if sensor:
		sensor.collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER)

## 无 FSM 时的兜底 AI：追击玩家并在近距触发普攻。
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	
	if is_dead: return

	# 如果有状态机，逻辑由状态机接管
	var fsm_comp = get_component(FiniteStateMachine)
	if fsm_comp: return

	# --- Legacy Logic (如果没有挂载 FSM 节点则执行) ---
	# 动作锁定检查
	if is_acting:
		if get_component(MoverComponent):
			get_component(MoverComponent).stop()
		return

	if character != null:
		var direction = Vector2.ZERO
		
		# 获取目标的 PhysicsCollision 位置用于距离判定
		var target_pos: Vector2 = character.global_position
		if character is Entity:
			target_pos = character.get_physics_position()

		var pathfinding_comp = get_component(PathfindingComponent)
		if pathfinding_comp:
			_last_path_update_time += delta
			if _last_path_update_time >= PATH_UPDATE_INTERVAL:
				pathfinding_comp.set_target_position(target_pos)
				_last_path_update_time = 0.0

			var stop_dist = 20.0
			# 距离判定用 PhysicsCollision，方向计算用根节点（NavigationAgent2D 基于根节点）
			if get_physics_position().distance_squared_to(target_pos) > stop_dist * stop_dist:
				var next_path_pos = pathfinding_comp.get_next_path_position()
				direction = (next_path_pos - global_position).normalized()
				if get_component(MoverComponent): get_component(MoverComponent).move_in_direction(direction)
			else:
				if get_component(MoverComponent): get_component(MoverComponent).stop()
				facing_direction = (target_pos - get_physics_position()).normalized()
				var ac = get_component(AbilityController)
				if ac: ac.trigger_ability_by_idx(0)
		else:
			# 无寻路时：方向计算用根节点位置（移动基于根节点）
			direction = (target_pos - get_physics_position()).normalized()
			var stop_dist = 20.0
			if get_physics_position().distance_squared_to(target_pos) > stop_dist * stop_dist:
				if get_component(MoverComponent): get_component(MoverComponent).move_in_direction(direction)
			else:
				if get_component(MoverComponent): get_component(MoverComponent).stop()
				facing_direction = direction
				var ac = get_component(AbilityController)
				if ac: ac.trigger_ability_by_idx(0)
