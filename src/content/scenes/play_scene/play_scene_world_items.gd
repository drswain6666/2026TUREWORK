## 主场景内：世界掉落生成、散落选点、走过去拾取与入包（从 [PlayScene] 拆出以降低脚本体积）
class_name PlaySceneWorldItems
extends Node

const DROPPED_ITEM_SCENE: PackedScene = preload("res://src/framework/items/dropped_item.tscn")
const _STANDARD_PICKUP_PORT_SCRIPT: Script = preload("res://src/framework/items/standard_world_item_pickup_port.gd")
const GameDataScript = preload("res://src/core/runtime/game_data.gd")

## 使用 [Node] 避免与 [PlayScene] 脚本循环引用；须带 [method get_entity_layer_for_world_items] / [method get_current_character_for_world_items]。
var _play_scene: Node = null
## 右键「走过去拾取」时跟踪的掉落物
var _pending_pickup_source: DroppedItemEntity = null
## 入包与飘字端口（须实现 [code]try_add_item[/code] / [code]resolve_item_display_name[/code] 等；默认同目录标准实现脚本）
var _pickup_port: Object = null


func initialize(scene: Node, pickup_port: Variant = null) -> void:
	if scene == null or not scene.has_method("get_entity_layer_for_world_items") or not scene.has_method("get_current_character_for_world_items"):
		push_error("[PlaySceneWorldItems] initialize 需要 PlayScene 实例")
		return
	_play_scene = scene
	if pickup_port is Object and (pickup_port as Object).has_method("try_add_item"):
		_pickup_port = pickup_port as Object
	else:
		_pickup_port = _STANDARD_PICKUP_PORT_SCRIPT.new() as Object
	if not InventoryEventBus.player_item_dropped.is_connected(_on_player_item_dropped):
		InventoryEventBus.player_item_dropped.connect(_on_player_item_dropped)
	if not InventoryEventBus.player_item_pickup_requested.is_connected(_on_player_item_pickup_requested):
		InventoryEventBus.player_item_pickup_requested.connect(_on_player_item_pickup_requested)
	set_process(false)


func _exit_tree() -> void:
	if InventoryEventBus.player_item_dropped.is_connected(_on_player_item_dropped):
		InventoryEventBus.player_item_dropped.disconnect(_on_player_item_dropped)
	if InventoryEventBus.player_item_pickup_requested.is_connected(_on_player_item_pickup_requested):
		InventoryEventBus.player_item_pickup_requested.disconnect(_on_player_item_pickup_requested)


func _process(_delta: float) -> void:
	if not is_instance_valid(_pending_pickup_source):
		_clear_pending_pickup()
		return
	var drop: DroppedItemEntity = _pending_pickup_source
	var ent: Entity = _play_scene.get_current_character_for_world_items() as Entity
	if ent == null:
		_clear_pending_pickup()
		return
	var cr: CommandReceiverComponent = ent.get_component(CommandReceiverComponent) as CommandReceiverComponent
	if cr and cr.current_command:
		var cmd: PlayerCommand = cr.current_command
		match cmd.type:
			PlayerCommand.Type.MOVE_TO_POS:
				if cmd.target_position.distance_to(drop.global_position) > GameDataScript.get_move_target_tolerance():
					_clear_pending_pickup()
					return
			PlayerCommand.Type.NONE:
				pass
			_:
				_clear_pending_pickup()
				return
	if ent.get_physics_position().distance_to(drop.global_position) <= GameDataScript.get_pickup_range():
		_do_pickup(drop)
		_clear_pending_pickup()


func _on_player_item_dropped(item_id: StringName, count: int, _world_position: Vector2) -> void:
	var entity_layer: Node2D = _play_scene.get_entity_layer_for_world_items()
	if entity_layer == null:
		push_warning("[PlaySceneWorldItems] 丢弃物品但 EntityLayer 缺失: %s x%d" % [String(item_id), count])
		return
	var origin: Vector2 = _world_position
	var ch: Node = _play_scene.get_current_character_for_world_items()
	if ch is Entity:
		origin = (ch as Entity).get_physics_position()
	var spawn_pos: Vector2 = _find_scatter_spawn_global(entity_layer, origin)
	var inst: Node = DROPPED_ITEM_SCENE.instantiate()
	if not inst is DroppedItemEntity:
		push_warning("[PlaySceneWorldItems] 掉落物场景类型错误")
		return
	var drop: DroppedItemEntity = inst as DroppedItemEntity
	drop.name = "Dropped_%s_%d" % [String(item_id), Time.get_ticks_msec()]
	entity_layer.add_child(drop)
	drop.global_position = spawn_pos
	drop.setup(item_id, count)


func _find_scatter_spawn_global(entity_layer: Node2D, origin: Vector2) -> Vector2:
	var space: PhysicsDirectSpaceState2D = entity_layer.get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = GameDataScript.get_world_drop_clearance_radius()
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.collision_mask = CollisionConfig.mask([
		CollisionConfig.LAYER_WORLD,
		CollisionConfig.LAYER_ENEMY,
		CollisionConfig.LAYER_INTERACTABLE,
	])
	params.collide_with_areas = true
	params.collide_with_bodies = true
	var attempts: int = maxi(1, GameDataScript.get_world_drop_scatter_attempts())
	var r_min: float = GameDataScript.get_world_drop_radius_min()
	var r_max: float = GameDataScript.get_world_drop_radius_max()
	if r_max < r_min:
		var t2: float = r_min
		r_min = r_max
		r_max = t2
	for _i: int in range(attempts):
		var ang: float = randf() * TAU
		var dist: float = randf_range(r_min, r_max)
		var p: Vector2 = origin + Vector2.from_angle(ang) * dist
		params.transform = Transform2D(0.0, p)
		var hit: Array[Dictionary] = space.intersect_shape(params, 8)
		if hit.is_empty():
			return p
	return origin


func _on_player_item_pickup_requested(_item_id: StringName, _count: int, source: Node2D) -> void:
	if not source is DroppedItemEntity:
		return
	var drop: DroppedItemEntity = source as DroppedItemEntity
	if not is_instance_valid(drop):
		return
	var ent: Entity = _play_scene.get_current_character_for_world_items() as Entity
	if ent == null:
		return
	if ent.get_physics_position().distance_to(drop.global_position) <= GameDataScript.get_pickup_range():
		_do_pickup(drop)
		return
	if is_instance_valid(_pending_pickup_source) and _pending_pickup_source != drop:
		_pending_pickup_source.set_walk_pickup_pending(false)
	var cr: CommandReceiverComponent = ent.get_component(CommandReceiverComponent) as CommandReceiverComponent
	if cr:
		cr.current_command = PlayerCommand.move_to(drop.global_position)
	drop.set_walk_pickup_pending(true)
	_pending_pickup_source = drop
	set_process(true)


func _do_pickup(drop: DroppedItemEntity) -> void:
	if not is_instance_valid(drop):
		return
	if _pickup_port == null:
		push_warning("[PlaySceneWorldItems] pickup_port 未初始化")
		return
	var id: StringName = drop.item_id
	var ct: int = drop.stack_count
	var ch_pos: Vector2 = Vector2.ZERO
	var ch2: Node = _play_scene.get_current_character_for_world_items()
	if is_instance_valid(ch2) and ch2 is Entity:
		ch_pos = (ch2 as Entity).get_physics_position()
	var left: int = int(_pickup_port.call("try_add_item", id, ct))
	if left >= ct:
		_pickup_port.call("show_inventory_full_at", ch_pos)
		return
	var picked: int = ct - left
	var display_name: String = str(_pickup_port.call("resolve_item_display_name", id))
	_pickup_port.call("show_item_obtained", display_name, picked, ch_pos)
	if left > 0:
		drop.stack_count = left
		drop.refresh_world_label()
	else:
		drop.queue_free()


func _clear_pending_pickup() -> void:
	if is_instance_valid(_pending_pickup_source):
		_pending_pickup_source.set_walk_pickup_pending(false)
	_pending_pickup_source = null
	set_process(false)
