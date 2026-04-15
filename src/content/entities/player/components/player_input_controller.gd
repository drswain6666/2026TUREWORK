## Player input controller.
## Handles move, attack target, attack-move, and interaction click intents.
class_name PlayerInputController
extends Node

signal attack_modifier_changed(active: bool)

const VisionQueryScript = preload("res://src/content/scenes/play_scene/vision/vision_query.gd")

@export_group("Collision Config")
@export_flags_2d_physics var target_mask: int = 8 | 32

@onready var character: Node = owner

var click_vfx_scene: PackedScene = preload("res://src/framework/vfx/click_feedback.tscn")
var move_icon: Texture2D = preload("res://assets/ui/cursor/PNG/16.png")
var attack_move_icon: Texture2D = preload("res://assets/ui/cursor/PNG/15.png")
var is_attack_modifier_active: bool = false


func _ready() -> void:
	target_mask = CollisionConfig.get_character_interaction_mask()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("attack_modifier"):
		is_attack_modifier_active = !is_attack_modifier_active
		_update_cursor()
		attack_modifier_changed.emit(is_attack_modifier_active)
		return

	if event is InputEventMouseButton and event.pressed:
		var world_pos: Vector2 = character.get_global_mouse_position()
		var target_entity: Entity = _find_entity_at_position(world_pos)

		if event.button_index == MOUSE_BUTTON_RIGHT:
			_process_right_click(world_pos, target_entity)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_process_left_click(world_pos, target_entity)


func _process_right_click(pos: Vector2, target: Node) -> void:
	var actor_id: int = character.get_instance_id()
	if target:
		_spawn_click_vfx(pos, move_icon)
		CombatInputGateway.submit_intent(
			CombatIntent.attack_target(actor_id, target.get_instance_id(), CombatIntent.Source.PLAYER_INPUT)
		)
	else:
		var dropped: DroppedItemEntity = _find_dropped_item_at_position(pos)
		if dropped:
			_spawn_click_vfx(pos, move_icon)
			InventoryEventBus.emit_player_item_pickup_requested(dropped.item_id, dropped.stack_count, dropped)
		else:
			var move_pos: Vector2 = _snap_ground_click_position(pos)
			_spawn_click_vfx(pos, move_icon)
			CombatInputGateway.submit_intent(
				CombatIntent.move_to_position(actor_id, move_pos, CombatIntent.Source.PLAYER_INPUT)
			)

	if is_attack_modifier_active:
		is_attack_modifier_active = false
		_update_cursor()
		attack_modifier_changed.emit(false)


func _process_left_click(pos: Vector2, target: Node) -> void:
	var actor_id: int = character.get_instance_id()
	if is_attack_modifier_active:
		if target:
			_spawn_click_vfx(pos, attack_move_icon)
			CombatInputGateway.submit_intent(
				CombatIntent.attack_target(actor_id, target.get_instance_id(), CombatIntent.Source.PLAYER_INPUT)
			)
		else:
			var am_pos: Vector2 = _snap_ground_click_position(pos)
			_spawn_click_vfx(pos, attack_move_icon)
			CombatInputGateway.submit_intent(
				CombatIntent.attack_move_to_position(actor_id, am_pos, CombatIntent.Source.PLAYER_INPUT)
			)

		is_attack_modifier_active = false
		attack_modifier_changed.emit(false)
	else:
		if target and target.is_in_group("enemy"):
			CombatEventBus.emit_entity_selected(target)
		else:
			CombatEventBus.emit_entity_deselected()

	_update_cursor()


func _snap_ground_click_position(world_pos: Vector2) -> Vector2:
	var pf: PathfindingComponent = character.get_component(PathfindingComponent) as PathfindingComponent
	if pf:
		return pf.snap_target_to_navigation_map(world_pos)
	return world_pos


func _spawn_click_vfx(pos: Vector2, texture: Texture2D) -> void:
	var vfx: Node = click_vfx_scene.instantiate()
	get_tree().root.add_child(vfx)
	vfx.global_position = pos
	if vfx.has_method("set_icon"):
		vfx.set_icon(texture)


func _update_cursor() -> void:
	if not is_instance_valid(CursorManager):
		return
	if is_attack_modifier_active:
		CursorManager.set_system_cursor(2)
	else:
		CursorManager.set_system_cursor(0)


func _find_entity_at_position(pos: Vector2) -> Entity:
	var space_state: PhysicsDirectSpaceState2D = character.get_world_2d().direct_space_state
	var query := PhysicsPointQueryParameters2D.new()
	query.position = pos
	query.collision_mask = target_mask
	query.collide_with_areas = true

	var results: Array[Dictionary] = space_state.intersect_point(query)
	for res: Dictionary in results:
		var collider: Object = res.collider
		var target: Node = null
		if collider is InteractableComponent:
			target = collider.entity
		else:
			target = NodeUtils.get_first_parent_of_type(collider, Entity)

		if target and target != character:
			if target.is_in_group("enemy") and not VisionQueryScript.is_entity_visible_for_player(self, target):
				continue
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
