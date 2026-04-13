## Entity component setup helpers.
##
## Keeps component creation, signal wiring, and shared collision-shape sync out
## of the Entity base class.
class_name EntityComponentRuntime
extends RefCounted

const ShieldComponentScript = preload("res://src/framework/components/shield_component.gd")
const EnergyComponentScript = preload("res://src/framework/components/energy_component.gd")
const StaminaComponentScript = preload("res://src/framework/components/stamina_component.gd")
const AmmoReloadComponentScript = preload("res://src/framework/components/ammo_reload_component.gd")
const CCComponentScript = preload("res://src/framework/components/cc_component.gd")
const ReloadProgressOverlayScene: PackedScene = preload("res://src/framework/components/reload_progress_overlay.tscn")
const DEFAULT_ENEMY_MOVER_ACCELERATION: float = 500.0
const DEFAULT_ENEMY_MOVER_FRICTION: float = 300.0


static func setup_components(entity: Entity) -> void:
	setup_stat_container(entity)
	setup_health_component(entity)
	setup_mover_component(entity)
	setup_fsm(entity)
	setup_combat_components(entity)
	setup_buff_component(entity)
	setup_shield_component(entity)
	setup_energy_component(entity)
	setup_stamina_component(entity)
	setup_ammo_reload_component(entity)


static func create_sensor(entity: Entity) -> SensorComponent:
	var sensor = SensorComponent.new()
	sensor.name = "SensorComponent"
	sensor.input_pickable = false
	sensor.monitorable = false
	sensor.monitoring = true

	var col_shape = CollisionShape2D.new()
	col_shape.name = "CollisionShape2D"
	var shape2d = CircleShape2D.new()
	shape2d.radius = entity.DEFAULT_SENSOR_RADIUS
	col_shape.shape = shape2d
	sensor.add_child(col_shape)

	sensor.collision_layer = 0
	sensor.collision_mask = 0

	entity.add_child.call_deferred(sensor)
	return sensor


static func setup_stat_container(entity: Entity) -> void:
	var comp = entity.get_component(StatContainer)
	if not comp:
		comp = StatContainer.new()
		comp.name = "StatContainer"
		entity.add_child(comp)
	if entity.stats:
		comp.initialize(entity.stats)


static func setup_health_component(entity: Entity) -> void:
	var comp = entity.get_component(HealthComponent)
	if not comp:
		comp = HealthComponent.new()
		comp.name = "HealthComponent"
		entity.add_child(comp)

	if not comp.health_changed.is_connected(entity._forward_health_changed):
		comp.health_changed.connect(entity._forward_health_changed)
	if not comp.died.is_connected(entity.die):
		comp.died.connect(entity.die)


static func setup_mover_component(entity: Entity) -> void:
	var comp = entity.get_component(MoverComponent)
	if not comp:
		comp = MoverComponent.new()
		comp.name = "MoverComponent"
		if entity.is_in_group("enemy"):
			comp.acceleration = DEFAULT_ENEMY_MOVER_ACCELERATION
			comp.friction = DEFAULT_ENEMY_MOVER_FRICTION
		entity.add_child(comp)


static func setup_fsm(entity: Entity) -> void:
	var comp = entity.get_component(FiniteStateMachine)
	if comp and not comp.state_changed.is_connected(entity._forward_fsm_state_changed):
		comp.state_changed.connect(entity._forward_fsm_state_changed)


static func setup_combat_components(entity: Entity) -> void:
	var _comp = entity.get_component(Hurtbox)
	var cc_comp = entity.get_component(CCComponentScript)
	if not cc_comp:
		cc_comp = CCComponentScript.new()
		cc_comp.name = "CCComponent"
		entity.add_child(cc_comp)


static func setup_buff_component(entity: Entity) -> void:
	var comp = entity.get_component(BuffComponent)
	if not comp:
		comp = BuffComponent.new()
		comp.name = "BuffComponent"
		entity.add_child(comp)


static func setup_shield_component(entity: Entity) -> void:
	var comp = entity.get_component(ShieldComponentScript)
	if not comp:
		comp = ShieldComponentScript.new()
		comp.name = "ShieldComponent"
		entity.add_child(comp)

	if not comp.shield_changed.is_connected(entity._forward_shield_changed):
		comp.shield_changed.connect(entity._forward_shield_changed)


static func setup_energy_component(entity: Entity) -> void:
	var comp = entity.get_component(EnergyComponentScript)
	if not comp:
		comp = EnergyComponentScript.new()
		comp.name = "EnergyComponent"
		entity.add_child(comp)

	if not comp.energy_changed.is_connected(entity._forward_energy_changed):
		comp.energy_changed.connect(entity._forward_energy_changed)


static func setup_stamina_component(entity: Entity) -> void:
	if not entity.is_in_group("character"):
		return
	var comp = entity.get_component(StaminaComponentScript)
	if not comp:
		comp = StaminaComponentScript.new()
		comp.name = "StaminaComponent"
		entity.add_child(comp)
	if comp.has_signal("sprint_stamina_depleted") and not comp.sprint_stamina_depleted.is_connected(
		entity._on_sprint_stamina_component_depleted
	):
		comp.sprint_stamina_depleted.connect(entity._on_sprint_stamina_component_depleted)


static func setup_ammo_reload_component(entity: Entity) -> void:
	if not entity.is_in_group("character"):
		return
	if entity.get_component(AmmoReloadComponentScript) != null:
		return
	var comp: Node = AmmoReloadComponentScript.new()
	comp.name = "AmmoReloadComponent"
	entity.add_child(comp)
	if entity.get_node_or_null("ReloadProgressOverlay") == null:
		var overlay: Node = ReloadProgressOverlayScene.instantiate()
		overlay.name = "ReloadProgressOverlay"
		entity.add_child(overlay)
		if overlay.has_method("setup"):
			overlay.setup(comp)


static func sync_collision_shapes(entity: Entity) -> void:
	var master_node: Node = entity.get_node_or_null("PhysicsCollision")
	if not master_node or not master_node is CollisionShape2D:
		master_node = entity.get_component(CollisionShape2D)
	if not master_node or not master_node is CollisionShape2D:
		return

	var shared_shape = master_node.shape
	var shared_pos = master_node.position
	var shared_scale = master_node.scale
	if not shared_shape:
		return

	var hb = entity.get_component(Hurtbox)
	if hb:
		var hb_col = get_or_create_col_shape(hb, "HurtboxCollision")
		hb_col.shape = shared_shape
		hb_col.position = shared_pos
		hb_col.scale = shared_scale


static func get_or_create_col_shape(parent: Node, node_name: String) -> CollisionShape2D:
	var col = parent.get_node_or_null(node_name)
	if not col:
		for child in parent.get_children():
			if child is CollisionShape2D:
				col = child
				break

	if not col:
		col = CollisionShape2D.new()
		col.name = node_name
		parent.add_child(col)

	return col
