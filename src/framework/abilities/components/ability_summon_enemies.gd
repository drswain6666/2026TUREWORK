## 召唤敌人：在施法者周围环内找可站立点并实例化 [EnemyStats] 配置的场景。
## [br]参数来自 [member AbilityStats.parameters]：[code]summon_monster_id[/code]、[code]summon_count[/code]（可选）、[code]summon_monster_level[/code]（可选，默认 1）、[code]summon_distance_min[/code] / [code]summon_distance_max[/code]（可选；[code]0[/code] 分别表示内圈约 [code]28[/code]、外圈为技能射程）。兼容旧键 [code]summon_distance[/code]（[code]>0[/code] 且 min/max 均未配置时视为固定半径）。
class_name AbilitySummonEnemies
extends AbilityComponent

const _ENEMY_STATS_DIR: String = "res://resources/stats/enemies"
const _MAX_PLACE_TRIES: int = 48
const _DEFAULT_BODY_RADIUS: float = 18.0

@export var spawn_flash_scene: PackedScene


func _activate(context: AbilityContext) -> void:
	var caster: Node2D = context.caster as Node2D
	var ability: Ability = context.ability
	if caster == null or ability == null or ability.stats == null:
		return
	var params: Dictionary = ability.stats.parameters
	var monster_id: int = int(params.get("summon_monster_id", 0))
	var count: int = clampi(int(params.get("summon_count", 1)), 1, 12)
	var mlevel: int = maxi(1, int(params.get("summon_monster_level", 1)))
	if monster_id <= 0:
		push_warning("[AbilitySummonEnemies] parameters 缺少 summon_monster_id")
		return
	var estats: EnemyStats = _find_enemy_stats_by_id(monster_id)
	if estats == null:
		push_warning("[AbilitySummonEnemies] 找不到 monster_id=%d 的 EnemyStats" % monster_id)
		return
	if estats.enemy_scene_path.is_empty():
		return
	var scene: PackedScene = load(estats.enemy_scene_path) as PackedScene
	if scene == null:
		push_warning("[AbilitySummonEnemies] 无法加载场景: %s" % estats.enemy_scene_path)
		return
	var spawn_root: Node = _resolve_spawn_root(caster)
	var range_px: float = maxf(32.0, ability.stats.ability_range)
	var dist_lo: float = float(params.get("summon_distance_min", 0.0))
	var dist_hi: float = float(params.get("summon_distance_max", 0.0))
	var legacy_ring: float = float(params.get("summon_distance", 0.0))
	if dist_lo <= 0.0 and dist_hi <= 0.0 and legacy_ring > 0.0:
		dist_lo = legacy_ring
		dist_hi = legacy_ring
	else:
		if dist_lo <= 0.0:
			dist_lo = 28.0
		if dist_hi <= 0.0:
			dist_hi = range_px
	dist_lo = clampf(dist_lo, 1.0, range_px)
	dist_hi = clampf(dist_hi, dist_lo, range_px)
	var nav_map: RID = _get_navigation_map_rid(caster)
	var flying: bool = int(estats.movement_type) == int(EnemyStats.MovementType.FLYING)
	var serial_base: int = Time.get_ticks_msec()
	for i: int in count:
		var pos: Vector2 = _find_spawn_position(
			caster.global_position,
			dist_lo,
			dist_hi,
			nav_map,
			flying,
			caster.get_world_2d().direct_space_state
		)
		if pos == Vector2.INF:
			continue
		var inst: Node = scene.instantiate()
		inst.set_meta("wave_spawn_serial", serial_base + i)
		inst.set_meta("spawn_level_override", mlevel)
		spawn_root.add_child(inst)
		if inst is Node2D:
			(inst as Node2D).global_position = pos
		_spawn_flash_at(pos, spawn_root)


func _spawn_flash_at(pos: Vector2, parent: Node) -> void:
	if spawn_flash_scene == null:
		return
	var fx: Node = spawn_flash_scene.instantiate()
	parent.add_child(fx)
	if fx is Node2D:
		(fx as Node2D).global_position = pos


func _resolve_spawn_root(caster: Node) -> Node:
	var n: Node = caster
	while n:
		if str(n.name) == "EntityLayer":
			return n
		n = n.get_parent()
	var par: Node = caster.get_parent()
	return par if par else caster


func _get_navigation_map_rid(caster: Node) -> RID:
	var ent: Entity = caster as Entity
	if ent == null:
		return RID()
	var pf: PathfindingComponent = ent.get_component(PathfindingComponent) as PathfindingComponent
	if pf == null or pf.agent == null:
		return RID()
	return pf.agent.get_navigation_map()


func _find_enemy_stats_by_id(monster_id: int) -> EnemyStats:
	var dir := DirAccess.open(_ENEMY_STATS_DIR)
	if dir == null:
		return null
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if not fn.ends_with(".tres") or fn.begins_with("."):
			fn = dir.get_next()
			continue
		var full: String = "%s/%s" % [_ENEMY_STATS_DIR, fn]
		var res: Resource = load(full)
		var es: EnemyStats = res as EnemyStats
		if es and es.monster_id == monster_id:
			dir.list_dir_end()
			return es
		fn = dir.get_next()
	dir.list_dir_end()
	return null


func _find_spawn_position(
	center: Vector2,
	dist_min: float,
	dist_max: float,
	nav_map: RID,
	skip_nav_snap: bool,
	space: PhysicsDirectSpaceState2D
) -> Vector2:
	if space == null:
		return Vector2.INF
	for _t: int in _MAX_PLACE_TRIES:
		var ang: float = randf() * TAU
		var dist: float = randf_range(dist_min, dist_max)
		var raw: Vector2 = center + Vector2(cos(ang), sin(ang)) * dist
		var pos: Vector2 = raw
		if not skip_nav_snap and nav_map.is_valid():
			pos = NavigationServer2D.map_get_closest_point(nav_map, raw)
			if pos.distance_squared_to(raw) > 3600.0:
				continue
		if not _is_position_clear(pos, space):
			continue
		return pos
	return Vector2.INF


func _is_position_clear(pos: Vector2, space: PhysicsDirectSpaceState2D) -> bool:
	var circle := CircleShape2D.new()
	circle.radius = _DEFAULT_BODY_RADIUS
	var qp := PhysicsShapeQueryParameters2D.new()
	qp.shape = circle
	qp.transform = Transform2D(0.0, pos)
	qp.collision_mask = CollisionConfig.mask([
		CollisionConfig.LAYER_WORLD,
		CollisionConfig.LAYER_ENEMY,
		CollisionConfig.LAYER_FLYING,
		CollisionConfig.LAYER_CHARACTER,
	])
	qp.collide_with_bodies = true
	qp.collide_with_areas = false
	var hits: Array = space.intersect_shape(qp, 12)
	return hits.is_empty()
