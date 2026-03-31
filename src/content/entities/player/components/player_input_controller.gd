## 角色输入控制器 (Player Input Controller)
##
## 将用户的鼠标和键盘操作转化为 [PlayerCommand]，并发给 [CommandReceiverComponent]。
## [br]处理 MOBA 风格的输入逻辑：
## [br]• 右键点击：移动/攻击目标
## [br]• A + 左键：攻击移动
## [br][br]
## [b]按键说明：[/b]
## [br]• 右键点击地面 - 移动到该位置
## [br]• 右键点击敌人 - 攻击该目标
## [br]• A 键 - 切换攻击移动模式
## [br]• A + 左键点击 - 攻击移动到该位置
class_name PlayerInputController
extends Node

## 攻击修饰键（A 键范围指示等）开关变化时发出，供 RangeIndicator 等订阅，避免每帧轮询。
signal attack_modifier_changed(active: bool)

@export_group("Collision Config")

## 用于检测敌人的碰撞层 (Collision Mask)
## [br]默认：8 (Enemy) | 32 (Interactable)
@export_flags_2d_physics var target_mask: int = 8 | 32 

## 所属角色实体引用
@onready var character: Node = owner

## 命令接收器组件引用
var command_receiver: CommandReceiverComponent

## 点击反馈特效场景
var click_vfx_scene: PackedScene = preload("res://src/framework/vfx/click_feedback.tscn")

## 移动指令图标（普通移动时显示）
var move_icon: Texture2D = preload("res://assets/ui/cursor/PNG/16.png")

## 攻击移动指令图标（A + 点击时显示）
var attack_move_icon: Texture2D = preload("res://assets/ui/cursor/PNG/15.png")

## 攻击移动修饰键是否激活（按 A 键切换）
var is_attack_modifier_active: bool = false


func _ready() -> void:
	# 统一通过缓存获取，Lazy Getter 已确保跨节点 Ready 顺序的安全
	command_receiver = character.get_component(CommandReceiverComponent) as CommandReceiverComponent
	if not command_receiver:
		push_error("PlayerInputController 找不到 CommandReceiverComponent！")
	
	# 统一掩码：英雄的操作需要探测 4(Enemy) 和 6(Interactable)
	target_mask = CollisionConfig.mask([
		CollisionConfig.LAYER_ENEMY, 
		CollisionConfig.LAYER_INTERACTABLE
	])


func _input(event: InputEvent) -> void:
	# 1. 处理 A 键逻辑 (切换鼠标样式/显示范围)
	if event.is_action_pressed("attack_modifier"):
		is_attack_modifier_active = !is_attack_modifier_active
		_update_cursor()
		attack_modifier_changed.emit(is_attack_modifier_active)
		return

	# 2. 处理鼠标点击
	if event is InputEventMouseButton and event.pressed:
		var world_pos: Vector2 = character.get_global_mouse_position()
		var target_entity: Entity = _find_entity_at_position(world_pos)

		if event.button_index == MOUSE_BUTTON_RIGHT:
			_process_right_click(world_pos, target_entity)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_process_left_click(world_pos, target_entity)


## 处理右键点击
## [br]右键在任何情况下都是"强制移动"或"攻击目标"，不会触发攻击移动
func _process_right_click(pos: Vector2, target: Node) -> void:
	if target:
		_spawn_click_vfx(pos, move_icon)
		command_receiver.current_command = PlayerCommand.attack_target(target)
	else:
		var dropped: DroppedItemEntity = _find_dropped_item_at_position(pos)
		if dropped:
			_spawn_click_vfx(pos, move_icon)
			InventoryEventBus.player_item_pickup_requested.emit(dropped.item_id, dropped.stack_count, dropped)
		else:
			var move_pos: Vector2 = _snap_ground_click_position(pos)
			_spawn_click_vfx(pos, move_icon)
			command_receiver.current_command = PlayerCommand.move_to(move_pos)
	
	# 右键始终重置 A 修饰键状态
	if is_attack_modifier_active:
		is_attack_modifier_active = false
		_update_cursor()
		attack_modifier_changed.emit(false)


## 处理左键点击
## [br]A 修饰键激活时触发攻击移动
## [br]无修饰键时，点击敌人显示目标信息
func _process_left_click(pos: Vector2, target: Node) -> void:
	if is_attack_modifier_active:
		if target:
			_spawn_click_vfx(pos, attack_move_icon)
			command_receiver.current_command = PlayerCommand.attack_target(target)
		else:
			var am_pos: Vector2 = _snap_ground_click_position(pos)
			_spawn_click_vfx(pos, attack_move_icon)
			command_receiver.current_command = PlayerCommand.attack_move(am_pos)
		
		is_attack_modifier_active = false
		attack_modifier_changed.emit(false)
	else:
		# 普通左键点击：选中目标查看信息
		if target and target.is_in_group("enemy"):
			CombatEventBus.entity_selected.emit(target)
		else:
			# 点击空白处取消选中
			CombatEventBus.entity_deselected.emit()
	
	_update_cursor()


func _snap_ground_click_position(world_pos: Vector2) -> Vector2:
	var pf: PathfindingComponent = character.get_component(PathfindingComponent) as PathfindingComponent
	if pf:
		return pf.snap_target_to_navigation_map(world_pos)
	return world_pos


## 生成点击反馈特效
func _spawn_click_vfx(pos: Vector2, texture: Texture2D) -> void:
	var vfx: Node = click_vfx_scene.instantiate()
	get_tree().root.add_child(vfx)
	vfx.global_position = pos
	if vfx.has_method("set_icon"):
		vfx.set_icon(texture)


## 更新鼠标光标样式
func _update_cursor() -> void:
	if not is_instance_valid(CursorManager):
		return
	if is_attack_modifier_active:
		CursorManager.set_system_cursor(2) # CursorType.SELECT
	else:
		CursorManager.set_system_cursor(0) # CursorType.DEFAULT


## 在指定位置查找可交互实体
## [br][br]
## @param pos 世界坐标位置
## @return 找到的实体，没有则返回 null
func _find_entity_at_position(pos: Vector2) -> Entity:
	var space_state: PhysicsDirectSpaceState2D = character.get_world_2d().direct_space_state
	var query := PhysicsPointQueryParameters2D.new()
	query.position = pos
	query.collision_mask = target_mask
	query.collide_with_areas = true # InteractableComponent 通常是 Area
	
	var results: Array[Dictionary] = space_state.intersect_point(query)
	for res: Dictionary in results:
		var collider: Object = res.collider
		# 寻找实体根节点
		var target: Node = null
		if collider is InteractableComponent:
			target = collider.entity
		else:
			target = NodeUtils.get_first_parent_of_type(collider, Entity)
			
		# 核心修复：点击时也要排除自己，防止误点击自己导致原地攻击
		if target and target != character:
			return target
			
	return null


func _find_dropped_item_at_position(pos: Vector2) -> DroppedItemEntity:
	var space_state: PhysicsDirectSpaceState2D = character.get_world_2d().direct_space_state
	var query := PhysicsPointQueryParameters2D.new()
	query.position = pos
	query.collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_INTERACTABLE)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var results: Array[Dictionary] = space_state.intersect_point(query, 32)
	for res: Dictionary in results:
		var collider: Object = res.get("collider")
		if collider == null or not (collider is Node):
			continue
		var n: Node = collider as Node
		var drop: DroppedItemEntity = _find_dropped_item_ancestor(n)
		if drop:
			return drop
	return null


func _find_dropped_item_ancestor(n: Node) -> DroppedItemEntity:
	var cur: Node = n
	while cur:
		if cur is DroppedItemEntity:
			return cur as DroppedItemEntity
		cur = cur.get_parent()
	return null
