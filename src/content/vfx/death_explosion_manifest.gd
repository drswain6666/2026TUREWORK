## 死亡爆炸表现 + 范围伤害（经 [Hitbox] 脉冲扫 [Hurtbox]，对敌对 [code]character[/code] 生效）。
extends Node2D

const _STANDARD_HIT_EFFECT_PATH: String = "res://resources/system/hit_effects/standard_hit.tres"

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
	await _damage_targets_via_hitbox_pulse()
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


func _damage_targets_via_hitbox_pulse() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var hb: Hitbox = Hitbox.new()
	hb.name = "DeathExplosionHitbox"
	hb.damage_amount = damage_amount
	hb.knockback_force = 0.0
	hb.team = "Enemy"
	hb.use_area_entered_for_hits = false
	hb.damage_source_skill_id = &"death_explosion"
	var caster_ent: Entity = _source as Entity
	if is_instance_valid(caster_ent):
		hb.logical_damage_caster = caster_ent
	if ResourceLoader.exists(_STANDARD_HIT_EFFECT_PATH):
		hb.hit_effect_data = load(_STANDARD_HIT_EFFECT_PATH) as HitEffectData
	var circ: CircleShape2D = CircleShape2D.new()
	circ.radius = effect_radius
	var cshape: CollisionShape2D = CollisionShape2D.new()
	cshape.shape = circ
	hb.add_child(cshape)
	var wp: Node2D = get_parent() as Node2D
	if wp == null:
		wp = tree.current_scene as Node2D
	if wp == null:
		hb.queue_free()
		return
	wp.add_child(hb)
	hb.global_position = global_position
	hb.monitorable = false
	hb.monitoring = true
	await tree.physics_frame
	if is_instance_valid(hb):
		hb.apply_overlapping_hurtboxes_now()
		hb.queue_free()
