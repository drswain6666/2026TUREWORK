## 内嵌被动：击杀者用普攻击杀敌人时，在阵亡位置对周围造成圆形 AOE（数值来自宿主技能 parameters）。
class_name AbilityEmbeddedKillSplash
extends AbilityEmbeddedPassiveComponent

var _caster: Node = null
var _host: Ability = null


func register_passive(caster: Node, host_ability: Ability) -> void:
	unregister_passive()
	_caster = caster
	_host = host_ability
	if not CombatEventBus.enemy_slain.is_connected(_on_enemy_slain):
		CombatEventBus.enemy_slain.connect(_on_enemy_slain)


func unregister_passive() -> void:
	if CombatEventBus.enemy_slain.is_connected(_on_enemy_slain):
		CombatEventBus.enemy_slain.disconnect(_on_enemy_slain)
	_caster = null
	_host = null


func _on_enemy_slain(victim: Node, killer: Node, killed_by_basic_attack: bool) -> void:
	if not killed_by_basic_attack:
		return
	if killer != _caster or not is_instance_valid(_caster):
		return
	if _host == null or not is_instance_valid(_host) or _host.stats == null:
		return
	if not is_instance_valid(victim):
		return
	var params: Dictionary = _host.stats.parameters
	var radius: float = float(params.get("passive_splash_radius", 72.0))
	var pos: Vector2 = victim.global_position
	if victim is Entity:
		pos = (victim as Entity).get_physics_position()
	_spawn_splash(pos, radius)


func _spawn_splash(world_pos: Vector2, radius: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return
	var parent: Node = tree.current_scene
	var layer: Node = parent.get_node_or_null("EntityLayer")
	if layer is Node2D:
		parent = layer
	var holder: Node2D = Node2D.new()
	holder.global_position = world_pos
	parent.add_child(holder)
	var sp: HitboxSpawner = HitboxSpawner.new()
	sp.shape_type = HitboxSpawner.ShapeType.CIRCLE
	sp.radius = maxf(8.0, radius)
	holder.add_child(sp)
	var caster_team: String = "Neutral"
	var hb: Hurtbox = _caster.get_component(Hurtbox) as Hurtbox
	if hb:
		caster_team = hb.team
	elif _caster.is_in_group("character"):
		caster_team = "Character"
	var caster_entity: Entity = _caster as Entity if _caster is Entity else null
	var explosion: Hitbox = sp.spawn_hitbox(caster_team, _host, caster_entity)
	if explosion == null:
		holder.queue_free()
		return
	if _host.stats:
		explosion.damage_source_skill_id = _host.stats.skill_id
	await tree.physics_frame
	if is_instance_valid(explosion):
		explosion.apply_overlapping_hurtboxes_now()
	await tree.create_timer(0.12, false).timeout
	if is_instance_valid(holder):
		holder.queue_free()
