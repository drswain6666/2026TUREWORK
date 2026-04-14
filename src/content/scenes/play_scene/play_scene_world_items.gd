## 主场景内：世界掉落生成、散落选点、走过去拾取与入包（从 [PlayScene] 拆出以降低脚本体积）
class_name PlaySceneWorldItems
extends Node

const DROPPED_ITEM_SCENE: PackedScene = preload("res://src/framework/items/dropped_item.tscn")
const _STANDARD_PICKUP_PORT_SCRIPT: Script = preload("res://src/framework/items/standard_world_item_pickup_port.gd")
const GameDataScript = preload("res://src/core/runtime/game_data.gd")
const _ITEM_DATA_SCRIPT: Script = preload("res://src/framework/items/item_data.gd")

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


func clear_world_items() -> void:
	_clear_pending_pickup()
	if _play_scene == null:
		return
	var entity_layer: Node2D = _play_scene.get_entity_layer_for_world_items()
	if entity_layer == null:
		return
	for child: Node in entity_layer.get_children():
		if child is DroppedItemEntity:
			child.queue_free()


func _process(_delta: float) -> void:
	if not is_instance_valid(_pending_pickup_source):
		_clear_pending_pickup()
		return
	var drop: DroppedItemEntity = _pending_pickup_source
	var ent: Entity = _play_scene.get_current_character_for_world_items() as Entity
	if ent == null:
		_clear_pending_pickup()
		return
	var st: CombatActorState = ent.get_combat_actor_state() as CombatActorState
	if st == null:
		_clear_pending_pickup()
		return
	match st.current_command:
		CombatCommand.Type.MOVE_TO_POSITION:
			if st.target_position.distance_to(drop.global_position) > GameDataScript.get_move_target_tolerance():
				_clear_pending_pickup()
				return
		CombatCommand.Type.NONE, CombatCommand.Type.STOP:
			pass
		_:
			_clear_pending_pickup()
			return
	if ent.get_physics_position().distance_to(drop.global_position) <= GameDataScript.get_pickup_range():
		_do_pickup(drop)
		_clear_pending_pickup()


func _on_player_item_dropped(item_id: StringName, count: int, _world_position: Vector2) -> void:
	var origin: Vector2 = _world_position
	var ch: Node = _play_scene.get_current_character_for_world_items()
	if ch is Entity:
		origin = (ch as Entity).get_physics_position()
	call_deferred("_deferred_spawn_player_drop", item_id, count, origin)


func _deferred_spawn_player_drop(item_id: StringName, count: int, origin: Vector2) -> void:
	if _play_scene == null:
		return
	var entity_layer: Node2D = _play_scene.get_entity_layer_for_world_items()
	if entity_layer == null:
		push_warning("[PlaySceneWorldItems] 丢弃物品但 EntityLayer 缺失: %s x%d" % [String(item_id), count])
		return
	var n: int = maxi(1, count)
	for u: int in range(n):
		var spawn_pos: Vector2 = _find_scatter_spawn_global(entity_layer, origin, u)
		var inst: Node = DROPPED_ITEM_SCENE.instantiate()
		if not inst is DroppedItemEntity:
			push_warning("[PlaySceneWorldItems] 掉落物场景类型错误")
			return
		var drop: DroppedItemEntity = inst as DroppedItemEntity
		drop.name = "Dropped_%s_%d_%d" % [String(item_id), u, Time.get_ticks_msec()]
		entity_layer.add_child(drop)
		drop.global_position = spawn_pos
		drop.setup(item_id, 1)


## 怪物 / 宝箱死亡等：在 [param origin_world] 用曲线飞出并散落；多件请用 [method spawn_enemy_drops_batch] 以保证落点互斥。[br]
## 单件兼容：内部仍走批量逻辑（长度为 1 的批次）。
func spawn_enemy_drop(origin_world: Vector2, item_id: StringName, count: int, scatter_slot: int = -1) -> void:
	var units: Array = []
	var n: int = maxi(1, count)
	for u: int in range(n):
		var slot: int = scatter_slot if scatter_slot >= 0 else u
		units.append({"item_id": item_id, "count": 1, "scatter_slot": slot})
	spawn_enemy_drops_batch(origin_world, units)


## 同一事件（如同一个宝箱）产出的多件掉落：一次选点，两两保持最小间距并避开场上已有掉落物。
func spawn_enemy_drops_batch(origin_world: Vector2, units: Array) -> void:
	call_deferred("_deferred_spawn_enemy_drops_batch", origin_world, units)


## 从目录里的 [ItemData] 读稀有度（须与 [code]resources/stats/items/base/*.tres[/code] 一致）。勿用 [code]Resource.get[/code] 取导出字段，部分环境下会拿不到而恒为 0。
func _resolve_item_rarity_for_drop(item_id: StringName) -> int:
	var idata: Resource = GameDataScript.get_item_data(item_id)
	if idata != null and idata.get_script() == _ITEM_DATA_SCRIPT:
		return clampi(int((idata as ItemData).rarity), 0, 4)
	return 0


func _deferred_spawn_enemy_drops_batch(origin_world: Vector2, units: Array) -> void:
	if _play_scene == null:
		return
	var entity_layer: Node2D = _play_scene.get_entity_layer_for_world_items()
	if entity_layer == null:
		push_warning("[PlaySceneWorldItems] spawn batch: EntityLayer 缺失")
		return
	if units.is_empty():
		return
	var avoid: Array[Vector2] = _gather_nearby_drop_positions(entity_layer, origin_world)
	const MIN_SEP: float = 40.0
	var flight_i: int = 0
	for entry: Variant in units:
		if not entry is Dictionary:
			continue
		var ed: Dictionary = entry as Dictionary
		var iid: StringName = ed.get("item_id", &"") as StringName
		var ct: int = maxi(1, int(ed.get("count", 1)))
		var slot_hint: int = int(ed.get("scatter_slot", flight_i))
		if iid.is_empty():
			continue
		for _stack_unit: int in range(ct):
			var target_pos: Vector2 = _find_scatter_spawn_global(
				entity_layer, origin_world, slot_hint + _stack_unit, avoid, MIN_SEP
			)
			avoid.append(target_pos)
			var inst: Node = DROPPED_ITEM_SCENE.instantiate()
			if not inst is DroppedItemEntity:
				push_warning("[PlaySceneWorldItems] spawn batch: 场景类型错误")
				return
			var drop: DroppedItemEntity = inst as DroppedItemEntity
			drop.name = "Dropped_%s_%d" % [String(iid), Time.get_ticks_msec()]
			entity_layer.add_child(drop)
			drop.setup(iid, 1, true)
			var rarity: int = _resolve_item_rarity_for_drop(iid)
			var lateral: float = sin(float(flight_i) * 2.041593) + cos(float(flight_i) * 0.73) * 0.35
			drop.play_spawn_pop(origin_world, target_pos, rarity, lateral)
			flight_i += 1


func _gather_nearby_drop_positions(entity_layer: Node2D, origin: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var reach: float = GameDataScript.get_world_drop_radius_max() + 80.0
	for ch: Node in entity_layer.get_children():
		if ch is DroppedItemEntity:
			var p: Vector2 = (ch as Node2D).global_position
			if p.distance_to(origin) <= reach:
				out.append(p)
	return out


func _point_clear_of_others(p: Vector2, avoid: Array[Vector2], min_sep: float) -> bool:
	for q: Vector2 in avoid:
		if p.distance_to(q) < min_sep:
			return false
	return true


func _find_scatter_spawn_global(
	entity_layer: Node2D,
	origin: Vector2,
	scatter_slot: int = -1,
	avoid_positions: Array[Vector2] = [],
	min_separation: float = 40.0,
) -> Vector2:
	var space: PhysicsDirectSpaceState2D = entity_layer.get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = GameDataScript.get_world_drop_clearance_radius()
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.collision_mask = CollisionConfig.mask([
		CollisionConfig.LAYER_WORLD,
		CollisionConfig.LAYER_ENEMY,
		CollisionConfig.LAYER_FLYING,
		CollisionConfig.LAYER_INTERACTABLE,
	])
	params.collide_with_areas = true
	params.collide_with_bodies = true
	var attempts: int = maxi(1, GameDataScript.get_world_drop_scatter_attempts()) + 18
	var r_min: float = GameDataScript.get_world_drop_radius_min()
	var r_max: float = GameDataScript.get_world_drop_radius_max()
	if r_max < r_min:
		var t2: float = r_min
		r_min = r_max
		r_max = t2
	const GOLDEN_ANGLE: float = 2.3999632297286533
	for attempt: int in range(attempts):
		var ang: float = randf() * TAU
		var dist: float = randf_range(r_min, r_max)
		if scatter_slot >= 0:
			var s: float = float(scatter_slot * 19 + attempt * 5)
			ang = fmod(s * GOLDEN_ANGLE + float(attempt) * 0.79, TAU)
			dist = lerpf(r_min, r_max, fmod(s * 0.3819660112501051 + float(attempt) * 0.13, 1.0))
			var ring: float = float(scatter_slot % 6) * 16.0
			dist = minf(r_max + ring * 0.35, dist + ring)
		var p: Vector2 = origin + Vector2.from_angle(ang) * dist
		if not _point_clear_of_others(p, avoid_positions, min_separation):
			continue
		params.transform = Transform2D(0.0, p)
		var hit: Array[Dictionary] = space.intersect_shape(params, 8)
		if hit.is_empty():
			return p
	if scatter_slot >= 0:
		for extra: int in range(14):
			var fj: float = GOLDEN_ANGLE * float(scatter_slot + extra)
			var step: float = maxf(min_separation + 6.0, (r_min + r_max) * 0.28 + float(extra) * 9.0)
			var p2: Vector2 = origin + Vector2.from_angle(fj) * step
			if not _point_clear_of_others(p2, avoid_positions, min_separation):
				continue
			params.transform = Transform2D(0.0, p2)
			var hit2: Array[Dictionary] = space.intersect_shape(params, 8)
			if hit2.is_empty():
				return p2
	for k: int in range(36):
		var step3: float = min_separation + float(k) * 5.5
		var p3: Vector2 = origin + Vector2.from_angle(float(scatter_slot + k) * GOLDEN_ANGLE) * step3
		if not _point_clear_of_others(p3, avoid_positions, min_separation):
			continue
		params.transform = Transform2D(0.0, p3)
		var hit3: Array[Dictionary] = space.intersect_shape(params, 8)
		if hit3.is_empty():
			return p3
	return origin + Vector2.from_angle(float(scatter_slot) * GOLDEN_ANGLE) * maxf(min_separation, r_min * 0.5)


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
	CombatInputGateway.submit_intent(
		CombatIntent.move_to_position(ent.get_instance_id(), drop.global_position, CombatIntent.Source.SYSTEM)
	)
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
