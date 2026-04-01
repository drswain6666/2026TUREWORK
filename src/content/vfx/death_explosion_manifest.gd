## 死亡爆炸表现 + 范围伤害（对 [code]character[/code] 层单位）。
extends Node2D

@export var effect_radius: float = 88.0
@export var damage_amount: float = 45.0
@export var linger_seconds: float = 0.4

var _source: Node = null


func configure_death_explosion(origin: Vector2, source: Node) -> void:
	global_position = origin
	_source = source
	call_deferred("_run_explosion")


func _run_explosion() -> void:
	_spawn_particles_if_any()
	_damage_targets_in_radius()
	var t: float = maxf(0.05, linger_seconds)
	await get_tree().create_timer(t, false).timeout
	queue_free()


func _spawn_particles_if_any() -> void:
	var p: CPUParticles2D = _find_cpu_particles(self)
	if p:
		p.emitting = true


func _find_cpu_particles(n: Node) -> CPUParticles2D:
	for c in n.get_children():
		if c is CPUParticles2D:
			return c as CPUParticles2D
		var inner: CPUParticles2D = _find_cpu_particles(c)
		if inner:
			return inner
	return null


func _damage_targets_in_radius() -> void:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space == null:
		return
	var circle := CircleShape2D.new()
	circle.radius = effect_radius
	var qp := PhysicsShapeQueryParameters2D.new()
	qp.shape = circle
	qp.transform = Transform2D(0.0, global_position)
	qp.collision_mask = CollisionConfig.layer(CollisionConfig.LAYER_CHARACTER)
	qp.collide_with_areas = true
	qp.collide_with_bodies = true
	var hits: Array = space.intersect_shape(qp, 32)
	var seen: Dictionary = {}
	for h: Variant in hits:
		var collider: Variant = h.get("collider", null)
		var target: Node = _resolve_damage_target(collider as Node)
		if target == null or seen.has(target):
			continue
		seen[target] = true
		if not target.has_method("apply_damage"):
			continue
		var dd := DamageData.new()
		dd.amount = damage_amount
		dd.source_node = _source if is_instance_valid(_source) else self
		dd.damage_type = DamageType.Type.PHYSICAL
		dd.knockback_force = 0.0
		dd.direction = (target.global_position - global_position).normalized()
		target.call("apply_damage", damage_amount, dd)


func _resolve_damage_target(node: Node) -> Node:
	var n: Node = node
	var depth: int = 0
	while n and depth < 8:
		if n is Entity and n.is_in_group("character"):
			return n
		n = n.get_parent()
		depth += 1
	return null
