## Ability range helpers.
##
## Keeps sensor synchronization, basic-attack range cache, and target lookup
## outside the main controller.
class_name AbilityRangeRuntime
extends RefCounted

const _EnemySkillSelectorScript: Script = preload("res://src/framework/entities/enemy_ai/enemy_skill_selector.gd")


static func sync_sensor_range(controller: AbilityController) -> void:
	if not controller.entity:
		return

	var sensor: SensorComponent = controller.entity.get_component(SensorComponent) as SensorComponent
	if sensor == null:
		sensor = controller.entity.create_sensor()
		if controller.entity.has_method("_setup_collision_identity"):
			controller.entity._setup_collision_identity()

	if sensor:
		var radius: float = get_basic_attack_tracking_range(controller)
		if controller.entity is Enemy:
			radius = maxf(radius, _EnemySkillSelectorScript.get_max_tracking_range(controller))
		sensor.set_radius(radius)


static func get_basic_attack_range(controller: AbilityController) -> float:
	return get_ability_range(controller, controller.basic_attack)


static func get_basic_attack_range_extension_pixels(controller: AbilityController) -> float:
	if controller.entity == null or not controller.entity.has_method("get_stat"):
		return 0.0
	return (
		maxf(0.0, float(controller.entity.get_stat(StatType.Type.ATTACK_RANGE_POINTS)))
		* controller.ATTACK_RANGE_PIXELS_PER_POINT
	)


static func invalidate_basic_attack_range_cache(controller: AbilityController) -> void:
	controller._basic_attack_range_cache_valid = false
	controller.invalidate_ability_target_cache()


static func schedule_sensor_range_sync_deferred(controller: AbilityController) -> void:
	if not controller.is_inside_tree() or controller._sensor_range_sync_deferred_pending:
		return
	controller._sensor_range_sync_deferred_pending = true
	controller.call_deferred("_flush_deferred_sensor_range_sync")


static func flush_deferred_sensor_range_sync(controller: AbilityController) -> void:
	controller._sensor_range_sync_deferred_pending = false
	sync_sensor_range(controller)


static func bind_stat_container_for_range_cache(controller: AbilityController) -> void:
	if controller.entity == null or not controller.entity.has_method("get_component"):
		return

	var sc: StatContainer = controller.entity.get_component(StatContainer) as StatContainer
	if sc == null:
		return

	if sc.stat_changed.is_connected(controller._on_stat_container_stat_changed_for_range):
		controller._range_cache_stat_container = sc
		controller._stat_range_cache_bound = true
		return

	sc.stat_changed.connect(controller._on_stat_container_stat_changed_for_range)
	controller._range_cache_stat_container = sc
	controller._stat_range_cache_bound = true


static func unbind_stat_container_for_range_cache(controller: AbilityController) -> void:
	if not controller._stat_range_cache_bound:
		return

	controller._stat_range_cache_bound = false
	var sc: StatContainer = controller._range_cache_stat_container
	controller._range_cache_stat_container = null
	if sc != null and is_instance_valid(sc) and sc.stat_changed.is_connected(controller._on_stat_container_stat_changed_for_range):
		sc.stat_changed.disconnect(controller._on_stat_container_stat_changed_for_range)


static func on_stat_container_stat_changed_for_range(
	controller: AbilityController,
	stat_type: int,
	_old_value: float,
	_new_value: float
) -> void:
	if stat_type == StatType.Type.ATTACK_RANGE_POINTS:
		invalidate_basic_attack_range_cache(controller)
		schedule_sensor_range_sync_deferred(controller)


static func recompute_basic_attack_range_cache(controller: AbilityController) -> void:
	if controller.basic_attack == null:
		controller._cached_basic_attack_range = 100.0
		controller._cached_basic_attack_tracking_range = 300.0 + get_basic_attack_range_extension_pixels(controller)
	else:
		controller._cached_basic_attack_range = compute_ability_range_no_cache(controller, controller.basic_attack)
		controller._cached_basic_attack_tracking_range = compute_basic_attack_tracking_range_no_cache(controller)
	controller._basic_attack_range_cache_valid = true


static func compute_ability_range_no_cache(controller: AbilityController, ability: Ability) -> float:
	if not ability:
		return 100.0

	var range_comp: AbilityRange = ability.get_range_component()
	if range_comp:
		return range_comp.get_range()

	var ext: float = 0.0
	if controller._is_basic_attack_ability(ability):
		ext = get_basic_attack_range_extension_pixels(controller)

	if ability.stats and ability.stats.uses_hitbox_range_authority():
		var sp: HitboxSpawner = ability.find_first_hitbox_spawner_in_subtree()
		if sp:
			var caster_node: Node2D = controller.entity as Node2D
			if caster_node:
				return sp.get_authoritative_reach_world_pixels(caster_node) + ext
			return sp.get_authoritative_reach_pixels() + ext
		push_warning(
			"AbilityController: skill_id=%s range_authority=hitbox but no HitboxSpawner was found; falling back to ability_range."
			% String(ability.stats.skill_id)
		)

	var base_range: float = 100.0
	if ability.stats:
		base_range = ability.stats.ability_range
	return base_range + ext


static func compute_basic_attack_tracking_range_no_cache(controller: AbilityController) -> float:
	var base_tr: float = 300.0
	if controller.basic_attack and controller.basic_attack.stats:
		base_tr = controller.basic_attack.stats.tracking_range
	return base_tr + get_basic_attack_range_extension_pixels(controller)


static func is_basic_attack_skill(controller: AbilityController, ability: Ability) -> bool:
	return controller._is_basic_attack_ability(ability)


static func get_basic_attack_tracking_range(controller: AbilityController) -> float:
	if not controller._basic_attack_range_cache_valid:
		recompute_basic_attack_range_cache(controller)
	return controller._cached_basic_attack_tracking_range


static func _should_cache_enemy_targets(controller: AbilityController) -> bool:
	return controller.entity is Enemy


static func _begin_enemy_target_cache_frame(controller: AbilityController) -> void:
	var frame: int = Engine.get_physics_frames()
	if controller._ability_target_cache_physics_frame == frame:
		return
	controller._ability_target_cache_physics_frame = frame
	controller._ability_target_cache.clear()


static func get_basic_attack_target(controller: AbilityController) -> Node:
	var targets: Array = get_ability_targets(controller, controller.basic_attack)
	if targets.size() > 0 and targets[0] is CharacterBody2D:
		return targets[0] as Node
	return null


static func is_basic_attack_target_within_hitbox_footprint(
	controller: AbilityController,
	target: Node2D
) -> bool:
	if controller.basic_attack == null:
		return false
	return is_ability_target_within_hitbox_footprint(controller, controller.basic_attack, target)


## 指定技能的近战 footprint 判定；无 [HitboxSpawner] 时视为 true（回退圆形射程）。
static func is_ability_target_within_hitbox_footprint(
	controller: AbilityController,
	ability: Ability,
	target: Node2D
) -> bool:
	if ability == null or target == null or not is_instance_valid(target):
		return false

	var sp: HitboxSpawner = ability.find_first_hitbox_spawner_in_subtree()
	if sp == null:
		return true

	var caster_ent: Entity = controller.entity as Entity
	if caster_ent == null:
		return true

	var world_point: Vector2 = (
		target.get_physics_position()
		if target is Entity
		else target.global_position
	)
	# 与 AbilityTargetSearcher._is_target_in_range（施法前校验）一致：有 hitbox 权威时用「指向目标」的朝向做 footprint，
	# 而不是 Entity.facing_direction。否则追击帧里面向仍沿位移/旧朝向时，扇形/随朝向旋转的形状会判空，表现为贴脸/圈内仍不转攻击；
	# 施法时 apply_facing 后反而能通过，出现「进不了 attack」或反复抖。
	# 扇形/椭圆等具体朝向语义由 [HitboxSpawner] 的 [member HitboxSpawner.placement_type] 统一裁决（[method HitboxSpawner.is_world_point_in_melee_shape_with_facing]）。
	if ability.stats and ability.stats.uses_hitbox_range_authority():
		var caster_pos: Vector2 = caster_ent.get_physics_position()
		var to_target: Vector2 = world_point - caster_pos
		if to_target.length_squared() <= 1e-6:
			return sp.is_world_point_in_melee_shape(caster_ent, world_point)
		return sp.is_world_point_in_melee_shape_with_facing(
			caster_ent, world_point, to_target.normalized()
		)

	return sp.is_world_point_in_melee_shape(caster_ent, world_point)


static func get_ability_range(controller: AbilityController, ability: Ability) -> float:
	if not ability:
		return 100.0
	if ability == controller.basic_attack:
		if not controller._basic_attack_range_cache_valid:
			recompute_basic_attack_range_cache(controller)
		return controller._cached_basic_attack_range
	return compute_ability_range_no_cache(controller, ability)


static func get_ability_targets(controller: AbilityController, ability: Ability) -> Array:
	if not ability:
		return []

	var use_enemy_cache: bool = _should_cache_enemy_targets(controller)
	var cache_key: int = 0
	if use_enemy_cache:
		_begin_enemy_target_cache_frame(controller)
		cache_key = ability.get_instance_id()
		if controller._ability_target_cache.has(cache_key):
			return controller._ability_target_cache[cache_key] as Array

	var targets: Array = []
	var searcher: AbilityTargetSearcher = ability.get_target_searcher()
	if searcher:
		var context := AbilityContext.new(controller.entity, ability)
		targets = searcher.search_targets(context)
	else:
		var sensor: SensorComponent = controller.entity.get_component(SensorComponent) as SensorComponent
		if sensor:
			var target: CharacterBody2D = sensor.get_nearest_enemy()
			if target:
				targets = [target]

	if use_enemy_cache:
		controller._ability_target_cache[cache_key] = targets
	return targets


static func get_caster_physics_position(controller: AbilityController) -> Vector2:
	if controller.entity == null:
		return Vector2.ZERO
	if controller.entity is Entity:
		return (controller.entity as Entity).get_physics_position()
	return (controller.entity as Node2D).global_position


static func is_target_unit_ability(_controller: AbilityController, ability: Ability) -> bool:
	if ability == null:
		return false
	var searcher: AbilityTargetSearcher = ability.get_target_searcher()
	if searcher:
		return searcher.requires_target
	return false
