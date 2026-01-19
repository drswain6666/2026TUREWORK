class_name PlayerInputController
extends Node

## 玩家输入控制器 (Player Input Controller)
## 将用户的鼠标和键盘操作转化为 PlayerCommand，并发给 CommandReceiver

@export_group("Collision Config")
## 用于检测敌人的碰撞层 (Collision Mask)
## 默认：8 (Enemy) | 32 (Interactable)
@export_flags_2d_physics var target_mask: int = 8 | 32 

@onready var player: Entity = get_parent()
# 假设 CommandReceiverComponent 挂载在 Player 节点下
var command_receiver: CommandReceiverComponent

var click_vfx_scene = preload("res://src/framework/vfx/click_feedback.tscn")
var move_icon = preload("res://assets/ui/cursor/StoneCursorWenrexa/PNG/16.png")
var attack_move_icon = preload("res://assets/ui/cursor/StoneCursorWenrexa/PNG/15.png")

var is_attack_modifier_active: bool = false

func _ready() -> void:
	# 等待一帧确保其他组件初始化完毕，或者直接 lookup
	command_receiver = player.get_node_or_null("CommandReceiverComponent")
	if not command_receiver:
		push_error("PlayerInputController 需要 CommandReceiverComponent！")

func _input(event: InputEvent) -> void:
	# 1. 处理 A 键逻辑 (切换鼠标样式/显示范围)
	if event.is_action_pressed("attack_modifier"):
		is_attack_modifier_active = !is_attack_modifier_active
		# print("[Input] A key toggled, state: ", is_attack_modifier_active)
		_update_cursor()
		return

	# 2. 处理鼠标点击
	if event is InputEventMouseButton and event.pressed:
		var world_pos = player.get_global_mouse_position()
		var target_entity = _find_entity_at_position(world_pos)
		
		# print("[Input] Clicked world_pos: ", world_pos, " Button: ", event.button_index, " Target: ", target_entity.name if target_entity else "None")

		if event.button_index == MOUSE_BUTTON_RIGHT:
			_process_right_click(world_pos, target_entity)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_process_left_click(world_pos, target_entity)

func _process_right_click(pos: Vector2, target: Entity) -> void:
	if is_attack_modifier_active:
		# print("[Input] A + Right Click -> Attack Move to ", pos)
		# A + 右键逻辑：触发攻击移动视觉 (15.ico)
		_spawn_click_vfx(pos, attack_move_icon)
		if target:
			command_receiver.current_command = PlayerCommand.attack_target(target)
		else:
			command_receiver.current_command = PlayerCommand.attack_move(pos)
	else:
		# print("[Input] Right Click -> Move to ", pos)
		# 普通右键逻辑：触发移动视觉 (16.ico)
		_spawn_click_vfx(pos, move_icon)
		if target:
			command_receiver.current_command = PlayerCommand.attack_target(target)
		else:
			command_receiver.current_command = PlayerCommand.move_to(pos)
	
	# 右键始终重置 A 状态
	is_attack_modifier_active = false
	_update_cursor()

func _process_left_click(pos: Vector2, target: Entity) -> void:
	if is_attack_modifier_active:
		# A + 左键逻辑
		# 创建点击反馈特效 (攻击样样式 - 15.ico)
		_spawn_click_vfx(pos, attack_move_icon)

		if target:
			command_receiver.current_command = PlayerCommand.attack_target(target)
		else:
			command_receiver.current_command = PlayerCommand.attack_move(pos)
		
		is_attack_modifier_active = false
	else:
		# 这里可以做普通点击选择逻辑
		pass
	
	_update_cursor()

func _spawn_click_vfx(pos: Vector2, texture: Texture2D) -> void:
	var vfx = click_vfx_scene.instantiate()
	get_tree().root.add_child(vfx)
	vfx.global_position = pos
	if vfx.has_method("set_icon"):
		vfx.set_icon(texture)

func _update_cursor() -> void:
	if not get_tree().root.has_node("CursorManager"): return
	var cm = get_node("/root/CursorManager")
	
	if is_attack_modifier_active:
		cm.set_system_cursor(2) # CursorType.SELECT
	else:
		cm.set_system_cursor(0) # CursorType.DEFAULT

func _find_entity_at_position(pos: Vector2) -> Entity:
	var space_state = player.get_world_2d().direct_space_state
	var query = PhysicsPointQueryParameters2D.new()
	query.position = pos
	query.collision_mask = target_mask
	query.collide_with_areas = true # InteractableComponent 通常是 Area
	
	var results = space_state.intersect_point(query)
	for res in results:
		var collider = res.collider
		# 寻找实体根节点
		var target: Entity = null
		if collider is InteractableComponent:
			target = collider.get_parent() as Entity
		elif collider.get_parent() is Entity:
			target = collider.get_parent() as Entity
			
		# 核心修复：点击时也要排除自己，防止误点击自己导致原地攻击
		if target and target != player:
			return target
			
	return null
